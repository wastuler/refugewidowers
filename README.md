# Refuge Widowers – iOS App

A SwiftUI app for a Christian brotherhood of widowed men, built around the Refuge Widowers ministry (refugewidowers.com). Its default **Refuge** style is a rugged outdoors look: pine and moss greens, timber, canvas and campfire orange, topographic map line backgrounds, mountain ridgeline headers, and heavy condensed trail-sign type.

**Requirements:** Xcode 16 or later, iOS 17 or later, iPhone. Bundle ID: `com.renewedjoystudios.refugewidowers`.

## Profiles and the retreat application

Profiles include everything from the REFUGE Retreat Application (the monday.com form), split by who can see it:

| Public profile (members can see it) | Private application (only the member and Refuge admins) |
|---|---|
| Display name, city/state, portrait photo | Full name, initials, email, mobile phone, street address and ZIP |
| Occupation, church | Wife's name, date of her passing, cause of death, testimony (2,000 characters) |
| Military / first responder badge, retreat **Season** badge (e.g. Season 6) | Children's names and ages, whether they live with him, remarried? |
| Number of children, year widowed (optional), bio | Pastor letter yes/no, how he heard about Refuge |
| Social media link (optional) | Family photo, hoodie size, dietary restrictions, emergency contact |

The application is under **Profile → Retreat Application**, and the Apply button on each retreat opens it too. A member can save a draft at any time. **Submit** turns on once all 22 required items are filled in. The application is saved to `applications/{uid}` in Firestore, and the family photo to `applications/{uid}/family.jpg` in Storage. The Refuge team reviews applications in the Firebase console, or in an admin tool added later.

## Push notifications

Team messages arrive as iOS notifications. Tapping one opens the Inbox, and the app icon's badge shows the number of unread messages.

**How it works.** Each device registers with Firebase Cloud Messaging and saves its token to `fcmTokens/{uid}`, and every device subscribes to the `all` topic. When an admin sends a message (`announcements/{id}`), the Cloud Function `notifyTeamMessage` in `firebase/functions/index.js` runs:
- **Everyone** messages go to the `all` topic.
- **Season** and **chosen-member** messages go only to those men's devices, and dead tokens are removed.

The app asks for notification permission after a member creates his profile. Members can also turn it on in **Profile → Notifications**.

**One-time setup:**
1. **Apple Developer → Certificates, IDs & Profiles → Keys → +.** Name the key "Refuge Push", check **Apple Push Notifications service (APNs)**, then create it and download the `.p8` file. Note the **Key ID** and your **Team ID**.
2. **Firebase console → Project settings → Cloud Messaging → Apple app configuration → APNs Authentication Key → Upload.** Upload the `.p8` with its Key ID and Team ID.
3. **Xcode:** the project already includes the Push Notifications entitlement (`Config/RefugeWidowers.entitlements`) and the remote-notification background mode. With automatic signing, Xcode adds push to the App ID the first time you build.
4. **Deploy the function and rules.** Cloud Functions require the Blaze plan:
   ```
   cd firebase/functions && npm install && cd ..
   firebase deploy --only functions,firestore:rules
   ```
5. Test on a **real iPhone**, not the simulator. Allow notifications, send yourself a message from the Admin Console, and lock the phone.

## Admin accounts

Admins get an **Admin Console** at the top of the Profile tab, plus delete options throughout the app.

| Area | What admins can do |
|---|---|
| **Members** | See every profile (search by name, city or church), open a member's retreat application, make him an admin or remove admin access, **Remove Member** (deletes his profile, photo and posts and blocks him from posting), or allow a removed member back in |
| **Applications** | Read every submitted application (or drafts), see the family photo, export or share it as text, delete it |
| **Reported posts** | See each report next to its post, then delete the post or keep it |
| **Community board** | Delete any post or any reply (long-press a reply); post announcements as **Refuge Team** |
| **Retreats** | Open any retreat Refuge without a code; delete any photo, highlight or message (long-press a message); set the access code; see the roster and remove someone from a Refuge |

**Leadership tags.** Admin, Staff and Guide tags appear next to a man's name on his profile, his posts and replies, and in retreat messages. Admins set Staff and Guide in **Admin Console → Members → (member) → Leadership Tags**. The Admin tag comes from **Make Admin**. Each member can also have one **status** tag: **Prospect** (interested or applying), **Invited** (invited to a retreat) or **Attendee** (has attended). Admins set it under **Member Status** on the same screen. Tags live in `roles/{uid}` (`staff`, `guide`, `status`), and admins in `admins/{uid}`. Members can read both but can't change them.

**Messages from the team.** Admins can message members from **Admin Console → Send a Message**, or with the compose button in the Inbox. A message can go to:
- **Everyone**, including men who join later
- **A Season:** every man whose profile shows that retreat Season, such as Season 6
- **Chosen members**, picked from a searchable list

