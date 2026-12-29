<div align="center">

<img src="app/web/icons/Icon-512.png" alt="" width="112" height="112">

# Martha, sit

**A serving schedule for your church team.**<br>Plan it together, and get notified when you serve.

[![CI](https://github.com/hansli112/marthasit/actions/workflows/martha-ci.yml/badge.svg?branch=main)](https://github.com/hansli112/marthasit/actions/workflows/martha-ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

<a href="https://apps.apple.com/app/id6823826952"><img src="landing/media/en/app-store.svg" alt="Download on the App Store" height="44"></a>&nbsp;&nbsp;<a href="https://play.google.com/store/apps/details?id=app.marthasit&amp;hl=en"><img src="landing/media/en/google-play.png" alt="Get it on Google Play" height="44"></a>

[Web app](https://marthasit.com/home) ・ [Website](https://marthasit.com/en/) ・ [Features](https://marthasit.com/en/features) ・ [Guides](https://marthasit.com/en/blog/) ・ [繁體中文](README.md)

</div>

<p align="center">
  <img src="docs/readme/en-home.webp" alt="Home lists your upcoming serving and events" width="174">
  <img src="docs/readme/en-plan.webp" alt="Arrange serving: several weeks in one table" width="174">
  <img src="docs/readme/en-calendar.webp" alt="Calendar with the month view and a list of events" width="174">
  <img src="docs/readme/en-attendance.webp" alt="Attendance for each small group meeting" width="174">
</p>

Martha, sit is an app for church teams on iPhone, Android and the web. Team members open it and see when they serve and what they're doing, without digging through group chats. It's free, with no paid features and no ads.

## Features

### Team members
- See your upcoming serving on Home
- Get notified when you're scheduled, and a reminder before you serve
- Mark the days you can't serve
- Find a cover or swap with someone

### Arranging serving
- Several weeks in one table; drag a cell onto another week to swap
- When picking people, see who's unavailable and how often they've served this month
- Import from a photo of a schedule, or a PDF, Word or Excel file
- Share a month's schedule as a picture

### Calendar and meetings
- View and edit your church's Google Calendar in the app
- Arrange serving for events such as a Christmas night or a retreat
- Small group leaders fill in attendance, with a reminder if they forget
- Offering totals per meeting, not per person (off by default)

### Church management
- Send an invite link; people open it to join
- Admins, pastors, office staff and leads each have their own permissions
- Forward schedule changes to your own tools, for example to LINE through n8n
- Admins can export all of the church's data

Sign in with Apple, Google or email.

> [!NOTE]
> The old self-hosted version is on the [`selfhost`](https://github.com/hansli112/marthasit/tree/selfhost) branch and is no longer updated. To move over, see the [migration guide](https://marthasit.com/blog/move-from-self-host/) (in Chinese).

## Development

Built with Flutter and Firebase. To run the in-memory demo church, with no Firebase project or network needed:

```sh
cd app
flutter run -d chrome --dart-define=MARTHA_ENV=demo
```

More (in Chinese): [architecture](docs/architecture.md), [development](docs/development.md), [data model and permissions](docs/data-model.md).

## Self-hosting

The hosted version is the only supported way to use Martha, sit. The code is public under MIT and you can deploy it yourself, but that is **not supported**: there is no setup wizard and no upgrade guide, and you're on your own with problems. To leave the hosted version, an admin can download all data from Church info → Export data.

To start, see `scripts/firebase-project.sh` and [`docs/firebase-setup.md`](docs/firebase-setup.md) (in Chinese).

## License

The code is under the [MIT License](LICENSE). The "馬大別忙" (Martha, sit) name and the icon are not covered by it; please rename your fork.

We hope every church can use it for free, so please don't package it as a commercial product and sell it. This is a request, not a license condition.

Questions: [support@marthasit.com](mailto:support@marthasit.com)
