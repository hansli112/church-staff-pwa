<h1 align="center">
<picture>
<source media="(prefers-color-scheme: dark)" srcset="docs/readme/banner-en-dark.webp">
<img src="docs/readme/banner-en-light.webp" alt="Martha, sit: a serving schedule for your church team." width="100%">
</picture>
</h1>

<div align="center">

**Plan it together, and get notified when you serve.**

[![CI](https://github.com/hansli112/marthasit/actions/workflows/martha-ci.yml/badge.svg?branch=main)](https://github.com/hansli112/marthasit/actions/workflows/martha-ci.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

<a href="https://apps.apple.com/app/id6823826952"><img src="landing/media/en/app-store.svg" alt="Download on the App Store" height="44"></a>&nbsp;&nbsp;<a href="https://play.google.com/store/apps/details?id=app.marthasit&amp;hl=en"><img src="landing/media/en/google-play.png" alt="Get it on Google Play" height="44"></a>

[Web app](https://marthasit.com/home) ・ [Website](https://marthasit.com/en/) ・ [Features](https://marthasit.com/en/features) ・ [Guides](https://marthasit.com/en/blog/) ・ [繁體中文](README.md)

</div>

Martha, sit is an app for church teams on iPhone, Android and the web. Team members open it and see when they serve and what they're doing, without digging through group chats. It's free, with no paid features and no ads.

<p align="center"><a href="https://youtu.be/UhgTnFJtEzA">Watch the intro video on YouTube</a> (in Chinese)</p>

## Features

<p align="center">
  <img src="docs/readme/en-screens-1.webp" alt="See when you serve: Home lists your upcoming serving. Find a cover: tap “I can't make it” on the schedule" width="412">
  <img src="docs/readme/en-screens-2.webp" alt="Plan weeks at once: several weeks in one table. Church calendar: month view and event list" width="412">
</p>

<div align="center">
<table>
<tr>
<td><b>Team<br>members</b></td>
<td align="left">
See your upcoming serving on Home<br>
Get notified when you're scheduled, and a reminder before you serve<br>
Mark the days you can't serve<br>
Find a cover or swap with someone
</td>
</tr>
<tr>
<td><b>Arranging<br>serving</b></td>
<td align="left">
Several weeks in one table; drag a cell onto another week to swap<br>
When picking people, see who's unavailable and how often they've served this month<br>
Import from a photo of a schedule, or a PDF, Word or Excel file<br>
Share a month's schedule as a picture
</td>
</tr>
<tr>
<td><b>Calendar and<br>meetings</b></td>
<td align="left">
View and edit your church's Google Calendar in the app<br>
Arrange serving for events such as a Christmas night or a retreat<br>
Small group leaders fill in attendance, with a reminder if they forget<br>
Offering totals per meeting, not per person (off by default)
</td>
</tr>
<tr>
<td><b>Church<br>management</b></td>
<td align="left">
Send an invite link; people open it to join<br>
Admins, pastors, office staff and leads each have their own permissions<br>
Forward schedule changes to your own tools, for example to LINE through n8n<br>
Admins can export all of the church's data
</td>
</tr>
</table>
</div>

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