Members read messages in the **Inbox**: the tray icon at the top of the Refuge tab, which shows the unread count. Unread messages show a banner on Refuge and a badge on the Refuge tab. Messages go one way; members reply through Contact Refuge. Messages are stored in `announcements/{id}`. A Season message goes to the men who had that Season on their profile when it was sent. New messages also arrive as iOS notifications; see **Push notifications** below.

**Making the first admin:**
1. Sign in to the app and create your profile.
2. Go to **Profile → About This App → Copy Member ID**.
3. In the Firestore console, create a collection called `admins` with one document whose ID is that Member ID. Any field works, for example `name: "Wayne"`.
4. Restart the app. The Admin Console appears.

After that, add other admins from **Admin Console → Members → Make Admin**. Admins can't remove themselves or take away their own admin access, so the app can't end up with no admin.

**Testing without Firebase:** in a Debug build, **About This App** has an *Admin test mode* switch. It turns on the board and Refuge delete tools for the content on that device.

The security rules enforce all of this on the server, so admin access can't be faked from a modified app. Re-deploy them after updating: `firebase deploy --only firestore:rules,storage`.

## Version and build numbers

The version and build numbers are stored in `Config/Version.xcconfig`, which is part of the repo, and Xcode reads them from there. The About This App screen shows them too.

```
MARKETING_VERSION = 1.0          // the version users see
CURRENT_PROJECT_VERSION = 1      // build number; must go up for every upload
```

```
./scripts/bump-build.sh                 # add 1 to the build number
./scripts/bump-build.sh --git           # set the build number to the git commit count
./scripts/bump-build.sh --version 1.1   # set a new version and add 1 to the build
```

Don't type version numbers into the target's General tab. That saves them in the project file, and those values override the xcconfig.

## Appearance (style sheets)

The app ships with two style sheets, defined in `Theme/Theme.swift`. Members switch between them in **Profile → Appearance**, and the choice is saved on the device.

| | **Refuge** (default) | **System** |
|---|---|---|
| Colors | Pine, moss, timber, canvas, campfire orange | Apple semantic colors (`label`, `systemGroupedBackground`, `systemBlue` …) |
| Light/Dark | Always dark | Follows the device setting |
| Headings | Heavy condensed type, all caps | San Francisco bold, normal case |
| Reading text | Serif | San Francisco |
| Backgrounds | Topographic lines, mountain-ridge headers | Plain grouped background, simple banners |
| Nav and tab bars | Custom dark bars | Standard iOS bars |

Each style sheet is a `StyleSheet` value with the same set of colors and type settings. Views only use `Theme.*` (for example `Theme.ember` and `Theme.heading(20)`) and never hard-code a color. To change a color in either look, or to add a third look, edit or add a `StyleSheet`.

## Getting started

1. Unzip the folder and open `RefugeWidowers.xcodeproj`.
2. Under **Signing & Capabilities**, pick your team.
3. Run the app on a simulator or on your iPhone.

The project uses Xcode 16 synchronized folders, so any Swift file you add under `RefugeWidowers/` is part of the target automatically.

## What's in the app

| Tab / Area | What it does |
|---|---|
| **Refuge** (home) | Hero header, countdown to the next retreat, a grid of links to every section, a verse of the day (KJV), the latest community posts, and the founder's quote |
| **Events** | Upcoming and past events with filters (Retreat, Conference, Gathering, Outdoors, Prayer, Online). Each event has a detail page with RSVP, directions and share |
| **Retreats** | Fall 2026 and Spring 2027 retreats on Lake Lanier, what to expect, Apply and Sponsor links |
| **Retreat Refuge** (private) | One private space per retreat, opened with an access code. It has **Photos** (multi-photo upload, full-screen viewer, share, delete your own), **Highlights** (stories from the weekend) and **Messages** (a group chat) |
| **National Conference** | July 30–31, 2027: countdown, what to expect, "I'm interested" sign-up, contact link |
| **Community** | Message board with categories (Encouragement, Prayer Request, Fatherhood, Question, Testimony, Get Outside), replies, an "I'm praying" button, and report, block and delete |
| **Field Notes** (blog) | Devotional posts, each with a KJV scripture card |
| **Media** (button on the Refuge tab) | YouTube videos and photo-album links shared by the team. Filter by type or by retreat Season. Videos play inside the app with thumbnails; albums open their link (Google Photos, iCloud shared album and so on) and can have a cover photo. Admins add items with **+**, and the title fills itself in from YouTube. To remove an item, long-press it |
| **Find a Local Group** (The Ministry list on the Refuge tab) | Satellite map with group pins, search by city or ZIP, "use my location," groups sorted by distance, detail sheet with directions and "Ask to join" |
| **Profile** | Create or edit a profile (photo, name, city/state, optional year widowed, kids at home, bio). You need a profile to post, reply, pray, or add to a retreat Refuge. The Profile tab also has ministry info and links |
| **Pack List** | Partner ministries and recommended books for men and for kids, from the ministry's Resources page |

