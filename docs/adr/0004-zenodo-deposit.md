# ADR 0004 — Zenodo deposit from CI

- **Status:** Approved
- **Date:** 2026-12-09
- **Task:** T10
- **Owner:** Steven Aston

## Context

SPEC §10.1: a `paper-v*` tag renders the paper and creates a **draft** on Zenodo with the PDF as the first file, the HTML page and a source archive attached, and metadata from a `zenodo.yml`. It must never publish (AGENTS.md rule 3) and must never expose the token (rule 4). The first runs go to the Sandbox. The upload uses an existing maintained action or a short `curl` script.

Research on 2026-12-09 (sources checked twice, unauthenticated read-only requests only):

- **Zenodo runs InvenioRDM.** It has two write APIs: the documented legacy deposit API (`/api/deposit/depositions`), now a compatibility layer, and the native InvenioRDM API (`/api/records`). The legacy layer has lost features its documentation still describes. In particular, the **file sort** call is gone: `OPTIONS …/depositions/1/files` on the Sandbox allows only GET, POST, HEAD and OPTIONS. Without it the legacy API cannot make the PDF the first file.
- **The InvenioRDM API can do it:** `files.default_preview` names the file shown first, and `files.order` sets the listed order. With no `order`, files sort alphabetically, so `paper.html` would come before `paper.pdf`.
- **A token scope cannot rule out publishing.** Zenodo still advertises `deposit:write` ("upload but not publish") and `deposit:actions`. However, its code and the InvenioRDM libraries never check scopes on REST calls, so a `deposit:write` token can probably publish. The guarantee has to come from the workflow.
- **A new version needs a published record.** `POST /api/records/{id}/versions` works only from a published version. If an unpublished next-version draft already exists, it returns that draft instead of creating another. Because the workflow never publishes, the first deposit always creates a fresh draft.
- **Bad metadata does not fail.** Creating or updating a draft with invalid fields returns 2xx with an `errors` array and saves only the valid fields.
- **Zenodo serves its own legacy-shaped JSON by default.** `Accept: application/vnd.inveniordm.v1+json` gives the InvenioRDM shape.
- `jq` 1.8, `yq` 4.54, `curl` 8.18 and `zip` are preinstalled on `ubuntu-latest` (Ubuntu 26.04).

## Candidates evaluated

|                               | A. `curl` + `jq` script in a reusable workflow     | B. zenodraft (CLI or action)           | C. megasanjay/upload-to-zenodo                                                                                    | D. rseng/zenodo-release            |
| ----------------------------- | -------------------------------------------------- | -------------------------------------- | ----------------------------------------------------------------------------------------------------------------- | ---------------------------------- |
| Draft only, never publish     | Yes, by construction                               | Yes (`publish: false`)                 | Yes (`zenodo_publish: false`)                                                                                     | **No**: always publishes           |
| Sandbox                       | Pinned                                             | Yes                                    | Yes                                                                                                               | Hard-codes zenodo.org for new DOIs |
| First deposit and new version | Both                                               | Both                                   | **No first deposit** (needs an existing id)                                                                       | Both                               |
| PDF first / default preview   | Yes (InvenioRDM `files`)                           | **No**                                 | **No** (directory order)                                                                                          | **No**                             |
| Token handling                | Header from a mode-600 file, never in argv or URLs | Bearer header                          | Bearer header                                                                                                     | `access_token` in the URL          |
| Maintenance                   | Ours (about 150 lines)                             | Last release 2024-04; action on node20 | v3.0.0 on 2026-12-05 after 14 quiet months; runs only on `release` events and commits files to the default branch | Last release 2025-05               |
| New dependency                | None                                               | Node CLI, 5 packages                   | JS action, 4 packages                                                                                             | Python, requests                   |

## Decision

**A**, using the InvenioRDM records API throughout.

