#!/usr/bin/env bash
# Creates (or finishes setting up) a 馬大別忙 Firebase project under Hans's
# personal Google account. Safe to re-run: every step checks first.
#
#   scripts/firebase-project.sh dev  marthasit-dev  [BILLING_ACCOUNT_ID] [--dry-run]
#   scripts/firebase-project.sh prod marthasit      [BILLING_ACCOUNT_ID] [--dry-run]
#
# Needs: gcloud signed in as the personal account in a configuration named
# "martha" (gcloud config configurations create martha). The Firebase CLI runs
# as the same account through scripts/firebase.sh. MARTHA_GCLOUD_CONFIG picks
# another configuration, e.g. a second account that creates the project and
# then invites the personal account as owner. Steps Google offers no API
# for are printed at the end (docs/firebase-setup.md has the details).
set -euo pipefail

env_name="${1:?dev or prod}"
project="${2:?project id}"
billing="${3:-}"
dry=false
for a in "$@"; do [ "$a" = "--dry-run" ] && dry=true; done
[ "$billing" = "--dry-run" ] && billing=""

export CLOUDSDK_ACTIVE_CONFIG_NAME="${MARTHA_GCLOUD_CONFIG:-martha}"
root="$(cd "$(dirname "$0")/.." && pwd)"
region=asia-east1
bundle=app.marthasit

run() {
  echo "+ $*"
  if ! $dry; then "$@"; fi
}

api() { # method url [json]
  local method=$1 url=$2 body=${3:-}
  echo "+ $method $url" >&2
  $dry && { echo '{}'; return; }
  curl -sS -X "$method" "$url" \
    -H "Authorization: Bearer $(gcloud auth print-access-token)" \
    -H "x-goog-user-project: $project" \
    -H 'Content-Type: application/json' ${body:+-d "$body"}
}

account="$(gcloud config get-value account 2>/dev/null)"
case "$account" in
  *@dwave.cc|"") echo "gcloud account is '$account': switch the martha configuration to the personal account" >&2; exit 1 ;;
esac
echo "Account: $account  Project: $project ($env_name)"

# 1. Project, outside any organization.
if gcloud projects describe "$project" >/dev/null 2>&1; then
  parent="$(gcloud projects describe "$project" --format='value(parent.type)')"
  [ -n "$parent" ] && { echo "Project has a parent ($parent); expected none" >&2; exit 1; }
else
  run gcloud projects create "$project" --name="Martha $env_name"
fi

# 2. Billing (Blaze): needed for Cloud Functions and Storage.
if [ -n "$billing" ]; then
  run gcloud billing projects link "$project" --billing-account="$billing"
fi

# 3. APIs. The second group needs billing.
run gcloud services enable --project "$project" \
  firebase.googleapis.com firestore.googleapis.com identitytoolkit.googleapis.com \
  firebasestorage.googleapis.com storage.googleapis.com \
  fcm.googleapis.com firebaseinstallations.googleapis.com monitoring.googleapis.com \
  logging.googleapis.com clouderrorreporting.googleapis.com calendar-json.googleapis.com \
  firebasehosting.googleapis.com \
  cloudbilling.googleapis.com cloudresourcemanager.googleapis.com serviceusage.googleapis.com iam.googleapis.com
if [ -n "$billing" ]; then
  run gcloud services enable --project "$project" \
    cloudfunctions.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com \
    run.googleapis.com eventarc.googleapis.com pubsub.googleapis.com cloudscheduler.googleapis.com \
    secretmanager.googleapis.com billingbudgets.googleapis.com aiplatform.googleapis.com
fi

