# Project working rules for coding agents: dashtxtastic-plugin

Goal: Keep the Dashtxtastic Claude Code plugin and GitHub Actions reliably publishing, updating and sharing dashboards under the owner's control. Planned date: [OPEN: Jonathas to set]. Hard deadline: [OPEN: none found].

<!-- Draft for review. This repository is public: do not add private details. Do not commit without Jonathas's approval. -->

## How to work
- Work on a branch and open a pull request. One ticket, one branch and one pull request per thread. Never merge or deploy, and never commit or push directly to a default branch.
- Do not deploy, publish, release, tag or edit production data unless Jonathas explicitly says yes to that specific action.
- Use made-up data only. Never use, commit or ask for real client data, credentials or keys.
- One ticket per thread. Put the ticket number in the thread name, the branch and the pull request. Open one pull request per ticket.
- Do not wait your turn for anything urgent, such as a security problem, lost data or a production risk. Tell me right away.
- Ask me before any design decision. Do not guess.
- Stability comes first. If a change could cause a production problem for other clients, say so and propose how to reduce the risk.
- This repository is public. Merging to its default branch, `main`, makes the change available to users. Workflows that reference `@main` get it immediately, and every push, every tag and the nightly schedule run a smoke test that publishes to production. Never push directly to `main`, and create tags or releases only with Jonathas's explicit yes.
- Every push to `master` in `jsucupira/dash-tx-tastic` is a production release. Never merge there either.
- Open pull requests against `main`. If a change also needs the main app, use a separate pull request in that repository after asking Jonathas.
- Two people must review changes to publishing and sharing, API key handling, and workflows or secrets. [OPEN: Jonathas to confirm these areas and who the second reviewer is.]

## Code rules
- Never hard-code or print API keys. Keys come from the environment or repository secrets.
- The plugin's registry, `.dashtxtastic.json`, holds project ids, names and URLs only, never keys.
- Reuse the project for the same source file and keep its share link. Do not extend an existing live link unless the user asks.
- Read layout rules from the live API instead of keeping a second copy.
- The plugin must confirm the render mode before creating a project, invent no facts, metrics or dates, and share Jira roadmaps only with an access code. Do not write private Jira data into markdown, the registry or committed files.
- Bump the version in both `.claude-plugin/plugin.json` and `.claude-plugin/marketplace.json` when the plugin changes. Keep version examples in documentation consistent when a new tag is released.
- When the architecture changes (plugin skill paths, GitHub Actions, auth, API calls, registry, or share-link flow), update the Mermaid diagram in the README `Architecture` section in the same pull request.

## Verification
- Run the verify skill before calling anything done, and show me what it reported, including what it could not check. The verify skill lives in `.agents/skills/verify/` (`SKILL.md` plus its scripts). Keep agent setup tool-agnostic so Claude Code and Cursor can both use it: no `claude` in agent setup paths. If a verify skill ever appears under `.claude/`, move it to `.agents/skills/verify/` in the same PR.
- If no verify skill exists yet, building it is the first task. No verify skill exists in this repository today.
- Until it exists, run `claude plugin validate .`, run `bash -n` on the shell scripts, and check both manifests agree. Report that the verify skill itself could not run.
- Using made-up data only, the verify skill checks:
  1. The plugin and both GitHub Actions publish markdown dashboards and push dataset files to a local or mocked Dashtxtastic API.
  2. A repeated publish reuses the same project and share link, preserves other registry entries and keeps the existing expiry unless the user asks otherwise.
  3. The plugin waits for the user to confirm the render mode before creating a project, and Jira roadmaps are shared only with an access code.
  4. API keys, source credentials and private Jira data never appear in output, the registry, committed files or shared dashboard content.
  5. The plugin and marketplace manifests are valid and carry the same version, and the README and examples match the Actions' inputs.
- Report PASS, FAIL or CANNOT RUN YET for each, with evidence, and name the ticket that unblocks each check that cannot run. Never count CANNOT RUN YET as a pass.
- The verify skill must never publish, deploy or touch production or real accounts. When creating it, show me your plan and wait for my OK before writing any code.

## What needs my yes
- Merging, deploying or publishing anything.
- Changes to the database, secrets, access rights, payments or sign-in.
- Changing a Jira status. Tell me which status it should have, and change it only after I say yes.
- Anything sent or posted outside the team.

## Repositories
- `jsucupira/dashtxtastic-plugin` (public, default branch `main`): the Claude Code plugin and GitHub Actions that publish to Dashtxtastic.
- `jsucupira/dash-tx-tastic` (private, default branch `master`): the main app. Read and test against it if you have access. Ask before changing it.

## Read first
- `README.md`: installation, usage, render modes and development notes.
- `skills/dashtxtastic/SKILL.md`: the plugin's publishing, dataset and roadmap behavior.
- `publish-action/action.yml` and `push-datasets/action.yml`: the GitHub Actions' inputs.
- `.github/workflows/smoke.yml`: the production smoke test.
- `work/NEXT.md` in `jsucupira/dash-tx-tastic`: status and roadmap for the whole product.
- The architecture page in `jsucupira/dash-tx-tastic` at `docs/architecture/architecture.html`, and the work plan in this project's Context.
- The Jira ticket for the thread. [OPEN: which Jira epic holds Dashtxtastic tickets?]

## Decisions already made
- The plugin repository is public under the MIT license; initial release 2026-10-25.
- The Developer API is open to every plan; Free holds up to five dashboards, 2026-10-23.
- The plugin and `push-datasets` Action publish data dashboard datasets, 2026-12-02.
- The plugin supports Jira roadmaps, including phases, 2026-12-28.

## Still open, so ask me
- What are the planned date and deadline, who is the second reviewer, and which Jira project, epic and labels should be used?
- When should a new tag be released? The plugin is at version 0.3.2, and the latest tag is v0.2.0.
- What local substitute should verification use for the production smoke test?

## Order of work
0. Build the verify skill.
1. Resolve the failing smoke test, which reports a missing free-plan badge.
2. Keep the plugin in step with any per-person Jira refresh limit added to the main app.
[OPEN: Jonathas to confirm this order.]

## Jira tickets
- [OPEN: which Jira keys map to the phases above?]
- Give any new ticket the label [OPEN: project label] and its phase label, so it shows on the progress board.

## Known and accepted
- The existing GitHub Actions smoke test runs against production with a dedicated Free-plan test account. That does not allow agents or the verify skill to run it without Jonathas's yes.
- [OPEN: any other issues threads should stop raising.]

## Testing limits
- There is no local test suite for publishing yet. The production smoke test needs repository secrets and Jonathas's yes.
- [OPEN: who can run local integration tests against the main app?]
- Skipped or not run is never the same as passed.

## Suggested additions (not adopted unless Jonathas agrees)
- Fresh-context reviewer: have a new reviewer check each pull request using only the ticket's acceptance criteria, the diff and the test output.
- Budget/stop rule: give every loop a limit and a stop condition, and stop and report when it is reached.
- Repeated failures: turn each repeated failure into a rule, test or hook.
- Read-only research threads: investigation threads can read and report back but cannot change code or other data.