1. **Reusable workflow** `.github/workflows/zenodo-deposit.yml` (`on: workflow_call`). The project calls it from its own workflow on `push: tags: ['paper-v*']` and passes a token secret for the chosen host. This repository calls it for the example (`.github/workflows/paper-release.yml`).
2. **Render** on `ubuntu-latest` with the project's pixi environment (Quarto, Node.js), TinyTeX pinned by the `tinytex-version` input (ADR 0001), the project's `tex-packages.txt` preinstalled and `latex-auto-install: false`. HTML is rendered with `embed-resources: true`, so the deposited page is one file.
3. **Files:** `<stem>.pdf`, `<stem>.html` and `<stem>-source.zip`, holding the document, `_values.yml`, `figures/`, the bibliography files that `quarto inspect` reports, the figure manifest, and any extra paths in the `source-files` input.
4. **Metadata** comes from `zenodo.yml` beside the paper: title, description, creators (given and family name, ORCID, affiliation), licence, keywords, related identifiers, and optionally `record:`, the id of the published paper record. The version comes from the tag (`paper-v1.2.0` → `1.2.0`) and the publication date from the run date. The resource type is fixed to `publication-preprint`.
5. **Draft flow:**
    - **Without `record`:** create a new draft (`POST /api/records`).
    - **With `record`:** resolve `/api/records/{record}/versions/latest` and `POST …/versions`. Reuse the returned draft, deleting any files left in it.
    - **Then, in both cases:** upload the three files (init, content, commit). Finally `PUT` the whole draft with `files.default_preview` set to the PDF and `files.order` = PDF, HTML, archive. Every create or update fails the job if the response has `errors`. The job summary prints the draft's link.
6. **Never publish, enforced in code:** every request goes through one function that refuses any path containing `publish`. The `zenodo` input picks the host, `sandbox` (default) or `production`, and the script refuses any API address other than that host's exact `/api` URL, or a loopback address used by the offline test (an anchored match, so `127.0.0.1:1@other.host` is refused).
    - **Production from the start (Steve, 2026-12-09):** the Sandbox cannot be signed into, because sign-up fails on a broken captcha and sign-in fails with [zenodo-rdm#1250](https://github.com/zenodo/zenodo-rdm/issues/1250). The example therefore deposits on zenodo.org. Drafts there are private until published and can be deleted, and the publish guard is unchanged, so the only lasting step is still Steve pressing Publish.
    - **Dry run:** with `dry-run: true` the workflow renders, builds the source archive and the exact create and final draft request bodies, uploads them as the `zenodo-dry-run` artifact, and makes no Zenodo call; it needs no token. The example's workflow can be run by hand for this. It exercises the render on a real runner, which the offline test cannot.
7. **Token:**
    - **Where it is stored:** it is read from the environment once and written as an `Authorization: Bearer` header into a mode-600 temporary file that curl reads with `-H @file`. The file is deleted on exit.
    - **What the job never does:** it never runs `set -x` or `curl -v`, and never puts the token in a URL or on a command line.
    - **What error messages show:** only Zenodo's `message`, `errors` fields and the HTTP status.
    - **Job settings:** the job runs with `permissions: contents: read` and a concurrency group per repository, and never creates a GitHub Release. GitHub keeps at most one pending run per group, so pushing a third tag while one deposit runs and another waits cancels the waiting one; push tags one at a time and re-run any cancelled deposit.
8. **Offline test:** `tests/zenodo_mock.mjs` is a small loopback imitation of the endpoints above. `pixi run test-zenodo` runs the workflow's deposit step against it for a first deposit and for a new version. It checks:
    - the files and their order;
    - the default preview;
    - the metadata;
    - that no publish request is ever sent;
    - that the token never appears in the output.

    CI runs it on Linux.

## Consequences

- No new dependency. The script is ours to maintain, and so is keeping up with Zenodo API changes. The offline test pins our reading of the API, not Zenodo's behaviour; the dry run checks the render and request bodies on a real runner, and the first real draft is the check that matters.
- **Until a version is published, every tag makes a separate draft,** because a draft cannot be versioned. After publishing the first version by hand, Steve adds its id to `zenodo.yml` as `record:`. From then on, tags make new-version drafts of that record.
- **Test drafts on production** stay in Steve's zenodo.org uploads until deleted there by hand; nothing is public until published.
- **The Sandbox may be wiped at any time.** A `record:` that no longer exists makes the job fail with Zenodo's 404 message, not silently start a new record.
- **Using the workflow from another repository:** if this repository stays private, its Actions settings must allow access from Steve's other repositories.
- **Zenodo's GitHub integration:** if production Zenodo's GitHub integration is enabled for a repository, publishing a GitHub Release there creates and publishes a software record automatically. This workflow never creates releases. Do not turn `paper-v*` tags into GitHub Releases in a repository with the integration on.
- **Revisit** if Zenodo removes or changes the InvenioRDM files options, or if a maintained action gains default-preview support.
