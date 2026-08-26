---
name: freshrelease-integration-spec-workflow
description: >-
  Fetches a FreshRelease test case via MCP, authors a type: :request integration spec using the
  integration-test-spec-template and generate_request_specs rules, then runs RSpec in defined order
  with --fail-fast and, on success, runs bin/within-file-check with three random order passes.
  After spec creation and runs, produce a task list with each item’s status (done / failed / skipped).
  Use when the user wants a dev integration test from a FreshRelease test case ID/key, or asks to
  wire FR → spec → within-file-check.
---

# FreshRelease → integration spec → order check

End-to-end workflow for **one** new or updated request spec driven by a **FreshRelease test case**.

## Before writing code

1. **Read** these project rules into context (they are authoritative; resolve conflicts in favor of the integration template’s **Core Principles** for data setup and HTTP-boundary mocks):

   - `.cursor/rules/integration-test-spec-template.mdc`
   - `.cursor/rules/generate_request_specs.mdc`

2. **Confirm MCP**: FreshRelease tools are available (`get_test_case_details_tool`, etc.). The FreshRelease MCP server is configured in **`.cursor/mcp.json`** (`mcpServers.freshrelease`); if the call fails, stop and ask the user to fix that server’s auth/env. Use the agent’s own MCP tool listing to verify available tools and parameters — **do not** assume a machine-specific path.

3. **Working directory**: All shell commands are written relative to the **repo root** (directory containing `spec/` and `bin/within-file-check`). They work the same from any clone of ITILDesk — do not bake in absolute, user-specific paths.

## Step 1 — Resolve the test case key

- Accept **numeric id** (e.g. `61816949`) or **key** (e.g. `TC-61816949`).
- If the user passes digits only, normalize to **`TC-<digits>`** for the MCP call.

## Step 2 — Fetch test case from FreshRelease

- **Inspect** the FreshRelease MCP tool schema via the agent’s own MCP tool discovery (list tools on the `freshrelease` server) before calling. The server itself is registered in **`.cursor/mcp.json`** at the repo root — that file, not any local cache path, is the portable reference for everyone.
- Call **`get_test_case_details_tool`** with:

  - `project`: use the user’s project key if provided; otherwise default **`FS`** (matches common FreshRelease URLs in this repo).
  - `test_case_key`: e.g. `TC-61816949`

- From the response, capture at least: **title**,  **pre-requisite**, **steps**, **expected_results**, **key**, and numeric **id** (for `testID` metadata).

- If the test case text does **not** include enough API detail (HTTP method, path, controller, action), **ask the user** for the endpoint slice (`endpoint` + `controller` + `action` + `api_type`) before generating the YAML/spec.

## Step 3 — Build the shared YAML spec (3-agent pipeline)

Follow **integration-test-spec-template.mdc**:

- **Agent 1 (conceptually)**: Trace external HTTP/gRPC from controller action through services, callbacks, observers; fill `external_services` with `mock_type` (`stub_helper` | `sinatra_fake` | `stub_request`) and prefer existing `spec/support/webmock_helper.rb` mocks.
- **Agent 2 (conceptually)**: Read controller for `feature_name`, `admin_module`, auth route prefix, `requires_temp_feature`, workspace usage; fill `auth`, `features`, `flags`, `workspace`.
- **Agent 3**: Merge into one YAML blob, then generate the spec.

**Non-negotiables from the template**

- Entity data required by the test: create via **real API** calls wrapped in `Sidekiq::Testing.fake!` where applicable—not `create(:model)` for those records.
- External calls: mock only at **HTTP boundary** (`stub_request`, Sinatra fakes, stub helpers under `spec/support/**`), not `allow_any_instance_of` on internal service/query classes (except `Account#features_included?` / similar for Memcache as allowed in the rule).

### Stub-helper inventory (reuse before writing raw `stub_request`)

Agent 1 **MUST** check this inventory first and prefer an existing helper over a raw `stub_request`. All paths are repo-relative:

