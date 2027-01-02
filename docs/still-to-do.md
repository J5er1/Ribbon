# Still to do

What is built but not yet switched on, and what it is waiting for. Each item
says what happens until it is done, so nothing here is a silent failure.

## 1. A mark follows its words — the migration, applied on 4 October

`supabase/migrations/20261002120000_ribbon_a_mark_follows_its_words.sql`
is on the live project (recorded as `20261004042514`): `highlights` has
`start_words`, `end_words` and `words_source`, and all four checks are
validated (docs/deviations.md A60, I37). It was rehearsed there in a
transaction that was rolled back: a phrase with its words, a mark across two
verses and an old client's whole-verse row were accepted; words without a
source, two sets inside one verse, a negative position, an empty set, a null
inside a set and an empty source were refused. Nothing was left behind, and
the one existing mark — a whole verse — was untouched.

So the builds that write the words can ship. Older builds never name the
columns and are unaffected.

## 2. Notifications: built, not switched on

Push is built end to end and deployed: the database writes each of the six
as it happens, the `push` function on the live project delivers them, and
both apps register for them and stop posting their own once the server is
delivering (docs/deviations.md I33, A56). **Nothing is delivered by push
until the keys below exist.** Until then every phone keeps posting its own
notifications from the background pull, exactly as before — late, and
never for "Ruth is reading Mark" or a thinking-of-you sent to a closed app.

The same keys switch on the Live Activity (I34), which is started by push.

### Apple — iOS push, the Live Activity, the widget

In the developer portal (Certificates, Identifiers & Profiles):

1. **Identifiers → `bible.ribbon.app`**: turn on **Push Notifications** and
   **App Groups**.
2. **Identifiers → App Groups**: register `group.bible.ribbon.app`, and
   assign it to `bible.ribbon.app`.
3. **Identifiers → +**: register the widget's App ID,
   `bible.ribbon.app.widgets`, with **App Groups** on and the same group.
4. **Keys → +**: an **Apple Push Notifications service (APNs)** key.
   Download the `.p8` (it can be downloaded once) and note its Key ID and
   the Team ID.
5. **Supabase → Edge Functions → Secrets** (project `ribbon`):
   `APNS_KEY_ID`, `APNS_TEAM_ID`, `APNS_PRIVATE_KEY` (the whole `.p8`).
6. **GitHub → Actions → TestFlight → Run workflow**, with **refresh
   profiles** ticked, once — so match makes both App Store profiles again
   with the new capabilities.

> Until steps 1–3 and 6 are done, **the TestFlight build on `main` fails at
> signing**: the app now asks for push and the App Group, and carries the
> widget extension, and the old profiles cover neither. The simulator build
> in CI is unaffected.
>
> Today it stops sooner still: the lane has failed on every run since at
> least 11 September, three seconds in, because `ASC_KEY_ID` and
> `ASC_KEY_CONTENT` are not set as repository secrets. Xcode Cloud's Default
> workflow archives every merge to `main` on its own; whether it hands those
> builds to TestFlight is set in App Store Connect. The version line under
> You now says which build a phone has (I36).

### Firebase — Android push

1. Create a Firebase project and add two Android apps: `app.readribbon`
   and `app.readribbon.debug` (the APK at readribbon.app/apk is the debug
   one).
2. Download `google-services.json` and commit it at
   `android/app/google-services.json`. The build reads it directly; there
   is no plugin to add.
3. **Project settings → Service accounts → Generate new private key**, and
   set the whole JSON as the Supabase secret `FCM_SERVICE_ACCOUNT`.

### How to know it is on

`https://noyccfkaotuvhhaoccck.supabase.co/functions/v1/push` answers
`{"ios": true, "android": true}` once both sets of keys are in (it says
`false` for each today). Then, on a phone: sign in, allow notifications
when the app asks, and have someone in the room leave a note.

## 3. The room's live channel — closed on 25 September

