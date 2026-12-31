// The Ribbon web build (§12.3) — a static generator, no framework.
//
// The web is the one platform with no native language to honour, so it
// goes furthest toward the printed book: every chapter of both bundled
// translations is pre-rendered to plain HTML at build time — text-first,
// readable before any script runs. Presence and accounts arrive later
// over the same pages; nothing here waits for them.
//
//   node build.mjs        → dist/
//
// Vercel runs this via vercel.json (buildCommand + outputDirectory).

import { cpSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const repo = join(here, "..");
const scripture = join(repo, "ios", "Ribbon", "Resources", "Scripture");
const dist = join(here, "dist");

const TRANSLATIONS = [
  { id: "bsb", name: "Berean Standard" },
  { id: "web", name: "World English" },
];

// Canonical order and sections, mirrored from RibbonCore's Bible table.
const SECTIONS = [
  ["The Law", ["GEN", "EXO", "LEV", "NUM", "DEU"]],
  ["History", ["JOS", "JDG", "RUT", "1SA", "2SA", "1KI", "2KI", "1CH", "2CH", "EZR", "NEH", "EST"]],
  ["Poetry & Wisdom", ["JOB", "PSA", "PRO", "ECC", "SNG"]],
  ["The Prophets", ["ISA", "JER", "LAM", "EZK", "DAN", "HOS", "JOL", "AMO", "OBA", "JON", "MIC", "NAM", "HAB", "ZEP", "HAG", "ZEC", "MAL"]],
  ["Gospels & Acts", ["MAT", "MRK", "LUK", "JHN", "ACT"]],
  ["Letters & Revelation", ["ROM", "1CO", "2CO", "GAL", "EPH", "PHP", "COL", "1TH", "2TH", "1TI", "2TI", "TIT", "PHM", "HEB", "JAS", "1PE", "2PE", "1JN", "2JN", "3JN", "JUD", "REV"]],
];

const GOOD_PLACES = ["MRK", "RUT", "PHP", "JHN", "PSA"];

const esc = (s) =>
  s.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;");

const page = ({ title, body, head = "", bodyClass = "" }) => `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#0B0B0A">
<title>${esc(title)}</title>
<link rel="icon" href="/icon.png">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Literata:ital,opsz,wght@0,7..72,400;0,7..72,500;1,7..72,400&family=Alegreya+Sans:wght@400;500&family=Alegreya+Sans+SC:wght@400;500&display=swap">
<link rel="stylesheet" href="/ribbon.css">
${head}
</head>
<body class="${bodyClass}">
${body}
</body>
</html>
`;

// ---------------------------------------------------------------- load text

const books = new Map(); // id -> {id, name, chapters: {bsb: [...], web: [...]}}
for (const t of TRANSLATIONS) {
  for (const file of readdirSync(join(scripture, t.id))) {
    const doc = JSON.parse(readFileSync(join(scripture, t.id, file), "utf8"));
    if (!books.has(doc.id)) {
      books.set(doc.id, { id: doc.id, name: doc.name, chapters: {} });
    }
    books.get(doc.id).chapters[t.id] = doc.chapters;
  }
}

// ------------------------------------------------------------------ output

mkdirSync(dist, { recursive: true });
cpSync(join(repo, "mark", "ribbon-wordmark-cesso.png"), join(dist, "wordmark.png"));
cpSync(join(repo, "mark", "ribbon-icon-cesso-2048.png"), join(dist, "icon.png"));
cpSync(join(repo, "ios", "Ribbon", "Resources", "PaperGrain.png"), join(dist, "grain.png"));
cpSync(join(here, "ribbon.css"), join(dist, "ribbon.css"));
cpSync(join(here, "reading.js"), join(dist, "reading.js"));

// Home (S26 / §12.3): one page, the three mechanics three sections deep,
// each demonstrated rather than described. It carries its own stylesheet and
// script — ribbon.css dresses the reading pages, and the two would fight —
// so it gets a head of its own rather than the shared page() wrapper.
const landing = readFileSync(join(here, "landing.html"), "utf8");
writeFileSync(
  join(dist, "index.html"),
  `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#0B0B0A">
<title>Ribbon — read it together</title>
<meta name="description" content="A quiet, shared place to read the Bible with one person, or a few. See who else is reading, leave a note at a verse, and keep one fire between you.">
<link rel="icon" href="/icon.png">
</head>
<body class="landing">
${landing}
</body>
</html>
`,
);

// The chooser.
const chooserSections = SECTIONS.map(
  ([label, ids]) => `
<section>
  <h2 class="sc">${esc(label)}</h2>
  <ul class="books">
    ${ids
      .map((id) => {
        const book = books.get(id);
        return `<li><a href="/read/bsb/${id}/1.html">${esc(book.name)}</a></li>`;
      })
      .join("\n    ")}
  </ul>
</section>`,
).join("\n");

writeFileSync(
  join(dist, "read.html"),
  page({
    title: "Read · Ribbon",
    bodyClass: "chooser",
    body: `
<main class="chooser-main">
  <p class="sc crumb"><a href="/">Ribbon</a> · <span style="color: var(--muted);">Web app coming soon</span></p>
  <section>
    <h2 class="sc">Good places to start together</h2>
    <ul class="books starters">
      ${GOOD_PLACES.map((id) => `<li><a href="/read/bsb/${id}/1.html">${esc(books.get(id).name)}</a></li>`).join("\n      ")}
    </ul>
  </section>
  ${chooserSections}
</main>
`,
  }),
);
mkdirSync(join(dist, "read"), { recursive: true });
writeFileSync(join(dist, "read", "index.html"), readFileSync(join(dist, "read.html")));

// Chapter pages.
const renderBlock = (block) => {
  if (block.s === "b") return `<div class="stanza"></div>`;
  const spans = block.x
    .map((span) => {
      const verse = span.v ? `<sup class="v" id="v${span.v}">${span.v}</sup>` : "";
      const cls = span.w ? ` class="wj"` : "";
      return `${verse}<span${cls} data-v="${span.v ?? ""}">${esc(span.t)}</span>`;
    })
    .join("");
  return `<p class="${block.s}">${spans}</p>`;
};

let pageCount = 0;
for (const t of TRANSLATIONS) {
  const other = TRANSLATIONS.find((o) => o.id !== t.id);
  for (const book of books.values()) {
    const chapters = book.chapters[t.id] ?? [];
    // The book is "Psalms"; a single psalm is headed "Psalm 23".
    const headName = book.id === "PSA" ? "Psalm" : book.name;
    const dir = join(dist, "read", t.id, book.id);
    mkdirSync(dir, { recursive: true });

    // A book's chapter index — addresses, not progress.
    writeFileSync(
      join(dir, "index.html"),
      page({
        title: `${book.name} · Ribbon`,
        bodyClass: "chooser",
        body: `
<main class="chooser-main">
  <p class="sc crumb"><a href="/read/">All books</a></p>
  <h1 class="display">${esc(book.name)}</h1>
  <ul class="chapters">
    ${chapters.map((c) => `<li><a href="/read/${t.id}/${book.id}/${c.n}.html">${c.n}</a></li>`).join("\n    ")}
  </ul>
</main>
`,
      }),
    );

    for (const chapter of chapters) {
      const prev = chapter.n > 1 ? `${chapter.n - 1}.html` : null;
      const next = chapter.n < chapters.length ? `${chapter.n + 1}.html` : null;
      const body = `
<header class="running-head sc">${esc(headName)} ${chapter.n}</header>
<main class="measure" data-book="${book.id}" data-chapter="${chapter.n}">
${chapter.blocks.map(renderBlock).join("\n")}
<nav class="passage-end">
  ${next ? `<a class="continue" href="${next}">${esc(headName)} ${chapter.n + 1}</a>` : `<a class="continue" href="/read/">The shelf of books</a>`}
  <a class="sc quiet" href="/read/">Close the book</a>
</nav>
</main>
<footer class="page-foot sc">
  ${prev ? `<a href="${prev}">← ${chapter.n - 1}</a>` : `<span></span>`}
  <a href="/read/${t.id}/${book.id}/">${esc(book.name)}</a>
  <a href="/read/${other.id}/${book.id}/${chapter.n}.html" title="${esc(other.name)}">${other.id === "bsb" ? "Berean" : "World English"}</a>
  ${next ? `<a href="${next}">${chapter.n + 1} →</a>` : `<span></span>`}
</footer>
<script src="/reading.js" defer></script>
`;
      writeFileSync(
        join(dir, `${chapter.n}.html`),
        page({ title: `${headName} ${chapter.n} · Ribbon`, body, bodyClass: "reading" }),
      );
      pageCount += 1;
    }
  }
}

// The invite page (S16) — one static shell; the token rides the URL and
// the page asks the backend who is inviting. This is the surface Law 3
// governs hardest: a person, not a product. And it is the whole of the
// join for somebody without the app — "you can join and read immediately,
// in the browser, without installing anything" — so every step the app's
// join has, this has: Join, an emailed code, a name and a face, the room.
// One step shows at a time; invite.js decides which.
const bookNames = Object.fromEntries([...books.values()].map((b) => [b.id, b.name]));
writeFileSync(
  join(dist, "invite.html"),
  page({
    title: "Ribbon · read it together",
    bodyClass: "invite",
    head: `<script>window.RIBBON_BOOKS = ${JSON.stringify(bookNames)};</script>
<script defer src="/invite.js"></script>`,
    body: `
<main class="invite-main">
  <p class="step held sc" data-step="loading">ribbon</p>

  <section class="step" data-step="invite" hidden>
    <div class="monogram" id="inviter-initial" aria-hidden="true"></div>
    <h1 class="invite-line" id="invite-line">Someone wants to read with you.</h1>
    <p class="sc invite-sub" id="room-name" hidden></p>
    <p class="sc invite-sub">Ribbon · read it together</p>
    <p class="invite-body" id="asks-line" hidden></p>
    <div class="invite-action-group">
      <button type="button" class="btn-primary" id="join-btn">Join</button>
    </div>
    <a id="open-app-link" class="quiet-link sc" href="#" hidden>Open in Ribbon</a>
  </section>

  <section class="step" data-step="as" hidden>
    <h1 class="invite-line" id="as-line"></h1>
    <div class="invite-action-group">
      <button type="button" class="btn-primary" id="join-as-btn">Join</button>
    </div>
    <button type="button" class="quiet-btn sc" id="someone-else-btn">Join as someone else</button>
  </section>

  <form class="step field-step" data-step="email" hidden novalidate>
    <label class="sc" for="email">Your email</label>
    <input id="email" name="email" type="email" autocomplete="email" inputmode="email" required>
    <button type="submit" class="btn-primary">Send the code</button>
    <button type="button" class="quiet-btn sc" data-back>Never mind</button>
  </form>

  <form class="step field-step" data-step="code" hidden novalidate>
    <p class="invite-body">A code is on its way to your email.</p>
    <label class="sc" for="code">The code</label>
    <input id="code" name="code" type="text" autocomplete="one-time-code" inputmode="numeric" required>
    <button type="submit" class="btn-primary">Sign in</button>
    <button type="button" class="quiet-btn sc" id="resend-btn">Send a new code</button>
  </form>

  <form class="step field-step" data-step="name" hidden novalidate>
    <label class="sc" for="name">Your name</label>
    <input id="name" name="name" type="text" autocomplete="given-name" required>
    <div class="portrait-row">
      <div class="monogram small" id="portrait-preview" aria-hidden="true"></div>
      <label class="quiet-btn sc" for="portrait" id="portrait-label">Add a portrait</label>
      <input id="portrait" type="file" accept="image/*" class="visually-hidden">
    </div>
    <p class="invite-body">They'll see your face when you're reading.</p>
    <button type="submit" class="btn-primary">That's me</button>
  </form>

  <p class="step held sc" data-step="joining" hidden>joining</p>

  <section class="step" data-step="asked" hidden>
    <h1 class="invite-line">You've asked to join</h1>
    <p class="invite-body" id="asked-line"></p>
  </section>

  <section class="step" data-step="room" hidden>
    <h1 class="invite-line display-room" id="room-line"></h1>
    <p class="sc invite-sub" id="room-book" hidden></p>
    <div class="invite-action-group">
      <a class="btn-primary" id="read-link" href="/read/">Read in the browser</a>
    </div>
    <p class="invite-body app-offer" id="app-offer" hidden>
      Ribbon is an app too, for whenever you want it.
      <a class="quiet-link" href="/download">Get Ribbon</a>
    </p>
  </section>

  <section class="step" data-step="ended" hidden>
    <h1 class="invite-line" id="ended-line"></h1>
  </section>

  <p class="error-line" id="error-line" role="status" aria-live="polite"></p>
</main>
`,
  }),
);
cpSync(join(here, "invite.js"), join(dist, "invite.js"));
cpSync(join(here, "download.html"), join(dist, "download.html"));

// Universal links: an invite link opens the app when it's installed
// (S16). Apple fetches this file from the domain; the app declares the
// domain in its associated-domains entitlement. The team ID rides an env
// var so the repo never hard-codes it — set RIBBON_APPLE_TEAM_ID in the
// Vercel project.
const teamID = process.env.RIBBON_APPLE_TEAM_ID ?? "TEAMID";
if (teamID === "TEAMID") {
  console.warn(
    "RIBBON_APPLE_TEAM_ID is not set — apple-app-site-association is built with a placeholder and universal links will not work.",
  );
}
mkdirSync(join(dist, ".well-known"), { recursive: true });
writeFileSync(
  join(dist, ".well-known", "apple-app-site-association"),
  JSON.stringify(
    {
      applinks: {
        apps: [],
        details: [
          {
            appIDs: [`${teamID}.bible.ribbon.app`],
            components: [{ "/": "/i/*", comment: "Invites open in the app." }],
            paths: ["/i/*"],
          },
        ],
      },
      // Passkeys (§6.10). A passkey is bound to the domain it was made
      // against, so the domain has to name the app that may use one — the
      // other half of `webcredentials:readribbon.app` in the app's
      // entitlement.
      webcredentials: {
        apps: [`${teamID}.bible.ribbon.app`],
      },
    },
    null,
    2,
  ),
);

// Android App Links & Passkeys handshake (§12.2).
//
// Debug builds install as `app.readribbon.debug` and are signed with
// android/app/debug.keystore, which is committed in this repository — so its
// private half is public, and so is its fingerprint:
const DEBUG_KEYSTORE_SHA256 =
  "E0:04:0C:C5:A4:80:D8:B3:09:6A:9E:46:5B:C8:80:F5:52:C1:66:DE:40:B6:01:95:6E:27:C7:CD:E1:55:FE:CD";

// **The release entry is the release key's alone, and that is a fix.** This
// read `const releaseCerts = [DEBUG_KEYSTORE_SHA256]`, with the real
// fingerprint merely pushed on after it — so `app.readribbon`, the package a
// release installs as, named the committed debug key among the certificates
// it trusts. Both relations are delegated, and one of them is
// `common.get_login_creds`: the site was telling Android that an app calling
// itself `app.readribbon` and signed with a key anyone can download from this
// repository may be handed this domain's saved credentials and passkeys. That
// package has never shipped, so an impostor claiming it collided with nothing
// on anybody's phone. It is gone.
//
// **The debug entry is the harder half, and it is still open.** The first
// draft of this comment said "a debug build is a thing a developer sideloads
// onto their own phone; a release build is what other people install", and
// that is false in this repository: `vercel.json` redirects `/apk` to a
// GitHub release of `app-debug.apk`, and the in-app updater points at the
// same file. **The debug build is the distribution channel.** So the app
// everybody actually runs is signed with `android/app/debug.keystore`, whose
// private half is committed here — and `get_login_creds` on that entry means
// this domain's passkeys are delegated to a key anybody can download.
//
// Removing the delegation would close that and take passkeys away from every
// real user at the same time, which is not a call this file gets to make on
// its own. So it is a switch with the current behaviour as its default, and
// a warning that says what the actual remedy is: sign the distributed APK
// with a key that is not in the repository. See deviation A49.
const releaseCert = process.env.RIBBON_ANDROID_CERT_SHA256;
if (!releaseCert) {
  console.warn(
    "RIBBON_ANDROID_CERT_SHA256 is not set — assetlinks.json names no release certificate, so App Links and passkeys will not verify for release builds. Set it to the SHA-256 of the certificate Play App Signing actually signs with (Play Console → Setup → App integrity), not the upload key.",
  );
} else if (!/^[0-9A-Fa-f]{2}(:[0-9A-Fa-f]{2}){31}$/.test(releaseCert)) {
  // A malformed value fails the deploy rather than shipping a file that looks
  // right and verifies nothing: a fingerprint that is one character wrong is
  // indistinguishable, from the outside, from one that is missing.
  throw new Error(
    `RIBBON_ANDROID_CERT_SHA256 is not a SHA-256 fingerprint: ${releaseCert}`,
  );
}

const CREDENTIALS = "delegate_permission/common.get_login_creds";
const LINKS = "delegate_permission/common.handle_all_urls";

// Default on, because off would silently break passkeys for everybody using
// the download. Set RIBBON_DEBUG_LOGIN_CREDS=0 the day the distributed build
// stops being debug-signed.
const debugMayHoldCredentials = process.env.RIBBON_DEBUG_LOGIN_CREDS !== "0";
if (debugMayHoldCredentials) {
  console.warn(
    "assetlinks.json delegates get_login_creds to app.readribbon.debug, which is signed with the committed debug keystore — this domain's saved passkeys are trusted to a key anyone can download from the repository. It is on because the /apk download is that build. Sign the distributed APK with a real key, then set RIBBON_DEBUG_LOGIN_CREDS=0.",
  );
}

writeFileSync(
  join(dist, ".well-known", "assetlinks.json"),
  JSON.stringify(
    [
      {
        relation: debugMayHoldCredentials ? [LINKS, CREDENTIALS] : [LINKS],
        target: {
          namespace: "android_app",
          package_name: "app.readribbon.debug",
          sha256_cert_fingerprints: [DEBUG_KEYSTORE_SHA256],
        },
      },
      // Omitted entirely rather than written with an empty fingerprint list
      // when there is no release key to name. An entry that matches no
      // certificate is not a safer entry, it is a malformed one, and a
      // verifier that chokes on it would take the debug entry down with it.
      ...(releaseCert
        ? [
            {
              relation: [LINKS, CREDENTIALS],
              target: {
                namespace: "android_app",
                package_name: "app.readribbon",
                sha256_cert_fingerprints: [releaseCert.toUpperCase()],
              },
            },
          ]
        : []),
    ],
    null,
    2,
  ),
);

console.log(`built ${pageCount} chapter pages into dist/`);