# 3b. Roles the Functions deploy needs. `firebase deploy` tries to grant them
# itself but can fail ("We failed to modify the IAM policy"), so grant them here.
if [ -n "$billing" ] && ! $dry; then
  number="$(gcloud projects describe "$project" --format='value(projectNumber)')"
  gcloud beta services identity create --service=pubsub.googleapis.com --project "$project" >/dev/null 2>&1 || true
  gcloud storage service-agent --project "$project" >/dev/null 2>&1 || true
  for binding in \
    "service-$number@gs-project-accounts.iam.gserviceaccount.com roles/pubsub.publisher" \
    "service-$number@gcp-sa-pubsub.iam.gserviceaccount.com roles/iam.serviceAccountTokenCreator" \
    "$number-compute@developer.gserviceaccount.com roles/run.invoker" \
    "$number-compute@developer.gserviceaccount.com roles/eventarc.eventReceiver" \
    "$number-compute@developer.gserviceaccount.com roles/aiplatform.user"; do
    set -- $binding
    echo "+ grant $2 to $1"
    gcloud projects add-iam-policy-binding "$project" --member="serviceAccount:$1" --role="$2" \
      --condition=None >/dev/null || echo "  (not yet; firebase deploy will try again)"
  done
fi

# 4. Add Firebase.
if ! api GET "https://firebase.googleapis.com/v1beta1/projects/$project" | grep -q '"projectId"'; then
  api POST "https://firebase.googleapis.com/v1beta1/projects/$project:addFirebase" '{}'
  $dry || sleep 20
fi

# 5. Firestore in asia-east1.
if ! gcloud firestore databases describe --project "$project" --database='(default)' >/dev/null 2>&1; then
  run gcloud firestore databases create --project "$project" --location="$region" --type=firestore-native
fi

# 6. Auth: email + password on, one account per email.
api PATCH "https://identitytoolkit.googleapis.com/admin/v2/projects/$project/config?updateMask=signIn.email,signIn.allowDuplicateEmails,authorizedDomains" \
  "{\"signIn\":{\"email\":{\"enabled\":true,\"passwordRequired\":true},\"allowDuplicateEmails\":false},\"authorizedDomains\":[\"localhost\",\"$project.firebaseapp.com\",\"$project.web.app\"]}" >/dev/null

# 7. Apps (web, Android, iOS) and the app's build config.
# One at a time: creating them together can silently drop one.
for kind in web android ios; do
  case $kind in
    web) body='{"displayName":"馬大別忙 Web"}' ;;
    android) body="{\"displayName\":\"馬大別忙 Android\",\"packageName\":\"$bundle\"}" ;;
    ios) body="{\"displayName\":\"馬大別忙 iOS\",\"bundleId\":\"$bundle\"}" ;;
  esac
  if ! api GET "https://firebase.googleapis.com/v1beta1/projects/$project/${kind}Apps" | grep -q '"appId"'; then
    api POST "https://firebase.googleapis.com/v1beta1/projects/$project/${kind}Apps" "$body" >/dev/null
    $dry || sleep 15
  fi