| Helper module / fake | Lives at | Use for |
|----------------------|----------|---------|
| `SearchStubHelper` | `spec/support/search_stub_helper.rb` | SearchService / Elasticsearch queries (`stub_search_service_request(id_list, document)`). |
| `LegoRecordStoreStubs` | `spec/support/lego_record_store_stubs.rb` | Lego entity / record store lookups driven by an in-memory store (`setup_lego_gem_stubs`). |
| `Integration::DocumentStorage::MarketplaceStubHelper` | `spec/support/integration/document_storage/marketplace_stub_helper.rb` | **Marketplace storage apps** — stubs the FreshRequest HTTP calls used by `Marketplace::ApiActions#fetch_installed_apps` / `#fetch_storage_apps`. Key methods: `stub_storage_apps_for_provider(provider, …)`, `stub_storage_apps_empty`, `stub_storage_apps_api_error`, plus `ensure_storage_provider_extension_ids` / `storage_app_id_for_provider` for the `MKP_EXTENSION_IDS` config lookup. Always use this for any spec that touches storage-app installation, disable, or uninstall flows — **never** re-stub those URLs inline. |
| `FakeFormserv` | `spec/support/fake_formserv.rb` | `formserv-staging.freshworksapi.com` (FormServ). |
| `FakeFreshid` / `FakeFreshidV2` | `spec/support/fake_freshid.rb`, `spec/support/fake_freshid_v2.rb` | `freshidtest.local.dev` / FreshID auth. |
| `FakeLegoServ` | `spec/support/fake_legoserv.rb` | `leg-stage.freshworksapi.com` / Lego HTTP. |
| `FakeCentralServ` | `spec/support/fake_central_serv.rb` | `central-staging.freshworksapi.com` / Central publish. |
| `FakeEmailserv` | `spec/support/fake_emailserv.rb` | `mailservice.email-stag.com` / email delivery. |
| `FakeKairosService` | `spec/support/fake_kairos_service.rb` | `scheduler-staging.freshworksapi.com` / Kairos scheduler. |
| `FakeAnalytics` | `spec/support/fake_analytics.rb` | `staging.freshreportsdev.com` / Freshreports. |
| `FakeStatusPageService` | `spec/support/fake_status_page_service.rb` | Status-page API. |
| `FakeJourneyService` | `spec/support/fake_journey_service.rb` | Journeys service. |
| `FakeFcm` | `spec/support/fake_fcm.rb` | FCM push notifications. |

If a boundary has no helper yet, add one under `spec/support/**` (`*_stub_helper.rb` or `fake_*.rb`) so the next spec can reuse it; see `sinatra-mock-generator` skill for the Sinatra-fake pattern.

## Step 4 — Generate the request spec

Follow **generate_request_specs.mdc** with these **overrides** where they differ:

| Topic | Use |
|--------|-----|
| `testID` | Set from FreshRelease **numeric test case id** (digits only), e.g. `testID: '61816949'`. |
| Examples | **One** `it` block unless the user explicitly asks for more. |
| Placement | `spec/integration/...` (or component `integration_spec/` per rule). |
| Helper | Add `spec/support/integration/...` helper if no helper exists for the endpoint. |

### Repo contract (every generated spec MUST satisfy)

These are non-negotiable; a spec that misses any of them is not ready for review:

- **`type: :request`** on the top-level `describe`, placed under `spec/integration/**` (or a component’s `integration_spec/`). No controller specs, ever.
- **`testID:`** metadata on every `it`, set to the FreshRelease numeric id (digits only, e.g. `testID: '61816949'`).
- **One example per request** — exactly one `it` per HTTP request described by the FreshRelease case, unless the user explicitly asks for more. Do not split a single request into multiple examples to "cover" extra assertions.
- **Boundary mocking only** — stub HTTP/gRPC at the network boundary via `stub_request`, Sinatra fakes, or `spec/support/**/*_stub_helper.rb` modules. Do **not** `allow_any_instance_of` on internal service/query classes (the narrow exceptions from the integration template — e.g. `Account#features_included?` for the Memcache gap — still apply).
- **Assertions**: HTTP status code and a meaningful response-body check (or explicit "no body" assertion for 204). Verify via the API response, never direct DB queries.
- **No per-example `Content-Type` assertions** unless the source FreshRelease case explicitly calls for one (e.g. a TC that validates response format, a download endpoint, or a non-JSON content type). JSON is the default everywhere; asserting it on every example adds noise without catching real regressions.

