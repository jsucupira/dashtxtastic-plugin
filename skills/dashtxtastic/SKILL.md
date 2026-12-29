---
name: dashtxtastic
description: "Publish markdown as a branded, shareable one-page dashboard via the Dashtxtastic API (https://dashtxtastic.com). Four paths: (1) pick a render mode (prose, tile or list dashboard, before/after infographic, stages roadmap, project hub, or data dashboard), author markdown to that mode's spec, upload it, and return the share link; (2) host a finished .html page as an html project behind the same kind of share link; (3) build a data dashboard whose numbers come from named JSON datasets you PUT on a schedule; (4) build a roadmap that follows the user's Jira issues. Use when the user asks for a status page, project overview, roadmap, before/after comparison, status hub, live data board, or any shareable page built from markdown, or wants to share an existing HTML page with people who have no account."
---

# Dashtxtastic

Publish a one-page dashboard by driving the Dashtxtastic Developer API. You author markdown that follows the chosen render mode's `authoringPrompt`; the hosted renderer turns it into a self-contained HTML page behind a share link the user controls (access code, expiry, revoke).

## When to activate

- "Make a dashboard / one-pager / status page for X"
- "Publish our roadmap / NEXT.md / status doc so the client can see it"
- "Before and after comparison of X"
- "Project hub / status hub across these tracks"
- "Live data board / CTO board / triage board fed from Jira or Toggl"
- "Share this HTML page with someone outside the team"
- "Build a roadmap from our Jira project, and keep it current"

## When not to activate

For long narrative docs (four or more headings of mostly prose, such as meeting notes or retros), a plain markdown viewer usually fits better; offer the `prose` mode only if the user still wants a share link. The visual modes pay off when the content has four to ten distinct zones: cards, comparison panels, status pills, phase columns.

## Prerequisites

```bash
# Required: bearer token minted at https://dashtxtastic.com/settings/developer
export DTX_API_KEY="dtx_..."
# Optional: defaults to https://dashtxtastic.com
export DTX_BASE_URL="https://dashtxtastic.com"
```

Never hard-code the key in a command, a file, a commit, or a message, and never print it.

### How to call the API

Every command below lets curl (8.3 or later) read `DTX_API_KEY` and `DTX_BASE_URL` from the environment itself, through `--variable` and the `--expand-*` options. Keep it that way: never write `$DTX_API_KEY`, `${DTX_BASE_URL}`, or any other `$` variable into a command. Claude Code cannot check a command that expands a shell variable, so it blocks or re-prompts on every call; without the `$`, the user can approve curl once.

If curl stops with `variable expansion failure` (exit code 2), `DTX_API_KEY` is not set. Stop and ask the user to export it in their shell profile and restart the session. If curl rejects `--variable` as an unknown option, it is older than 8.3; ask the user to upgrade it.

Every plan can use the API. A `402 project_cap_reached` response means a Free account already holds five projects; quote the response `message` to the user.

## Project registry

The registry maps each source file to its Dashtxtastic project, so "update the dashboard" reuses the same project and share link across sessions instead of creating duplicates. It holds ids and names only, never keys.

**Where it lives.** Run `printenv DTX_REGISTRY` first.

- If it prints a path, that file is the registry, and keys are **absolute** source paths. Use this when the user publishes from many repos or does not want a file in the repo. Create the file as `{"projects": {}}` if it does not exist.
- Otherwise the registry is `.dashtxtastic.json` at the repository root, and keys are paths **relative to the repo root**. It is safe to commit.

```json
{
  "projects": {
    "<source path: absolute with DTX_REGISTRY, otherwise relative to repo root>": {
      "id": "<project guid>",
      "name": "<dashboard name>",
      "renderMode": "<mode id, or null for html projects>",
      "projectType": "markdown | html",
      "sourceFile": "<uploaded file name, e.g. main.md>",
      "shareUrl": "<https://dashtxtastic.com/s/...>",
      "lastPublishedUtc": "<ISO 8601 time of the last successful upload>"
    }
  }
}
```

Rules:

1. Before creating a project, look up the source path. If it is there, reuse its `id` and `PUT` the file again.
2. On a registry miss when the user clearly means an existing dashboard, search first with `GET /api/v1/projects?q=<name>` (same curl form as below, URL-encoding the name) and adopt an exact name match. Never silently create a second project for the same source.
3. Set each new project's `description` to `source: <path>`, using the same path form as the registry key, so the registry can be rebuilt from the API if the file is lost.
4. Update the entry after every successful create, upload, or share-link call. Keep any fields you do not recognize (for example `notes`); the user may have added them.