done
if ! $dry; then
  web_id="$(api GET "https://firebase.googleapis.com/v1beta1/projects/$project/webApps" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log(JSON.parse(s).apps[0].appId))')"
  android_id="$(api GET "https://firebase.googleapis.com/v1beta1/projects/$project/androidApps" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log((JSON.parse(s).apps??[])[0]?.appId??""))')"
  ios_id="$(api GET "https://firebase.googleapis.com/v1beta1/projects/$project/iosApps" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log((JSON.parse(s).apps??[])[0]?.appId??""))')"
  # The iOS OAuth client (made when Google sign-in is on) is only in the
  # GoogleService-Info.plist; native Google sign-in on iOS needs it.
  ios_client=""
  if [ -n "$ios_id" ]; then
    ios_client="$(api GET "https://firebase.googleapis.com/v1beta1/projects/$project/iosApps/$ios_id/config" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{const p=Buffer.from(JSON.parse(s).configFileContents??"","base64").toString();console.log(/<key>CLIENT_ID<\/key>\s*<string>([^<]+)/.exec(p)?.[1]??"")})')"
  fi
  api GET "https://firebase.googleapis.com/v1beta1/projects/$project/webApps/$web_id/config" \
    | ENV="$env_name" ANDROID="$android_id" IOS="$ios_id" IOS_CLIENT="$ios_client" node -e '
      let s=""; process.stdin.on("data",d=>s+=d).on("end",()=>{
        const c = JSON.parse(s);
        // Values filled in by hand (Console only) survive a rerun.
        const file = `'"$root"'/app/config/${process.env.ENV}.json`;
        let kept = {};
        try { kept = JSON.parse(require("fs").readFileSync(file, "utf8")); } catch {}
        const out = {
          MARTHA_ENV: process.env.ENV,
          FIREBASE_PROJECT_ID: c.projectId,
          FIREBASE_API_KEY: c.apiKey,
          FIREBASE_WEB_APP_ID: c.appId,
          FIREBASE_ANDROID_APP_ID: process.env.ANDROID,
          FIREBASE_IOS_APP_ID: process.env.IOS,
          FIREBASE_SENDER_ID: c.messagingSenderId,
          FIREBASE_STORAGE_BUCKET: c.storageBucket ?? `${c.projectId}.firebasestorage.app`,
          FIREBASE_AUTH_DOMAIN: c.authDomain,
          FIREBASE_MEASUREMENT_ID: c.measurementId ?? "",
          GOOGLE_SERVER_CLIENT_ID: kept.GOOGLE_SERVER_CLIENT_ID ?? "",
          GOOGLE_IOS_CLIENT_ID: process.env.IOS_CLIENT || kept.GOOGLE_IOS_CLIENT_ID || "",
          FCM_VAPID_KEY: kept.FCM_VAPID_KEY ?? "",
          WEB_ORIGIN: `https://${c.projectId}.web.app`,
        };
        require("fs").writeFileSync(file, JSON.stringify(out, null, 2) + "\n");
        console.log(`wrote app/config/${process.env.ENV}.json`);
      });'
fi

# 8. Default Storage bucket (Blaze only). storage.rules reads Firestore
# (firestore.get/exists): without this role on Storage's service agent
# every rule that does is refused, so no church logo can be uploaded.
if [ -n "$billing" ]; then
  api POST "https://firebasestorage.googleapis.com/v1beta/projects/$project/defaultBucket" "{\"location\":\"$region\"}" >/dev/null || true
  if ! $dry; then
    number="$(gcloud projects describe "$project" --format='value(projectNumber)')"
    gcloud beta services identity create --service=firebasestorage.googleapis.com --project "$project" >/dev/null 2>&1 || true
    echo "+ grant roles/firebaserules.firestoreServiceAgent to Storage"
    gcloud projects add-iam-policy-binding "$project" \
      --member="serviceAccount:service-$number@gcp-sa-firebasestorage.iam.gserviceaccount.com" \
      --role=roles/firebaserules.firestoreServiceAgent --condition=None >/dev/null
    # A 搬家檔 that was previewed but never moved (the page closed, or a
    # second file picked) holds names and emails; it goes after a day.
    api PATCH "https://storage.googleapis.com/storage/v1/b/$project.firebasestorage.app?fields=lifecycle" \
      "{\"lifecycle\":$(cat "$root/storage-lifecycle.json")}" >/dev/null
  fi
fi

# 9. Rules and indexes (Functions need Blaze and the secrets below).
run "$root/scripts/firebase.sh" "$project" deploy --non-interactive \
  --only firestore:rules,firestore:indexes${billing:+,storage}