## Why two run phases (fail-fast smoke vs deeper order check)

Step 5 and Step 6 are **not duplicates** — they catch different classes of failure, and Step 5 is the cheap gate that protects the slower Step 6:

| Phase | Command | What it catches | Cost | When to re-run |
|-------|---------|-----------------|------|----------------|
| **Step 5 — Fast smoke check** | `bundle exec rspec <SPEC> --order defined --fail-fast` | Broken specs, bad mocks, auth/feature/flag mistakes, wrong assertions. Stops on **first** failure so you can fix and retry in seconds. | One RSpec boot, stops at the first red example. | After every edit to the spec or the code it exercises. |
| **Step 6 — Deeper order check** | `bundle exec ruby bin/within-file-check -r 3 <SPEC>` | Order-dependent leakage across examples (shared `let!`, global state, DB fixtures, cache/Sidekiq residue) and intermittents. Runs **defined order first, then 3 random seeds** and classifies the file as clean / broken / order-dependent / intermittent. | Roughly **4× the runtime of Step 5** (defined + 3 random passes). No fail-fast flag. | Only after Step 5 is green. |

Rule of thumb: Step 5 answers *"is this spec correct at all?"*; Step 6 answers *"is this spec stable when the suite runs in random order on CI?"*. Running Step 6 on a broken file just wastes 3 extra random passes — always gate it on Step 5 being green.

## Step 5 — Run in defined order with fail-fast

Run **once**; stop on the first failing example:

```bash
bundle exec rspec "<SPEC_PATH>" --tag type:request --order defined --fail-fast
```

- If this **fails**: fix the spec or the implementation, then re-run Step 5. **Do not** run `within-file-check` until this passes — see "Why two run phases" above.

## Step 6 — Within-file order check (3 random orders)

Only if Step 5 **exits 0**:

```bash
bundle exec ruby bin/within-file-check -r 3 "<SPEC_PATH>"
```

Notes:

- **`-r 3`**: three random seeds per file (matches the tool default; kept explicit so the command is self-documenting).
- The helper runs **defined order first**, then **N random** runs, and prints a classification (clean / broken / order-dependent / intermittent) plus a **Reproduce** RSpec line on failure. Step 5 is an independent fail-fast gate that runs earlier and cheaper.
- If `./bin/within-file-check` is executable in the environment, `./bin/within-file-check -r 3 "<SPEC_PATH>"` is equivalent.

## Step 7 — Task list (after spec + runs)

**Always** end the workflow (after the spec exists and after Step 5 / Step 6 attempts) with a **concise list of tasks and status**. This is the handoff checklist for the user or PR.

Include at least:

| Task | Status |
|------|--------|
| FreshRelease test case fetched (`TC-…`) | done / failed (reason) |
| YAML / planning notes (if used) | done / skipped |
| Request spec written / updated (`<SPEC_PATH>`) | done / failed |
| Step 5 RSpec (`--fail-fast`) | passed / failed |
| Step 6 `within-file-check -r 3` | passed / skipped (why) / failed |

**Status values** (use consistently):

- **done** — completed successfully.
- **passed** — command exited 0.
- **failed** — blocked or error; one short reason.
- **skipped** — not run or not applicable; say why (e.g. “Step 5 failed, order check not run”).

You may add rows (e.g. helper added, mocks, rule updates). Keep the table **short**; expand only if the user needs debugging detail.

## Failure handling

- **Step 5 failure**: read RSpec output; fix mocks, auth headers, feature stubs, or example data. Re-run Step 5, then Step 6.
- **Step 6 non-clean** (`order_dependent`, `broken`, `intermittent`): use the **Reproduce** line the tool prints (`bundle exec rspec ... --order random:<seed>`) and fix shared state / `let!` / order-dependent setup. See `reference.md` for the classification meanings.

## Optional

- For **how to run request specs** (full suite, directory, single file/line, random order), follow the team guide: [Writing Service-Level Tests with Request Specs (Confluence)](https://confluence.freshworks.com/spaces/FRES/pages/576217020/Writing+Service-Level+Tests+with+Request+Specs+A+Comprehensive+Guide). Same commands are summarized in [reference.md](reference.md) alongside this skill’s fail-fast + `within-file-check` steps.