## Workflow

### 1. Read the live render-mode catalog

```bash
curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  --expand-url "{{DTX_BASE_URL}}/api/v1/render-modes"
```

Read `data.modes[].authoringPrompt` for the mode you intend to use, top to bottom, before writing markdown. The live prompt overrides anything in this file.

### 2. Pick a render mode and confirm it

| Content shape | Mode `id` |
|---|---|
| Plain sections of prose, status report | `prose` |
| Card grid, one tile per section | `tile_dashboard` |
| Section-by-section bullet lists | `list_dashboard` |
| Current state vs future state, migration | `infographic_before_after` |
| Multi-phase roadmap with work items and metrics | `infographic_stages` |
| Hub of tracks or workstreams with owners and status | `project_hub` |
| Live board: tabs, count tiles, tables fed by JSON datasets | `data_dashboard` |

There is no process-flow diagram mode. For a flow or parallel-paths request, re-shape the content into `project_hub` tracks and confirm that with the user.

Propose the mode in one line with the reason, and wait for the user to confirm.

### 3. Create the project (only on a registry miss)

```bash
curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  -X POST -H "Content-Type: application/json" \
  -d '{"name":"<short name>","renderMode":"<mode id>","description":"source: <relative path>"}' \
  --expand-url "{{DTX_BASE_URL}}/api/v1/projects"
```

Capture `data.id` from the `201` response and write the registry entry.

### 4. Author the markdown

Write the file to match the chosen mode's `authoringPrompt` exactly. The renderer is strict: a missing section or wrong heading level produces broken output rather than a friendly error.

- Use only facts from the user's sources. Never invent metrics, owners, or dates.
- Convert relative dates ("end of Q3") to absolute dates when the source allows it.
- Link to another file in the same project with a relative path, `[Label](sibling.md)`. Use `/view/<other-project-id>` only for links to a different project.
- Markdown projects accept `.md` files only. Images cannot be uploaded; use absolute `https://` image URLs, which are embedded at render time.

### 5. Upload (renders and publishes in one call)

```bash
curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  -X PUT -H "Content-Type: text/markdown" \
  --data-binary @<file>.md \
  --expand-url "{{DTX_BASE_URL}}/api/v1/projects/<id>/files/main.md"
```

Path rules: lowercase ASCII, ends in `.md`, no `..`, no leading slash, under 1 MiB. Add `?renderMode=<mode>` to give a sibling file a different mode from the project default, for example `prose` pages under a `project_hub` main. `PATCH /api/v1/projects/<id>` with `{"renderMode":"<mode>"}` changes only the default for future files; existing files keep their own mode. Add an `Idempotency-Key: <uuid>` header when retrying after a timeout.

The render is inline: the response already carries the new version, so do not poll afterwards.

### 6. Share

Owner routes (`/view/<id>`) need the user's login. For anyone else, mint or reuse the public link.

When updating a project that already has a `shareUrl` in the registry, the upload is enough: the link serves the new version immediately. Do not extend it unless the user asks or it has expired, and when you do, use the expiry the user asked for, not a default.

```bash
# Keep an existing URL alive (also revives an expired link). 404 means there is no link yet.
curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  -X POST -H "Content-Type: application/json" \
  -d '{"expiresInDays":90}' \
  --expand-url "{{DTX_BASE_URL}}/api/v1/projects/<id>/share-links/extend"

# Create one when extend returned 404.
curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  -X POST -H "Content-Type: application/json" \
  -d '{"slugBase":"q3-roadmap","expiresInDays":90}' \
  --expand-url "{{DTX_BASE_URL}}/api/v1/projects/<id>/share-links"
```

Optional body fields on create: `filePath` scopes the link to one file, `accessCode` gates it behind a passcode (`""` clears it). Share `data.url`. Prefer extend over re-creating: create on a lapsed link mints a new random suffix and breaks the URL people already have.

For anything non-public, set an access code and send the code separately from the link.

### 7. Report back

Tell the user the mode and why, the share URL, and two or three concrete tweaks they could ask for next.

If there is no share link, give the owner URL, which only works while the user is signed in:

- Main file: `https://dashtxtastic.com/view/<id>` (no file name on the end).
- Any other file: `https://dashtxtastic.com/p/<id>/<name>.html` (note `/p/` and `.html`, not the `.md` upload path).

Do not open URLs in a browser unless the user asks.

## Building a data dashboard