### Test access codes for retreat Refuges

| Retreat | Code |
|---|---|
| Fall 2026 | `LANIER-FALL26` |
| Spring 2027 | `LANIER-SPR27` |

In offline mode the codes are set in `Data/SeedData.swift`. In online mode they're stored in Firestore under `retreatSecrets`; see Firebase setup.

## Content: real vs. placeholder

- **From refugewidowers.com:** retreat dates and location (Lake Lanier, North Georgia), who the retreats are for, sponsored guest spots, retreat focus areas, conference dates, founder story and quote, resources list, and links (Apply, Sponsor, Guides, Contact).
- **Placeholders written for this build** (replace them before release):
  - The blog posts. The site has no blog.
  - Events marked **SAMPLE**.
  - All local groups. The site lists no chapters.
  - The conference "what to expect" pillars.

All content lives in `Data/SeedData.swift`.

## Architecture

```
RefugeWidowers/
  App/            App entry + tab bar
  Theme/          Colors, fonts, UIKit appearance, reusable components
  Models/         Content models + member-generated models (Codable)
  Data/           SeedData (ministry content), CommunityStore (state + persistence)
  Views/          Home, Events (events/retreats/conference), Community, Blog,
                  Groups, Profile, RetreatSpace
```

`CommunityStore` (an `@Observable` class injected with `.environment`) holds all member data and runs in one of two modes:

- **Online (Firebase):** turns on automatically when `GoogleService-Info.plist` is in the app. Board posts, replies, "praying," retreat photos, highlights and messages sync live between members through Firestore listeners. Photos and profile pictures are stored in Firebase Storage.
- **Offline:** used when there's no config file. Everything is saved on the device only, so the app still runs with no setup.

The Profile tab shows which mode the app is in, plus a Retry button if the connection fails.

## Firebase setup (one time)

1. **Create the project.** In the [Firebase console](https://console.firebase.google.com), create a project and add an **iOS app** with bundle ID `com.renewedjoystudios.refugewidowers`.
2. **Add the config file.** Download `GoogleService-Info.plist` and drag it into the `RefugeWidowers/` folder in Xcode, next to `App/`. Xcode 16 picks it up automatically.
3. **Turn on the services:**
   - **Authentication** → Sign-in method → enable **Anonymous**.
   - **Firestore Database** → create a database in production mode.
   - **Storage** → create the default bucket.
4. **Deploy the security rules** from the `firebase/` folder:
   ```
   npm install -g firebase-tools
   firebase login
   cd firebase
   firebase use --add          # pick your project
   firebase deploy --only firestore:rules,storage
   ```
   If you don't want to use the command line, paste `firestore.rules` and `storage.rules` into the Rules tabs in the console instead.
5. **Set the retreat access codes.** In Firestore, create a collection called `retreatSecrets` with one document per retreat:
   | Document ID | Field |
   |---|---|
   | `fall-2026` | `code` = `LANIER-FALL26` |
   | `spring-2027` | `code` = `LANIER-SPR27` |

   Codes must be **uppercase**. The app can never read these documents. The security rules check the code a member types, so a wrong code is rejected by the server.
6. **Add moderators.** Create `admins/{uid}` with any field, such as `name: "Wayne"`. Admins can read `reports` and delete any post or retreat item. You can find a user's uid under Authentication → Users.
7. **Post a welcome message.** In online mode the board starts empty. Create the first post from the app with a moderator account.

Firebase is added as a Swift Package (`firebase-ios-sdk`, version 13.x, with Auth, Firestore and Storage). Xcode downloads it the first time you open the project.

### Firestore layout
```
applications/{uid}                     retreat application (private: applicant + admins)
media/{id}                             Media tab videos and album links (admins write)
profiles/{uid}
posts/{postId}                         replies + prayingIDs stored on the post
reports/{id}
retreats/{retreatId}/members/{uid}     created only with the correct code
retreats/{retreatId}/photos|highlights|messages/{id}
retreatSecrets/{retreatId}             code (never readable by the app)
admins/{uid}
Storage: avatars/{uid}, media/{id}.jpg, applications/{uid}/family.jpg, retreats/{retreatId}/photos/{id}.jpg
```

## Still to do before the App Store

1. **Sign in with Apple.** Right now each install signs in anonymously. That means a member who deletes the app or switches phones loses his account. Link Sign in with Apple to the anonymous user so accounts carry over.
2. **User-generated content requirements (App Store Guideline 1.2).** Report, block and the moderation queue already exist. Still needed:
   - a terms (EULA) screen that members accept before posting
   - a contact link for moderators
3. **Protect replies.** Replies are stored on the post itself, and the rules allow any member to change the `replies` field. That's fine for a small, trusted group. If the community grows, move replies into a subcollection with per-author rules.
4. **Content management.** Move events, blog posts and groups into Firestore so the ministry can edit them without an app update.
5. **Permission from the ministry.** Get Refuge Widowers' approval to use their name, content and founder quote.