`realtime.messages` now carries the migration's two policies
(`ribbon_room_channel_read`, `ribbon_room_channel_write`), applied to the
live project on 25 September 2026: a private join is refused unless the
account is a member of the room, and both apps' private join is accepted for
members. They never landed before because the file's `alter table ... enable
row level security` needs the table's owner, which `postgres` is not on a
hosted project, and the block's catch-all swallowed that error and both
policies after it. The file now asks for that only where it is off, and no
longer swallows errors.

Builds before A63 fell back to a public channel when a private join was
refused, and stayed there until the room was opened again — and a private
and a public channel with the same name do not hear each other. From A63 no
build joins public: a refused join tries the private one again. Once every
phone is on such a build, turn off public channels in the project's Realtime
settings, so a room's channel can only ever be private. Builds from before 14
September (#14) join public only and will not see anyone on a current build.

## 4. One account, whichever door

The browser join (deviation 22) signs in with the emailed code. In the app,
the same person is the same account only through the same door — the
emailed code, with the same address; the browser sign-in the app leads with
(Auth0) makes a different account. The fix is an Auth0 application for
`readribbon.app` (callback, logout and web-origin URLs), after which the
invite page can use it too.

## 5. Email that reaches people outside the team

If invitees do not receive sign-in codes, Supabase is sending with its
built-in mailer, which delivers only to the project's own team and only a
few an hour. Set a custom SMTP provider under Authentication → Emails →
SMTP (Resend, Postmark and SES all work).

## 6. Seen on a real phone

Built and compiled, never yet watched on hardware: the note unfurl (I32 —
a display link redraws the chapter for 400 ms), the widgets and the Live
Activity (I34, A57), and the ongoing "is reading" line on Android (A56).

Following (A58, I35) most of all, with two phones in one room:

(On two iPhones the page is shared now: §15. These are for Android.)

- Follow someone and read along: the page should hold while they read and
  move a few lines at a time, easing, never backwards unless they went back.
- Put their phone down for a minute: yours should not run on past them.
- Follow each other: neither page should move with nobody touching it.
- Scroll once while following: the page goes back to them. Scroll again:
  the follow ends, and "back to where you were" is offered.
- With VoiceOver or TalkBack on: the page moves only when their line leaves
  the screen, and a screen-reader scroll ends the follow.
- Answer a message and come back within fifteen seconds: nobody should
  have left the room.
- Follow someone resting at the end of a chapter, or on its card: your
  page shows the end of that chapter, not the next one's head (A59).
- Before any of it, check each phone's build: the version line under You
  says it on both (I36).
- Afterwards, the project's Realtime logs should show no new
  `ClientPresenceRateLimitReached`.

And what A64 changed, on the same two phones:

- Follow someone and leave both phones alone: the follower's screen stays
  on while they read, and sleeps once they are idle or gone.
- Turn the reader's phone to airplane mode for fifteen seconds and back:
  the follower keeps moving afterwards. Do the same with a second device
  signed in as the follower, opened and closed.
- Follow a reader still on an older Android build: if the page stalls,
  within about thirty seconds it should move again.
- Both phones on the New King James: "LORD" reads LORD in Psalm 3, and the
  copyright line sits under each chapter. One on the New King James, the
  other on the Berean: following lands on the same words.

What's new (A65): update over an older build and open the app — the screen
shows "Staying on the same page" with its five pictures moving. Then You →
What's new: both releases, newest first, each under its day; Done, back and
Esc go back to You, and the next launch does not show it again.

The held word's line (A66), on both phones: hold a word of Exodus 15 near
the foot of the screen, so the verses run on under the toolbar. The line
sits on its own dark capsule, the Hebrew large and clear with every point,
and no verse shows through it — on the iPhone the glass blurs what is under
it, on Android it is a faint trace at most. Do the same in a Greek book. On
the iPhone, "the verse" is now the first thing on the bar; on a small
phone the verbs all stay on the screen and the inks scroll. Known edge: a
room of three or more, part of a verse selected, at 320 points (Display Zoom)
or a large text size, works out 20–35 points wider than the screen on paper,
on both phones — look at it there; if the bar runs off the edge it needs a
design call (a shorter "the verse", or the verbs on two rows). In a paused
room, "New notes need the room…" sits on the same glass. With Reduce
Transparency on (iPhone), the capsule is solid.

The page going to the verse (I40), on an iPhone — on each of the owner's
two, since one is on iOS 27:

- Open a book where you left off partway through a chapter: it opens on
  your verse, not the chapter's head. The same from a named place (a note,
  a shared verse) in another chapter, above and below where you are.
- Two iPhones on the New King James, the follower in a chapter the leader
  is not in, nothing streamed yet in either: within a few seconds the
  follower's page is on the leader's verse, and steps after them as they
  read — never left at a chapter's head.
- While following, drag the page once: it goes back where it was (the
  rubber band); drag again: the follow ends.
- With Reduce Motion on: the steps fade rather than glide, and land in the
  same place.
- Fling the page while following (the rubber band), and let go: it comes
  back where it was, and the follow carries on stepping afterwards — the
  fling is ended by setting the offset where it is, and if iOS keeps
  reporting it as decelerating the follow would wait.

The front of the book (A67, I41), on both phones — compiled by CI, never
yet run on a phone:

- Your face → You: under your name, a ribbon for each room you are in,
  hanging from a hairline, of different lengths, each in your ink there
  (or the accent in a room of two). Under each, the room and "Mark 4", the
  book, or "between books". Touch one: the menu closes on that room.
- Finish a book, or open You on a phone that has one: its ember is under
  your ribbons with who you read it with. Touch it: its record opens inside
  You, with no "Read it again"; touch a verse in it: the book opens there,
  in its own room. Leave a room that has an ember: the ember stays, with no
  name under it.
- At the foot, the colophon: the Wave, the version, "Set in Literata and
  Alegreya Sans.", the credit. On Android, touching the version still
  checks for an update.
- Text: each version shows the verse you are at in its own words; a
  licensed one only once its chapter has come. Move the size: the page
  under it grows, with its verse numbers. The World English in a Gospel,
  red letter on: the words of Jesus turn red in the preview.
- The chosen version, the room you are in, and onboarding's choice are
  marked by a ribbon laid into the top of the tile. In a room of three, the
  ink picker's inks are ribbons, yours the longest.
- Notifications in a room of two: their faces over the switches, "When
  Ruth opens the book", and the sentence the phone will say under "Notes
  left for you". Quiet hours: drag either end of the band; tap the band
  and the nearer end comes there; set both ends to the same time and it
  says "No quiet hours".
- A scroll that starts on the band, or on iPhone on the size, moves the
  page and changes nothing. A drag sideways still moves them.
- Text, opened with no book open on a phone just started: the versions'
  verses fade in under their names, rather than jumping in; with reduce
  motion on, they still fade.
- At the largest text size: the room names under the ribbons and the
  books under the embers wrap rather than ending in "…"; on iPhone the
  three hours under the band do not run into each other.
- Android with a keyboard: Tab reaches each end of the band, which is
  ringed, and the arrows move it a quarter hour.
- With VoiceOver and TalkBack: each end of the band moves a quarter hour
  at a time and says its time; each ribbon says its room, its place and
  your ink there; the chosen version is said as selected.
- iPhone only (I41): the switches, the size and the band are drawn. With
  VoiceOver a switch is still a switch, on or off, and the size moves by
  half a point and says "19 point".
- What's new: update over an older build and open the app — "The front of
  the book", six pictures moving; reduce motion holds each still.

The page, the way you read it (A68, I42), on both phones:

- Update from the build before this one, with a text size, quiet hours and
  one room's switches changed first: everything is kept, and the app opens
  on the room, not on onboarding (I42's whole point on iPhone).
- With Bold Text off, Text → Weight at Book: the page looks exactly as it
  did. With Bold Text on before the update, the page is heavier after it,
  cleanly and on purpose (Book is 550 then). Lighter and Heavier change the
  letters, and only on the page and the preview — the
  original words' panel, the room and the cards keep their weight. On
  iPhone check the optical size has not changed with the weight.
- Bold Text on (iOS Accessibility → Display & Text Size; Android
  Accessibility → Display size and text): the page grows heavier at every
  weight, cleanly, with no smeared bold.
- A new line for every verse, on Mark 1 and Psalm 119: each verse in a
  paragraph starts its own line, the paragraph's first line keeps its
  indent, and poetry is unchanged. Mark a phrase, select across two verses,
  tap a number, open a note: all as before. Follow someone who has it off.
- Clearer verse numbers: brighter, and nothing moves.
- With a verse to a line, tap the blank beside the end of a verse's last
  line: that verse opens, not the next one.
- iPhone with VoiceOver: Line spacing and Weight read each stop by its own
  word (Close, Book, Open; Lighter, Book, Heavier), the chosen one as
  selected.
- The largest text size on the narrowest phone (iPhone AX3–AX5; Android
  200%): "Lighter" and "Heavier" are whole words on one line, a little
  smaller, never cut.
- With a verse to a line, open a note under a verse and close it again:
  nothing below the note jumps.
- Size at 28 with the largest text the phone allows: Psalm 119's indented
  lines still wrap and nothing is clipped.
- Android: with a book open behind You, change the size or a verse to a
  line, close You and raise the book with the fire: the same verse is on
  the reading line.

Sliders and typefaces (A69, I43), on both phones:

- With nothing moved, the page is exactly as it was, in Literata.
- Text → Typeface: each row shows your verse in its own letters; pick each
  in turn and read John 1 and Psalm 119 at 16, at 19 and at 28. The size
  looks the same in every face, nothing is clipped, Psalm 119's indents
  hold. On iPhone check Core Text found each face (not Literata standing
  in) and that Heavier is heavier in every one.
- Bold Text on: every face heavier, cleanly, no smeared bold. Garamond and
  Alegreya: Lighter is their regular, a little lighter than their Book.
- Hold a word on the page in each face: the original words' panel is still
  in Literata, its differing words in Medium.
- Drag each slider: the strip at the top changes as you drag, nothing under
  your finger moves, and the setting is written when you lift. Scrolled
  down to Margins, hold the slider: the strip appears under the bar, and
  goes a moment after you let go. No haptics anywhere.
- With VoiceOver or TalkBack each slider says a measure ("1.72, Book",
  "2 steps heavier than Book", "As set") and moves one position a swipe.
- Margins at the end, in a room with someone present: the note marks stay
  beside the words; open the presence panel — it is where it always was,
  never over a word, and the margin gives way before the words do. Follow
  someone with no margins: you land on the same words.
- Letter spacing at the end: words are still words; on Android look at
  "fi" and "fl" (ligatures may drop).
- Android: change the face or a margin with the book down under You, raise
  it: the same verse on the reading line.
- What's new: "Set in the type you read best", the ribbon walking the five
  faces; reduce motion holds it on the last.

The visual pass (A74, I44), on both phones unless it says. The iPhone
builds and parts of it were seen in a simulator; Android has not been
compiled yet:

- First, CI on the first push. Android compiles; `FireLightTest` passes,
  the fire's and the ember's outer edge at 4/255 or under (if Robolectric's
  Skia dithers more, the bound can be raised — the old paint was tens of
  levels); the page's and the pictures' number templates with the word
  joiner (`"$v\u2009\u2060"`) build and set the digits, then the two marks;
  `FiguresInARowSitLevelTest` passes.
- The fire in the room, on the tour card and in the widget; the embers on
  the shelf, on You, in a record and in What's new. No arc of light over
  the fire, no flat line of light across the well under it, no lit
  rectangle under an ember, no dark seam between two large ones; on
  Android, nothing of an ember's light in the next cell or behind its
  book's name, and the widget's glow not running under the book's name.
  The steady fire's glow is a little narrower and softer at the sides now
  — on purpose; the fire itself should look as it did.
- Find a verse number at a line's end (Exodus 36 had one, "westward. 33"):
  it goes down with its verse's first word. Hold a verse's first word: only
  the word is taken. Hold its number: the whole verse. Try for a hold
  between the thin space and the joiner: it should take the verse, as a
  hold on the number does, or nothing — never the number with the word.
- iPhone: select words. The highlight sits on them, the start handle's
  knob in the gap above the first line and not on the line before. Drag
  both ends and watch the loupe; select across a paragraph break, and
  beside a psalm's title (Psalm 3).
- The chapters: every figure one height, the grid level; on the iPhone the
  chapter you are in in the full ink and the rest quieter.
- A finished book's record, read in the New King James: with its chapters
  on the phone, the quotes are there at once; with the book not the room's
  open one and nothing on the phone, they fade in after a moment, and the
  open book still opens offline afterwards; in airplane mode, "Not on this
  phone yet." in each quote's place, then, the connection back, the quotes
  arrive without a tap. Never the Berean's words. A record in the Berean
  looks as it did.
- Record a two-second voice note: its wave runs the whole width of the
  note, evenly spaced; drag along it, and the bar under your finger is the
  one lit. On the iPhone, the tour's note card too.
- iPhone: scroll You, Text and Notifications. The tiles pass softly under
  the way back rather than being cut across under it; tap the bar's empty
  middle with a tile under it, and nothing opens. Hold a slider in Text:
  the strip is pinned at the bar's foot. In What's new the last lines fade
  above Done while there is more, and nothing is faded at the very end.
- iPhone: every off switch can be seen, its knob muted; on is as it was;
  VoiceOver still says a switch.
- iPhone: the tour's four cards are one width, and the fire card's well is
  clear of its title.
- iPhone: the version line under You says 0.5.0 and its build, and the
  archive gives no warning that the widget's version differs (ITMS-90473).
- What's new: update over the build before and open the app —
  "Light, and the finer points", four pictures moving: the ember's light
  coming up round it with no seam at the husk's edge, the quote arriving
  where "Not on this phone yet." was ("this iPhone" on the iPhone), the
  number going down with "The", the wave spreading and filling under a
  fingertip. On a narrow phone (an SE, or Display Zoom), the number and
  "The" past the second line's end stay inside the picture. On Android,
  Ruth's face on the note is a face, not a letter alone. Both palettes.
  Reduce motion holds each still. You → What's new: it heads the list.

A mark following its words (A60, I37) — compiled on both platforms by CI,
never yet run on a phone:

- Two phones on two versions, the Berean and the World English. Mark part
  of a verse on one: the other shows the same words in its own version,
  or the whole verse where they cannot be matched.
- Mark a phrase on Android, close the book, open it again: still a phrase
  (A60's toolbar defect).
- Hold a word: the verse lifts as always, and the line above the inks shows
  it in the Hebrew or Greek. Tap the line, then a word: its definition and
  grammar open under it. Hebrew reads right to left, and nothing is clipped.
- With a licensed version on one phone, open the panel: "In this room"
  shows its words once the chapter has come, and says so when it has not.
- Follow someone reading the other version: your page should land on the
  same words, not the same fraction of the verse.
- With VoiceOver or TalkBack: "the original words" on a verse opens the
  panel, and each word is read as its sound, its rendering and its grammar.

A room of twelve (A70), on both phones:

- Twelve people in one room (or a room seeded with twelve memberships):
  the faces round the fire sit in two rows of six, each a finger's width,
  no names, nothing counted. Seven sit as four and three. A thirteenth's
  invite says the room is full, in the app and in the browser.
- At six and below the seats are exactly as before, in one row.
- Someone joins a room of six: the row becomes two, and the faces move
  rather than jump; a person who leaves fades from their seat.
- The ink picker in a room of three or more: twelve ribbons on two rules,
  six each, round the wheel; yours hangs longest, one somebody holds is
  short and faint. On the narrowest phone every column is still a finger
  wide, and on the iPhone nothing is cut at the foot of the sheet.
- Bronze, jade, sky and iris on the page, as marks and as wash, beside
  the eight: each told apart from its neighbours at a glance, and in the
  gutter as a 6pt dot.
- A phone on the build before this one, in a room where someone picked
  jade: their face is a monogram and their marks are ochre there, and
  nothing else goes wrong.
- What's new: update over an older build and open the app — "Room for more
  of you", the faces seating from six to twelve and the four inks laid in;
  reduce motion holds the room full and all twelve hanging.

Being found (A72), on both phones (the migration is on the live project):

- Before it is applied: no "Find a room" row, no "Let this room be
  found", no Being found in You. After it, and a pull: all three appear
  without a reinstall.
- Being found starts at "I'm thirteen or older"; once said, the switch.
  Your line, typed and left, is kept; emptied, it is gone.
- Two rooms of two, A and B. Everyone in B says yes: B is found from A's
  account by its name, by its line, and by "mark" or "Mark 4" while it
  reads Mark. Until the last person in B says yes it is not found, and
  the switch says "You said yes. It opens once everyone has." without
  naming anyone.
- Someone not findable opens a found room: "To ask, let yourself be found
  first", and the row goes to Being found. Findable, they ask with a line:
  "You asked." and the tile says "asked". Taking it back clears both.
- In B, the ask is at the top of the room's menu with the asker's face and
  line. "Let them in": they arrive in the room on both phones (theirs on
  its next pull). "Not now": it goes, and the asker is told nothing.
- Block the asker from their face: the ask goes, they stop appearing in
  any search, and they cannot find B. Being found lists them by name;
  "Unblock" undoes it.
- Report a room and a person: "Thank you. It has been passed on." The
  rows are in `public.reports`, visible in the dashboard only.
- Delete an account that was findable: it can no longer be found.
- What's new: "A door, if you want one", the fourth face let in and the
  switch with its line; reduce motion holds both at their ends.

One screen into the next (I45), iPhone only. The way back, the faces, the
embers and the column were seen in a simulator; the hand-offs were not,
because each opens or starts a book:

- Swipe back from the edge on every pushed page: a person, a record, Text,
  Notifications, What's new from You, the finding pages, a join. On the
  room, and on You or the room's menu, a swipe from the edge does nothing,
  and the next tap still lands. Hold a slider in Text near the edge: it
  moves, the page stays.
- Tap a face at the hearth: their page grows out of the face; the
  chevron, the edge or a drag down puts it back. The presence line and a
  record's faces open the same page with the plain push.
- Tap an ember on the room's shelf, and one on your shelf in You: the
  record grows out of it, and goes back into it.
- From the menu, open a note on a person's page, or a quote on a record
  from your shelf: the menu goes down and the page is already there at
  the verse, its mark breathing — nothing coming up behind the menu. The
  same with a notification tapped while the menu is open.
- "Read it again" on a record: the book comes up over the record, and
  closing it is the room, not the record.
- Finish a book and "Start another": the page settles, then the chooser
  comes up. Choose: the chooser goes, the new fire is on the hearth, then
  the book comes up.
- Reduce motion: nothing grows — a face or an ember opens its page with
  the plain push — and the hand-offs fade in the same order.
- A person who has left nothing in a room: their name and face at the
  margin, like every other page.
- Android still runs each of those four hand-offs as two movements at
  once. The owner to say whether it should follow the iPhone.

The book put on the shelf, glass, and the room's jar (I46), iPhone only.
Seen in simulators; none of it on a phone:

- Reach the end of a book and stop: the fire stays lit, nothing is
  finished, and the other phones in the room still show it open. Tap "Put
  it on the shelf": the flames calm and fold into one, it shrinks and rises
  into the glass ember, the room's jar comes up under it, the ember drops
  in and the jar brightens, and the book closes. "Start another" the same,
  ending in the chooser.
- Someone else puts the book away while you are at its end: tapping still
  plays it for you, and the book keeps their day.
- The room's jar on the shelf: the room's books show through the stone,
  settled, none floating; tilt the phone and they roll to the low side and
  stand up again as it comes back. Lying flat, they stay put. With a dozen
  books, nothing pokes out of the neck. Watch it on the oldest phone to
  hand for dropped frames, on the room and at the finishing.
- Tap the jar: its page, the latest book first; a book opens its record
  out of its ember; the edge swipe brings you back.
- The fire everywhere it is drawn — the room, the tour's card, the
  chooser's glyphs, the rooms in the menu, the home-screen widget and the
  lock screen — is glass, still moving like fire, sitting in its coals.
- In the book, hold the Wave and sweep up: the page follows, corners
  rounding, the room under it; let go high or flick and it goes off the
  top; let go low and it settles back. Scroll the page from anywhere else,
  including just beside the Wave: it scrolls. Tap the Wave: it closes
  downward as before.
- Reduce motion: the fire still, the becoming three fades (fire, ember,
  jar), nothing moving in the jar, and the sweep closing with a fade.
- VoiceOver: the jar reads its books by name; the finishing reads the fire
  settling into an ember.
- Android: none of this is there. Until it is, a room with an Android
  reader finishes its book when they reach its end. Bring the finishing
  (the button), then the glass, the jar and the sweep; and What's new on
  both phones once both have it.

The room's foot (I47), iPhone only. Seen in a simulator; none of it on a
phone:

- The foot: the leather, its stitching and gilt edge, the ribbon over the
  gilt with its glint, the title, the faces' pill (the present ringed) and
  your face with its gear, all reachable one-handed; *pull the ribbon*
  gone once it has been pulled; the room scrolling under the cover, the
  cover down over the home bar.
- The foot's drawer: a swipe down on the cover, and the tab; the room
  dimming under it; a quiet day held a second (and said as marked), let
  go early and draining; another book begun; the ribbon's list; put away
  by a swipe down, a touch on the room, or the tab. A swipe up on the
  ribbon still opens the book, never the drawer. VoiceOver on the tab and
  the quiet day's action.
- The first-time hints, once each per launch and never under reduce
  motion: the stone's turn, the tab's dip, the page ribbon's dip.
- The greeting's name in the portrait's colour, across portraits of every
  colour: never too loud or too dark to read; ivory with none.
- A fire banking, and catching again, dimming and brightening its light
  over a moment.
- The first screen on the smallest phone and at the largest text size:
  the fire and its name above the fold, nothing clipped; the hearthstone
  and the room's light in each fire state, banked low.
- The room's sentences with people in it: someone reading, someone idle,
  two at once, someone who read this morning, a quiet day banked by
  someone, the ribbon left by someone else; each name and place going
  where it says. Alone with nothing to say: no sentence at all.
- The hearth's stone turning: a sideways swipe brings the jar to the
  front and back, a flick carries it; up and down on the fire are still
  the pull (A48), never the turn; a tap on whatever is round the side
  brings it in front; the jar in front opens its page. No jar before a
  book is finished. VoiceOver on both. Reduce motion: no turning, a cut.
- The jar's page: the note search, absent until somebody has left a note;
  a note found opens its book at it.
- Pull the ribbon up, or tap its title: one movement, the ribbon landing
  on the page's own with no jump. A short drag that is not a pull does
  nothing; scrolling the room past the foot still scrolls.
- In the book: the ribbon out from under the leather head, in the gutter
  clear of the notes' marks and the words, at every text size and margin,
  and on an iPad's centred column; the head behind the clock on a phone
  with a notch, an island, and neither. Tap the ribbon anywhere: the list.
  Pull it down from anywhere along it: home, the ribbon back out of its
  slot, the hand feeling the point of no return; a short pull settles
  back. Scrolling beside it still scrolls. A note's mark level with the
  tail can still be tapped (the tail's target overlaps the gutter there).
- The Wave: a tap goes home; the sweep up from it still goes home; Esc
  closes the book.
- What is behind the ribbon, from the drawer: choose a row and the book
  opens there once the list has gone. A note left for you and not yet
  found shows no words in the list.
- The foot held: on the ribbon, its title, and the bare leather, the
  drawer rises and the hand feels it; held again, it goes. Holding your
  rooms or your face does nothing but their taps.
- The ribbon's slack: taken hold of and moved across, it follows and
  swings back when let go; pulled, the page comes once the slack is taken
  up; a drag up from it still scrolls the page; a note's mark beside it
  still opens.
- The ribbon's play, on a phone at its full frame rate: the page's bounce
  coming in, the ribbon's swings, the page hanging from the finger and
  tipping as it falls, the spring back from a short pull — lively, never
  in the way of reading the first verse; none of it under reduce motion.
- Your name's colour: the colophon's sentence and its sheet; your
  picture's colour, ivory and each ink on the greeting and on You's title
  page; with no picture, ivory said and hung as chosen; kept across a
  relaunch.
- You: the title page, the name editable in place, each underlined word
  in the colophon opening its page, the dim red delete button and its
  question, Close at the foot.
- The chooser's *Read before, elsewhere*: absent with no books from rooms
  you have left; with some, their jar, each record, and *Read it again*
  beginning the book in this room. A closed room's books there too.
- The title card: the greeting coming up out of its blur, each hour's
  greeting on two lines at every text size, the sentences under it.
- The rooms page: several rooms' ribbons, the current one in full,
  switching by a ribbon; a room of three or more (your ink as a word);
  knocks; a full room; the closed rooms; Invite and Close at the foot.
- Glass tiles everywhere a page is, and paper again under Reduce
  Transparency.
- A paused room: its sentence, and the way in still opening the book.
- Long book names at large text sizes in the foot's title.
- Reduce motion: no glint, no flight, the page fading in and out.
- VoiceOver: the foot reads its title with the pull as a hint; the pill
  and your face read as your rooms and your settings; "Close the book" on
  the Wave and the ribbon; the name's sheet reads each colour and which is
  yours.
- `readings_delete` is on the live project (applied 20 October, recorded
  as `20261020023611`). Take an ember off on one phone; see it go from the
  other on its next pull, and its notes and marks with it. A build from
  before I47 does not drop it until it is updated.
- An open book cannot be taken off (only finished ones); the policy says
  so too.
- The question before a book goes on the shelf, at the end of a book;
  "Not yet" leaves the fire lit.
- On a phone: tilt and turn the phone upside down with the jar in front —
  the embers fall that way; shake it — they are thrown about, and the
  fire flares and settles. Lying still on a table, nothing moves.
- Android: none of it; Copy.kt gets the new words when it comes, and
  Android's pull must drop readings the backend no longer has, or an
  ember taken off on an iPhone stays on an Android phone.

## 7. The New King James's usage reporting, and its proxy

API.Bible asks apps to report each chapter shown (FUMS) with the
`meta.fumsToken` it returns, and to show the edition's copyright. The
copyright line is shown under every licensed chapter (A64); the usage
report is not sent. It sends a device and session identifier to API.Bible,
so it wants a decision, and a reading of the licence terms, before it is
built.

`supabase/functions/bible-proxy` now answers `cache-control: private,
no-store`. Redeploy it for that to apply; the apps no longer rely on it.

## 8. A room of twelve — the migration, applied on 16 October

`supabase/migrations/20261016120000_ribbon_a_room_of_twelve.sql` is on the
live project (recorded as `20261016014142`; docs/deviations.md A70). It
was rehearsed first in a transaction that was rolled back. Afterwards the
three ink checks are `memberships_ink_is_an_ink`, `highlights_ink_is_an_ink`
and `room_inks_ink_is_an_ink`, each accepting the twelve; `accept_invite`
refuses the thirteenth; `invite_preview` is still callable signed out and
`accept_invite` only signed in.

Shipped builds are unaffected: they still stop the invite sheet at six on
the phone, and they read the four new inks as no ink or ochre (A70).

## 9. Being found — the migration, applied on 18 October

`supabase/migrations/20261016180000_ribbon_being_found.sql`
(docs/deviations.md A72) is on the live project: eight pieces recorded as
`ribbon_being_found_*`, and `let_in`, which the owner ran in the SQL
editor. The behaviour was checked afterwards in a rolled-back transaction
(A72 lists what). Still to do by hand, in the dashboard: look at
`reports` there, and run the advisors (the new tables all have row-level
security on).

**Follow-up, found while writing it.** The `keep_in_place` repair covers
memberships and invites. Other tables carry a room or reading id that an
update policy checks only by author — notes, positions, quiet days,
ribbons, cards and their answers among them. Moving one of those rows
needs the id of a reading in a room you are not in, which nothing hands
out today (finding gives room ids, not reading ids), so it is not urgent;
but each should either pin its parent id the same way or check membership
on the new row as well as the old.

## 10. Closing a room — the migration, applied on 18 October

`supabase/migrations/20261018120000_ribbon_closing_a_room.sql`
(docs/deviations.md A73) is on the live project, in five pieces recorded
as `ribbon_closing_*`, rehearsed beforehand in a rolled-back transaction
(A73 lists what). Seen on a phone, both platforms:

- The room menu shows "Close this room" under "Leave this room" only once
  the phone has refreshed against the project. In a room of two, one yes
  reads "You asked to close this room…" with "Take it back"; the other
  person's yes closes it, and their phone offers the shelf at once.
- The first person's phone, on its next refresh, moves the room out of
  the list and into "Rooms that have closed" in the room menu; "Keep the
  shelf" there hands on the file. Open the file in Files / a text editor
  and read it through: books, notes, marks, cards.
- Closing the last room you are in: the menu leaves for the first-run
  door after the share sheet, not before it.
- An invite link to a closed room says it has expired.
- A quiet room: hard to make by hand; the rehearsal covered it on the
  server. If one exists, the question should read "…quiet for a month,
  so it closes now…".

## 11. Cards the room writes — the migration, applied on 18 October

`supabase/migrations/20261019120000_ribbon_cards_the_room_writes.sql`
(docs/deviations.md A75) is on the live project as
`ribbon_cards_the_room_writes`, rehearsed first (A75 lists the thirteen
checks). The last piece — the trigger that opens the cards a person was
holding up when they leave a room — the database tool would not take,
because it names a delete, so the owner ran it in the dashboard's SQL
editor on 18 October; it is confirmed there. It is the one part not
rehearsed: seen on a phone, a room of three where two have answered and
the third leaves should open the card for the two. For the record, what
was run:

```sql
create or replace function public.cards_after_someone_left() returns trigger
language plpgsql security definer
set search_path = public
as $$
declare
  waiting uuid;