Use this when the page is a live board: tabs, count tiles, and tables whose numbers come from named datasets, not from JSON pasted into the markdown.

1. Create or reuse a project and set the main file's render mode to `data_dashboard` (`?renderMode=data_dashboard` on the file PUT, or `set` it after reading the live `authoringPrompt`).
2. Author the layout markdown from `GET /api/v1/render-modes` (`authoringPrompt` for `data_dashboard`). Put it with the existing file PUT. Do not maintain a second copy of that grammar in this skill; the live prompt is the source of truth.
3. Write a producer the user runs in their own CI or shell. The producer gathers source data and `PUT`s each dataset. Credentials for Jira, Slack, Toggl, and the rest stay in that repository's secrets, never in Dashtxtastic.
4. Add a workflow that runs on a schedule and pushes datasets. See [`examples/refresh-datasets.yml`](../../examples/refresh-datasets.yml) and the sibling [`push-datasets`](../../push-datasets) action. This is the Claude Code / CI path. The in-app agent does not dispatch it; MCP connections inside Dashtxtastic keep a board current from the product UI.

```bash
curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  -X PUT -H "Content-Type: application/json" \
  --data-binary @board/data/triage.json \
  --expand-url "{{DTX_BASE_URL}}/api/v1/projects/<id>/datasets/triage"
```

Dataset names match `^[a-z][a-z0-9-]{0,62}$`. A successful PUT re-renders published `data_dashboard` pages and does not spend AI credits. When the response includes `"warnings": ["people_data"]`, tell the user and nudge them to set an access code on the share link.

## Building a roadmap from Jira

Use this when the user wants a roadmap of Jira issues that updates itself every day. For a roadmap written in a markdown file, use `infographic_stages` instead.

Dashtxtastic reads Jira with the sign-in the user connected in the app. Never ask for a Jira token. What these calls return is the user's private Jira data: use it for this task only, and do not write it into the markdown, the registry, or any committed file.

1. List the sites, then the projects or saved filters, and agree with the user on which issues to use.

```bash
curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  --expand-url "{{DTX_BASE_URL}}/api/v1/jira/sites"
```

Then `GET /api/v1/jira/sites/<siteId>/projects`, `/filters`, `/projects/<projectId>/epics`, or `/epics/<KEY-1>` for one epic, in the same form.

2. Create or reuse a markdown project, then `PUT` a page of the roadmap kind. The markdown holds only the user's own text.

```bash
curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  -X PUT -H "Content-Type: text/markdown" --data-binary @roadmap.md \
  --expand-url "{{DTX_BASE_URL}}/api/v1/projects/<id>/files/roadmap.md?renderMode=roadmap"
```

3. Put the issues on it. `kind` is `project` (with `projectId`), `filter` (with `filterId`), or `epics` (with `projectId` and `epicKeys`).

```bash
curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  -X PUT -H "Content-Type: application/json" \
  -d '{"issues":{"siteId":"<siteId>","kind":"project","projectId":"<projectId>"},"show":["status"]}' \
  --expand-url "{{DTX_BASE_URL}}/api/v1/projects/<id>/roadmap?path=roadmap.md"
```

Number, title, epic, and dates always show. `show` adds `status`, `priority`, `progress`, or `tickets`. Everything shown is visible to people who may not have access to it in Jira, so add only what the user asked for, and tell them what others will see.

4. Change it later with these calls, all with `?path=roadmap.md`:

| Call | Body |
|---|---|
| `GET /api/v1/projects/<id>/roadmap` | None. Returns the settings and the issues |
| `PATCH /api/v1/projects/<id>/roadmap` | Any of `show`, `details` (`assignee`, `description`, `comments`), `groupBy` (`epic`, `status`, `priority`, `phase`), `phases` (see below) |
| `PUT /api/v1/projects/<id>/roadmap/dates/<KEY-1>` | `{"start":"2027-03-01","weeks":2}`. `DELETE` goes back to Jira's dates |
| `POST /api/v1/projects/<id>/roadmap/refresh` | None. Only when the user wants it now; it refreshes daily by itself |

An issue is on the chart only when it has dates (`bar` is not null). If many have none, tell the user and offer to set dates with the call above. Never invent dates; ask for them or take them from the user's own plan.

The chart has one row per group, with a bar and a count such as "2 of 3 done" (only the number of issues when `status` is not in `show`). A click opens the group and lists its issues. Groups in progress start open. When every title starts with the same words and a colon, such as `Shop: `, the page leaves them out. The API still returns the whole title, so do not report a difference as an error.

