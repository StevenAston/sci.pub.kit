// Offline test of the Zenodo deposit script (ADR 0004). Run with
// `pixi run test-zenodo` (Linux, or Windows with Git Bash in SCIPUB_BASH).
//
// Extracts the script between the "scipub deposit script" markers in
// .github/workflows/zenodo-deposit.yml, runs it with bash against a loopback
// imitation of the InvenioRDM endpoints it uses, and checks the calls it made.
// This pins our reading of the API; the first real Sandbox run checks Zenodo.

import { createServer } from "node:http";
import { spawn } from "node:child_process";
import { mkdtempSync, readFileSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import assert from "node:assert/strict";

const WORKFLOW = ".github/workflows/zenodo-deposit.yml";
const TOKEN = "scipub-test-token-7c1e9d";
const BASH = process.env.SCIPUB_BASH || "bash";

function extractScript() {
  const text = readFileSync(WORKFLOW, "utf8").replace(/\r\n/g, "\n");
  const m = text.match(/\n( *)# --- scipub deposit script: begin ---\n([\s\S]*?)\n *# --- scipub deposit script: end ---/);
  assert.ok(m, "deposit script markers not found in " + WORKFLOW);
  const indent = m[1].length;
  return m[2].split("\n").map((l) => l.slice(indent)).join("\n") + "\n";
}

// A minimal in-memory Zenodo. `records` holds published records, `drafts`
// holds drafts by id; every request is logged.
function makeZenodo({ rejectDraftUpdate = false } = {}) {
  const state = {
    log: [], nextId: 1001, published: {}, latest: {}, drafts: {}, nextDraftOf: {},
  };
  const json = (res, code, body, headers = {}) => {
    res.writeHead(code, { "Content-Type": "application/json", ...headers });
    res.end(JSON.stringify(body));
  };
  const draftView = (id) => {
    const d = state.drafts[id];
    return { id, files: d.files, metadata: d.metadata, links: {} };
  };
  const server = createServer((req, res) => {
    const chunks = [];
    req.on("data", (c) => chunks.push(c));
    req.on("end", () => {
      const body = Buffer.concat(chunks);
      const url = req.url;
      state.log.push({ method: req.method, url, auth: req.headers.authorization, accept: req.headers.accept });
      if (req.headers.authorization !== "Bearer " + TOKEN) return json(res, 401, { message: "bad token" });
      if (url.includes("publish")) { state.published_called = true; return json(res, 500, { message: "publish!" }); }
      let m;
      if (req.method === "POST" && url === "/api/records") {
        const id = String(state.nextId++);
        const b = JSON.parse(body);
        state.drafts[id] = { metadata: b.metadata, files: { enabled: true }, entries: {} };
        return json(res, 201, draftView(id));
      }
      if (req.method === "GET" && (m = url.match(/^\/api\/records\/(\w+)\/versions\/latest$/))) {
        const latest = state.latest[m[1]];
        if (!latest) return json(res, 404, { message: "not found" });
        return json(res, 301, {}, { Location: "/api/records/" + latest });
      }
      if (req.method === "GET" && (m = url.match(/^\/api\/records\/(\w+)$/))) {
        if (!state.published[m[1]]) return json(res, 404, { message: "not found" });
        return json(res, 200, { id: m[1] });
      }
      if (req.method === "POST" && (m = url.match(/^\/api\/records\/(\w+)\/versions$/))) {
        if (!state.published[m[1]]) return json(res, 404, { message: "not published" });
        let id = state.nextDraftOf[m[1]];
        if (!id) {
          id = String(state.nextId++);
          state.drafts[id] = { metadata: {}, files: { enabled: true }, entries: {} };
          state.nextDraftOf[m[1]] = id;
        }
        return json(res, 201, draftView(id));
      }
      if ((m = url.match(/^\/api\/records\/(\w+)\/draft\/files(?:\/([^/]+))?(?:\/(content|commit))?$/))) {
        const d = state.drafts[m[1]];
        if (!d) return json(res, 404, { message: "no draft" });
        const key = m[2] && decodeURIComponent(m[2]);
        if (req.method === "GET" && !key) return json(res, 200, { entries: Object.keys(d.entries).map((k) => ({ key: k })) });
        if (req.method === "POST" && !key) {
          for (const { key: k } of JSON.parse(body)) d.entries[k] = { status: "pending", size: 0 };
          return json(res, 201, { entries: [] });
        }
        if (req.method === "DELETE" && key && !m[3]) { if (!d.entries[key]) return json(res, 404, { message: "no file" }); delete d.entries[key]; res.writeHead(204); return res.end(); }
        if (req.method === "PUT" && m[3] === "content") {
          assert.equal(req.headers["content-type"], "application/octet-stream");
          d.entries[key].size = body.length;
          return json(res, 200, { key });
        }
        if (req.method === "POST" && m[3] === "commit") { d.entries[key].status = "completed"; return json(res, 200, { key }); }
      }
      if (req.method === "PUT" && (m = url.match(/^\/api\/records\/(\w+)\/draft$/))) {
        const d = state.drafts[m[1]];
        const b = JSON.parse(body);
        if (rejectDraftUpdate) return json(res, 200, { ...draftView(m[1]), errors: [{ field: "metadata.creators", messages: ["invalid"] }] });
        d.metadata = b.metadata;
        d.files = b.files;
        d.access = b.access;
        return json(res, 200, draftView(m[1]));
      }
      return json(res, 404, { message: "mock: no route " + req.method + " " + url });
    });
  });
  return { server, state };
}

function runScript(script, env) {
  return new Promise((resolve) => {
    const p = spawn(BASH, ["-c", script], { env: { ...process.env, ...env } });
    let out = "";
    p.stdout.on("data", (d) => (out += d));
    p.stderr.on("data", (d) => (out += d));
    p.on("close", (code) => resolve({ code, out }));
  });
}

const META = {
  title: "Example paper for the scipub extension",
  description: "A test description.",
  creators: [{ given: "Steven", family: "Aston", orcid: "0009-0001-0772-9932", affiliation: "Independent researcher" }],
  license: "cc-by-4.0",
  keywords: ["Quarto"],
  related: [{ identifier: "https://github.com/StevenAston/sci.pub.kit", scheme: "url", relation: "issupplementedby", resource_type: "software" }],
};

async function scenario(name, { meta = META, tag = "paper-v0.1.0", api, setup, mock = {}, env: extra = {} }, check) {
  const tmp = mkdtempSync(join(tmpdir(), "scipub-zenodo-"));
  const { server, state } = makeZenodo(mock);
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  try {
    if (setup) setup(state);
    for (const f of ["paper.pdf", "paper.html", "paper-source.zip"]) writeFileSync(join(tmp, f), "content of " + f);
    writeFileSync(join(tmp, "zenodo.json"), JSON.stringify(meta));
    const env = {
      ZENODO_TOKEN: TOKEN, ZENODO_JSON: join(tmp, "zenodo.json").replace(/\\/g, "/"),
      TAG: tag, STEM: "paper", DEPOSIT_DIR: tmp.replace(/\\/g, "/"),
      SCIPUB_ZENODO_API: api || `http://127.0.0.1:${server.address().port}/api`,
      GITHUB_STEP_SUMMARY: "",
      ...extra,
    };
    const r = await runScript(extractScript(), env);
    assert.ok(!r.out.includes(TOKEN), `${name}: the token appeared in the output`);
    assert.ok(!state.published_called, `${name}: a publish endpoint was called`);
    for (const e of state.log) {
      assert.equal(e.accept, "application/vnd.inveniordm.v1+json", `${name}: missing InvenioRDM Accept header`);
    }
    check(r, state, tmp);
    console.log(`zenodo: ${name}: ok`);
  } catch (err) {
    console.log(`zenodo: ${name}: FAIL`);
    throw err;
  } finally {
    server.close();
    rmSync(tmp, { recursive: true, force: true });
  }
}

const ORDER = ["paper.pdf", "paper.html", "paper-source.zip"];

function checkDraft(d) {
  assert.deepEqual(d.files.order, ORDER);
  assert.equal(d.files.default_preview, "paper.pdf");
  assert.deepEqual(Object.keys(d.entries).sort(), [...ORDER].sort());
  for (const k of ORDER) assert.equal(d.entries[k].status, "completed");
  const md = d.metadata;
  assert.equal(md.resource_type.id, "publication-preprint");
  assert.equal(md.version, "0.1.0");
  assert.match(md.publication_date, /^\d{4}-\d\d-\d\d$/);
  assert.deepEqual(md.rights, [{ id: "cc-by-4.0" }]);
  assert.deepEqual(md.creators[0].person_or_org.identifiers, [{ scheme: "orcid", identifier: "0009-0001-0772-9932" }]);
  assert.deepEqual(md.creators[0].affiliations, [{ name: "Independent researcher" }]);
  assert.equal(md.related_identifiers[0].relation_type.id, "issupplementedby");
  assert.equal(md.related_identifiers[0].resource_type.id, "software");
  assert.deepEqual(md.subjects, [{ subject: "Quarto" }]);
}

await scenario("first deposit", {}, (r, s) => {
  assert.equal(r.code, 0, r.out);
  const ids = Object.keys(s.drafts);
  assert.equal(ids.length, 1);
  checkDraft(s.drafts[ids[0]]);
  assert.match(r.out, /Draft ready for review \(not published\): http:\/\/127\.0\.0\.1:\d+\/uploads\/1001/);
});

await scenario("new version reuses an unfinished draft", {
  meta: { ...META, record: "500" },
  setup: (s) => {
    s.published["501"] = true;
    s.latest["500"] = "501";
    s.latest["501"] = "501";
    s.drafts["900"] = { metadata: {}, files: { enabled: true }, entries: { "old file.pdf": { status: "completed" } } };
    s.nextDraftOf["501"] = "900";
  },
}, (r, s) => {
  assert.equal(r.code, 0, r.out);
  assert.equal(Object.keys(s.drafts).length, 1, "a second draft was created");
  checkDraft(s.drafts["900"]);
  assert.ok(s.log.some((e) => e.method === "DELETE" && e.url.endsWith("/old%20file.pdf")));
});

await scenario("rejected metadata fails the job", { mock: { rejectDraftUpdate: true } }, (r) => {
  assert.notEqual(r.code, 0);
  assert.match(r.out, /Zenodo rejected fields/);
  assert.match(r.out, /draft \d+ was saved anyway; delete it at http:\/\/127\.0\.0\.1:\d+\/uploads\/\d+/);
});

await scenario("missing record fails", { meta: { ...META, record: "404404" } }, (r) => {
  assert.notEqual(r.code, 0);
  assert.match(r.out, /HTTP 404/);
});

await scenario("a host other than the chosen one is refused", { api: "https://zenodo.org/api" }, (r, s) => {
  assert.notEqual(r.code, 0);
  assert.match(r.out, /refusing API https:\/\/zenodo\.org\/api/);
  assert.equal(s.log.length, 0);
});

await scenario("loopback with userinfo is refused", { api: "http://127.0.0.1:1@zenodo.org/api" }, (r, s) => {
  assert.notEqual(r.code, 0);
  assert.match(r.out, /refusing API/);
  assert.equal(s.log.length, 0);
});

await scenario("unknown zenodo input is refused", { env: { ZENODO_HOST: "staging" } }, (r, s) => {
  assert.notEqual(r.code, 0);
  assert.match(r.out, /must be sandbox or production/);
  assert.equal(s.log.length, 0);
});

await scenario("dry run makes no calls and writes the request bodies",
  { env: { DRY_RUN: "true", ZENODO_TOKEN: "", ZENODO_HOST: "production" } }, (r, s, tmp) => {
  assert.equal(r.code, 0, r.out);
  assert.equal(s.log.length, 0);
  const create = JSON.parse(readFileSync(join(tmp, "requests", "create.json"), "utf8"));
  const draft = JSON.parse(readFileSync(join(tmp, "requests", "draft.json"), "utf8"));
  assert.equal(create.metadata.title, META.title);
  assert.equal(create.files.default_preview, undefined);
  assert.equal(draft.files.default_preview, "paper.pdf");
  assert.deepEqual(draft.files.order, ["paper.pdf", "paper.html", "paper-source.zip"]);
  assert.equal(draft.metadata.version, "0.1.0");
});

await scenario("tag without paper-v is refused", { tag: "v1.0" }, (r, s) => {
  assert.notEqual(r.code, 0);
  assert.match(r.out, /does not start with paper-v/);
  assert.equal(s.log.length, 0);
});

await scenario("incomplete zenodo.yml is refused", { meta: { title: "x", creators: [] } }, (r, s) => {
  assert.notEqual(r.code, 0);
  assert.match(r.out, /zenodo\.yml needs/);
  assert.equal(s.log.length, 0);
});

// The guard itself: call zapi with a publish path in a copy of the script.
{
  const script = extractScript().replace(/\nversion="\$\{TAG#paper-v\}"[\s\S]*$/, '\nzapi POST /records/1/draft/actions/publish\n');
  const { server, state } = makeZenodo();
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const r = await runScript(script, { ZENODO_TOKEN: TOKEN, SCIPUB_ZENODO_API: `http://127.0.0.1:${server.address().port}/api` });
  server.close();
  assert.notEqual(r.code, 0);
  assert.match(r.out, /this workflow never publishes/);
  assert.equal(state.log.length, 0);
  assert.ok(!r.out.includes(TOKEN));
  console.log("zenodo: publish guard: ok");
}