# 9b. Secrets for Cloud Functions (Secret Manager needs billing). Values are
# never printed. The OAuth client and ECPay's keys start as placeholders:
# Functions deploy and run, and only connecting a calendar (or 線上支持) fails
# until the real values are set.
secret() { # name; value on stdin
  if gcloud secrets describe "$1" --project "$project" >/dev/null 2>&1; then
    cat >/dev/null; echo "  secret $1 exists"
  else
    echo "+ create secret $1"
    gcloud secrets create "$1" --project "$project" --replication-policy=automatic --data-file=- >/dev/null
  fi
}
if [ -n "$billing" ] && ! $dry; then
  openssl rand -base64 32 | tr -d '\n' | secret CALENDAR_TOKEN_KEY
  printf placeholder | secret GOOGLE_OAUTH_CLIENT_ID
  printf placeholder | secret GOOGLE_OAUTH_CLIENT_SECRET
  # 線上支持 stays off while these are placeholders (docs/firebase-setup.md).
  printf placeholder | secret ECPAY_HASH_KEY
  printf placeholder | secret ECPAY_HASH_IV
  # 週報 is not sent while this is a placeholder.
  printf placeholder | secret RESEND_API_KEY
fi

# 10. Budget alert to the account owner, and its notices to cloudBudgetNotifications
# (支持頁's cloud costs): both projects' budgets publish to the one topic in
# prod. Connecting it needs pubsub.topics.setIamPolicy there, which lets
# Cloud Billing grant itself the publishing.
if [ -n "$billing" ]; then
  budget_project=marthasit
  budget_topic="projects/$budget_project/topics/cloud-budget"
  if ! budgets="$(gcloud billing budgets list --billing-project="$project" --billing-account="$billing" \
    --format='csv[no-heading](displayName,name,notificationsRule.pubsubTopic)' 2>/dev/null)"; then
    # A dry run of a new project cannot list yet; otherwise, not knowing, make nothing.
    $dry || { echo "Cannot list the budgets; run again in a few minutes" >&2; exit 1; }
    budgets=""
  fi
  found="$(printf '%s\n' "$budgets" | awk -F, -v n="martha-$env_name" '$1 == n { print; exit }')"
  IFS=, read -r _ budget_name connected <<<"$found"
  if [ -z "$connected" ]; then
    if ! gcloud pubsub topics describe cloud-budget --project="$budget_project" >/dev/null 2>&1; then
      run gcloud pubsub topics create cloud-budget --project="$budget_project"
    fi
    if [ -z "$found" ]; then
      run gcloud billing budgets create --billing-project="$project" --billing-account="$billing" --display-name="martha-$env_name" \
        --budget-amount=300TWD --threshold-rule=percent=0.5 --threshold-rule=percent=0.9 --threshold-rule=percent=1.0 \
        --filter-projects="projects/$project" --notifications-rule-pubsub-topic="$budget_topic"
    else
      run gcloud billing budgets update "$budget_name" --billing-project="$project" \
        --notifications-rule-pubsub-topic="$budget_topic"
    fi
  elif [ "$connected" != "$budget_topic" ]; then
    echo "Budget martha-$env_name publishes to $connected, not $budget_topic: left as it is" >&2
  fi
fi

cat <<EOF

Done with the automatic part. By hand, once (docs/firebase-setup.md):
  1. Firebase console › Authentication › Sign-in method › Google: enable.
     Copy the Web client ID into app/config/$env_name.json as GOOGLE_SERVER_CLIENT_ID.
  2. Cloud Messaging › Web Push certificates: generate; copy into FCM_VAPID_KEY.
  3. Google Calendar: OAuth consent screen and a Web OAuth client, then replace the placeholders:
       printf %s '<client id>' | gcloud secrets versions add GOOGLE_OAUTH_CLIENT_ID --project $project --data-file=-
       printf %s '<secret>' | gcloud secrets versions add GOOGLE_OAUTH_CLIENT_SECRET --project $project --data-file=-
  4. Deploy: scripts/deploy.sh $env_name
  5. Platform operator: scripts/as-owner.sh $project npx --prefix functions tsx functions/scripts/grant-operator.ts --project $project <your email>
  6. 線上支持 (ECPay), once the store's keys exist: docs/firebase-setup.md, 線上支持（綠界）.
EOF
