import 'package:martha/data/backend.dart';
import 'package:martha/domain/models.dart';

/// What a contract test may do besides calling the [Backend]: make
/// accounts and sign in as them, and set up what only the backend or the
/// platform writes. One per adapter: memory_world.dart and
/// firebase_world.dart.
abstract interface class ContractWorld {
  Backend get backend;

  /// Registers a password account and leaves it signed in, verified unless
  /// [verified] is false. Returns its uid.
  Future<String> signUp(String email, {String name = '', bool verified = true});

  /// Signs in as an account made by [signUp].
  Future<void> signIn(String email);

  Future<void> signOut();

  /// Marks the email verified, as clicking the link does. The app sees it
  /// after [AuthGateway.reload].
  Future<void> verify(String email);

  /// Gives the account the platform operator claim and signs in as it.
  Future<void> makeOperator(String email);

  /// Adds a pending member, as a move does; [rosterIds] are the days that
  /// name them.
  Future<void> addPending(String churchId, PendingMember pending, {List<String> rosterIds = const []});

  /// Puts [group] where its ID says: a 小組 as only a move leaves one, in no
  /// service.
  Future<void> addSmallGroup(String churchId, SmallGroupDetails group);

  /// Connects Google Calendar to the church, as its signed-in admin going
  /// through Google's consent screen would, and picks calendar `cal-1`.
  Future<void> connectCalendar(String churchId);

  /// As its signed-in admin, takes the church's Google Calendar over from
  /// whoever connected it, with an account that can edit it.
  Future<void> takeOverCalendar(String churchId);

  /// Waits for the backend to have taken away every 還沒有人接手 row of the
  /// church (#267), which it does some time after the request is closed.
  Future<void> openCoversGone(String churchId);

  /// Waits for the backend to have taken the notifications of church
  /// [churchId] out of [uid]'s 通知列表, as it does once they left it.
  Future<void> notificationsGone(String uid, String churchId);

  /// Waits for the backend to have taken away whoever waits for 通知同工
  /// in the church, as it does once a change is undone.
  Future<void> plannedGone(String churchId);

  /// Moves the church's deletion [ago] into the past.
  Future<void> backdateDeletion(String churchId, Duration ago);

  /// Makes photo recognition fail as when Gemini is down. The emulators
  /// reach no Gemini, so there it always is.
  Future<void> stopPhotoReading();

  /// Puts [n] in [uid]'s 通知列表, as a push the backend sent (#89).
  Future<void> addNotification(String uid, NotificationItem n);

  /// [uid]'s profile as only the push setup made it: a 推播狀態 and nothing
  /// else, no name (#175).
  Future<void> leaveOnlyPushStatus(String uid);

  /// Turns on `platform/app.showNotificationsOff` (#341), as the operator does.
  Future<void> showNotificationsOff();

  /// Whether [uid] has a device that gets notifications: one with a push
  /// token, or none.
  Future<void> setDevice(String uid, {required bool on});

  /// [uid] turned notifications off in their phone's settings, its token
  /// still kept; [another]: they have a tablet with a token too.
  Future<void> turnOffInSystem(String uid, {bool another = false});

  /// The church as another device of the signed-in account reads it: one
  /// that changed nothing there.
  ChurchData anotherDevice(String churchId);
}

/// The password every contract account uses.
const contractPassword = 'secret123';