To split the roadmap into phases, use labels the issues already have in Jira. `POST /api/v1/jira/preview` with the same object as `issues` in step 3 returns each issue's `labels`. Agree with the user on which labels are phases and what to call them, then send them in the order they should appear:

```bash
curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  -X PATCH -H "Content-Type: application/json" \
  -d '{"phases":[{"label":"shop-phase-1","name":"Phase 1: Checkout"},{"label":"shop-phase-2","name":"Phase 2: Reports"}]}' \
  --expand-url "{{DTX_BASE_URL}}/api/v1/projects/<id>/roadmap?path=roadmap.md"
```

This also groups the chart by phase. It replaces all earlier phases, so to add or rename one, read them with `GET` and send the whole list. An empty list goes back to epics. An issue with two of the labels is in the first one, and issues with none are under "No phase". Everyone who can open the roadmap sees the names, so keep private names out of them. Labels are set in Jira, not here; if none fit, tell the user.

5. Share as in step 6, always with an `accessCode`. Without one, people do not see the Jira part.

Nothing here changes anything in Jira. Issue details (assignee, description, comments) open only on the page, not through the API.

## Hosting a finished HTML page

Use this when the deliverable already exists as an `.html` file. Nothing is rendered; the file is served as uploaded, plus a `<base>` tag so sibling links resolve.

```bash
curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  -X POST -H "Content-Type: application/json" \
  -d '{"name":"<short name>","projectType":"html","description":"source: <relative path>"}' \
  --expand-url "{{DTX_BASE_URL}}/api/v1/projects"

curl -sS --variable %DTX_API_KEY --variable %DTX_BASE_URL=https://dashtxtastic.com \
  --expand-header "Authorization: Bearer {{DTX_API_KEY}}" \
  -X PUT -H "Content-Type: text/html" \
  --data-binary @page.html \
  --expand-url "{{DTX_BASE_URL}}/api/v1/projects/<id>/files/page.html"
```

For a multi-page site, `PUT` each `.html` file, then `POST /api/v1/projects/<id>/files/set-main` with `{"path":"<landing page>.html"}`. Relative links between the pages resolve under the share link. Record the registry entry with `"projectType": "html"` and `"renderMode": null`.

Then share exactly as in step 6. Do not edit someone else's HTML before uploading. Html projects take `.html` files only and reject `?renderMode=` with `409`.

## Errors

| HTTP | Meaning | What to do |
|---|---|---|
| 401 | Key missing, malformed, or revoked | Ask the user to mint a new key at `/settings/developer` |
| 402 `project_cap_reached` | Free plan already holds five projects | Quote the message; archive or delete a project, or upgrade at `/pricing` |
| 409 `project_type_unsupported` | Render-mode or editor operation on an html project | Drop `?renderMode=`; upload `.html` only |
| 409 `jira_not_connected` or `jira_needs_reconnect` | Jira is not connected, or its sign-in expired | Ask the user to connect it in the app under Settings, Connections |
| 412 | Tried to delete the main or last file, used a roadmap call on another kind of page, or sent another `?renderMode=` for a page that shows a Jira roadmap | Promote another file with `POST /files/set-main`, upload the page with `?renderMode=roadmap`, or keep the roadmap's mode and use a new page |
| 502 | Jira or storage could not be read | Try again later; nothing was changed |
| 413 | File over 1 MiB | Split the content across files |
| 422 | Markdown does not match the mode's structure | Re-read the `authoringPrompt` and fix the structure |
| 429 | Rate limit (60 reads and 30 writes per minute per key) | Wait a minute; do not retry in a tight loop |

Errors use `{ "status": "error", "error": "<code>", "message": "..." }`. Quote `message` when reporting a failure.

## Anti-patterns

- Writing HTML, inline CSS, or SVG for a markdown project. The renderer owns the layout; markdown is the only input. A page that already exists as HTML goes in an html project instead.
- Creating a project before the user has confirmed the render mode.
- Uploading images or other non-page files. Markdown projects take `.md`, html projects take `.html`.
- Inventing metrics, owners, or dates that are not in the user's sources.
- Reading Dashtxtastic's source code or templates to decide markdown structure. `GET /api/v1/render-modes` is the only source of truth.
- Sending an access code in the same message as its share link when the content is sensitive.

## Reference

- API base: `https://dashtxtastic.com/api/v1`
- OpenAPI: `https://dashtxtastic.com/api/openapi/v1.json`
- API docs: `https://dashtxtastic.com/api/docs/index.html`
- Mint keys: `https://dashtxtastic.com/settings/developer`