begin
  for waiting in
    select c.id from cards c join readings r on r.id = c.reading_id
    where r.room_id = old.room_id and c.state = 'sealed'
  loop
    perform public.open_card_if_answered(waiting);
  end loop;
  return null;
end;
$$;

revoke execute on function public.cards_after_someone_left() from public, anon, authenticated;

create or replace trigger memberships_cards_after_someone_left after delete on public.memberships
  for each row execute function public.cards_after_someone_left();
```

Seen on a phone, both platforms, in a room of two:

- At a chapter's end, Ribbon's card, and under it "Ask the room a
  question" (only once the phone has refreshed against the project). Ask
  one: it appears as a card with "Your question" over it; on the other
  phone, "Ruth's question" in her ink.
- Answer Ribbon's card on one phone: it stays sealed. Answer it on the
  other: it turns over on both (the first on its next refresh), with both
  answers, and "The cards are open" arrives where notifications are on.
- Set the room's question down: it leaves on both, and "Ask the room a
  question" comes back.
- Both ask at the same chapter at the same moment: one gets "Someone in
  the room asked one here first." and sees the other's.
- Android especially: answers and set-down cards now reach the server
  (they never did); look for the answer on the other phone once the card
  opens.

## 12. A mark lands live — the migration, applied on 30 December

`supabase/migrations/20261230070000_ribbon_a_mark_lands_live.sql` puts a
trigger on `highlights` and `notes` that tells the room which row changed
(docs/deviations.md A76). The owner ran its SQL by hand in the dashboard's
editor, so the project's migration history does not list it; the file can be
run again without harm. Checked there afterwards: a mark written in a
transaction that was rolled back sent one `row_changed`, private, to its own
room. Builds already on phones ignore the new message.

Still to see, with two iPhones in one room and the same chapter open on both:

- Mark a verse on one: it fades in on the other within a second or so, with
  nothing touched. Take it back: it lifts off there too.
- Leave, edit and take back a note: the same.
- Put one phone in airplane mode, mark a verse on the other, and come back:
  the mark is there without leaving the book.
- Read for more than an hour with both open, then mark a verse: it still
  arrives.

## 13. The new look, and what passes between people — the database on since 30 December

By hand:

1. *Done 30 December 2026:* the five welcome photographs are in the
   `build-photos` bucket, `BUILD_PHOTOS_KEY` is a secret in Xcode Cloud, and
   the temporary upload policy is dropped. Left, if CI's pictures should show
   the photographs too: the same key in GitHub's Actions secrets.
2. *Done 30 December 2026:* the owner ran
   `20261230210000_ribbon_what_passes_between.sql` and section 14's migration
   together in the dashboard's SQL editor, so neither is in the project's
   migration history.
3. *Done 30 December 2026:* `supabase/functions/push` is deployed (version 2,
   verify_jwt off as before). It has not yet been seen to send one of the new
   notifications.

Seen on a real phone, in a room of two:

- Hold a verse near the foot of the screen: the tools are taller than they
  were. Can the verse still be seen, or be scrolled into view with it held?
- Me too, reply and talk later on one phone appear on the other.
- Catch up after the other has marked and written: each thing once, in
  order, and gone from Home afterwards.
- Ask for an evening; say yes on the other phone; both are reminded at the
  hour. Say not tonight: the asker hears nothing.
- Listen: the page keeps up with the voice; the other phone is offered it,
  and stays in the same verse in another version. A call, headphones pulled
  out, the phone locked.
- Take turns, each on a phone: start on one, join on the other, pass back
  and forth, finish and go on to the next chapter. Both pages move together,
  in two versions too. Leave on one phone: the other can still pass.
- Take turns on one phone. Does a long turn keep the screen awake?
- Hear a word in Hebrew and in Greek.
- Lay the ribbon, close the book, open it again: still there.
- Save a finished book's picture to Photos.
- Update from the App Store build: shown round once, everything still there.

## 14. Who a link lets in — the database on since 30 December

By hand:

1. *Done 30 December 2026:* its migration, with section 13's.
2. *Done 30 December 2026:* the push function, the same deploy as section 13's.
3. Deploy the web page. It works against either database.

`supabase/tests/run.sh` tries every migration and these rules on a throwaway
Postgres.

Seen on two real phones:

- A link for one person: the other joins, the first is told, and the row
  "just joined" is on Together. The same link on a third phone has expired.
- Remove them, both ways: they are out, and the link they used is dead. Their
  phone may go on hearing the group's live line until its sign-in is next
  renewed, within the hour; it can read nothing new from the database.
- A small group: ask by the link, be let in, land in the group.
- A youth group: a member who is not the leader sees no link and no asks.
- Get a new link; the old one has expired.
- The same asks in the browser, on a phone without the app.

## 15. Reading on one page (A81, A82)

Seen on two real phones, both on the build that has it:

- "Read with" on Home opens the other's book at their verse, and both phones
  say "With" the other at the foot of the page. So does a tap on their
  portrait.
- Scroll on one: the other goes along while the finger is still moving, and
  rests on the same verse. Then scroll on the other, without waiting.
- Scroll on both at once: they end in the same place, whichever it is.
- Different text sizes, and different versions: the same verse on both.
- Leave both alone for a minute: neither page moves.
- Into the next chapter, by scrolling, by "Go on" and from the chapter list.
- "Read on my own" on either: the bar goes from both within a couple of
  seconds, and neither page moves the other after that.
- Two books open in the group, one of you in each: Home and the portrait both
  open the other's.
- Lock one phone for a minute: the other says they are away, and picks up
  again when they are back.
- One phone on 0.7.0 and one on this: the old one follows as it did, and the
  new one is not held still by it.

## 16. The polished screens (I49)

Seen on a phone, with a real group:

- Together, then a person: their photograph beside their name, and the clock
  readable over the colour and again over the dark once it is scrolled.
- In a group of three or more, hold "thinking of you" on one person's page:
  only that person is told.
- In the book, tap the ribbon: every row goes to its verse.

## 17. Signing out (A83)

Seen on both phones, with two accounts:

- Sign out: the way in comes up, with no name or group left. Sign in again:
  the group, the notes and the marks are back.
- "Continue in a browser" after signing out asks who you are.
- Sign out, then sign in as somebody else: nothing of the first person's is
  there, and the first person's notes still say they wrote them.
- In airplane mode, mark a verse and sign out: it asks before losing it.
- On Android, open an invite and join as someone else.

## 18. Invites by camera (A84)

Seen on both phones:

- Scan the code with the other phone's camera, with Ribbon on Home, with a
  book open, with the menu open and with a sheet up: the invite asks every
  time. Again with Ribbon closed.
- "Get a new link": the code changes, and the old one says it has ended.
- Sign in from the invite step with an emailed code: the button and the code
  are both there afterwards.
- On Android, the largest text size: the whole sheet can be reached.
