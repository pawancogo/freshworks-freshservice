# Reference — FreshRelease integration spec workflow

## YAML spec skeleton (fill before coding)

Use the full template in `.cursor/rules/integration-test-spec-template.mdc` (Shared YAML Spec Template section). Minimum sections:

- `endpoint` (method, path, controller, action, api_type, `test_case_id`)
- `auth`, `features`, `flags`, `workspace`
- `external_services` (empty only if verified)
- `request`, `responses`, `sidekiq`, `notes`

## MCP: `get_test_case_details_tool`

- **Required**: `project`, `test_case_key`
- **Key format**: `TC-<number>` (normalize numeric input to this form).

## Running request specs (team guide)

Canonical doc: [Writing Service-Level Tests with Request Specs: A Comprehensive Guide](https://confluence.freshworks.com/spaces/FRES/pages/576217020/Writing+Service-Level+Tests+with+Request+Specs+A+Comprehensive+Guide) (Freshservice Confluence, space **FRES**).

From that guide and `.cursor/rules/generate_request_specs.mdc`, run from the **repo root** (`itildesk/`):

| Goal | Command |
|------|---------|
| Full request-spec suite (all `type: :request`) | `bundle exec rspec --tag type:request --format documentation` |
| All specs under a directory | `bundle exec rspec spec/integration --format documentation` |
| Deeper shuffle (catch order deps) | `bundle exec rspec --tag type:request --order random` (optionally `--seed N` to reproduce) |
| Single file | `bundle exec rspec spec/integration/path/to_spec.rb --format documentation` |
| Single example (line) | `bundle exec rspec spec/integration/path/to_spec.rb:42 --format documentation` |

Use `DISABLE_SIMPLECOV=true` locally if you want to skip coverage overhead (some CI/docs use this for faster feedback).

## This workflow: fail-fast smoke vs deeper order check

After the spec file exists, run the **two-phase** workflow from `SKILL.md`. The two phases are complementary — they catch different failure modes, and the fast phase gates the slow one:

| Phase | Command | What it catches | Cost |
|-------|---------|-----------------|------|
| **Fast smoke (`--fail-fast`)** | `bundle exec rspec SPEC --tag type:request --order defined --fail-fast` | Broken specs, bad mocks, wrong assertions, auth/feature/flag mistakes. Stops on **first** failure so you can iterate in seconds. | One RSpec boot, exits at the first red example. |
| **Deeper order check (`-r 3`)** | `bundle exec ruby bin/within-file-check -r 3 SPEC` | Order-dependent leakage across examples (shared `let!`, global state, DB/cache/Sidekiq residue) and intermittents. Runs defined + 3 random seeds and classifies the file. | ~4× the fast-phase runtime; no `--fail-fast` flag exists on this tool. |

Run the fast smoke after every code change. Only run the order check once the fast smoke is green — otherwise you pay for 3 random passes on a file that is already broken.

## Stub-helper inventory (currently supported)

Prefer these helpers over raw `stub_request` / `allow_any_instance_of`. All paths are repo-relative.

### Ruby stub helpers

| Helper module | Path | Use for |
|---------------|------|---------|
| `SearchStubHelper` | `spec/support/search_stub_helper.rb` | SearchService / Elasticsearch queries. |
| `LegoRecordStoreStubs` | `spec/support/lego_record_store_stubs.rb` | Lego entity / record store lookups via in-memory store. |
| `Integration::DocumentStorage::MarketplaceStubHelper` | `spec/support/integration/document_storage/marketplace_stub_helper.rb` | **Marketplace storage apps** — HTTP boundary stubs for `Marketplace::ApiActions#fetch_installed_apps` / `#fetch_storage_apps`. Primary methods: `stub_storage_apps_for_provider(provider, display_name:, app_enabled:)`, `stub_storage_apps_empty`, `stub_storage_apps_api_error`, `ensure_storage_provider_extension_ids`, `storage_app_id_for_provider(provider)`. Mandatory for any spec touching storage-app install / disable / uninstall flows — never re-stub those URLs inline. |

### Sinatra fakes (wire via `stub_request(...).to_rack(FakeX)`)

| Fake class | Path | Domain / purpose |
|------------|------|------------------|
| `FakeFormserv` | `spec/support/fake_formserv.rb` | `formserv-staging.freshworksapi.com` (FormServ). |
| `FakeFreshid` | `spec/support/fake_freshid.rb` | `freshidtest.local.dev` (FreshID). |
| `FakeFreshidV2` | `spec/support/fake_freshid_v2.rb` | FreshID v2 endpoints. |
| `FakeLegoServ` | `spec/support/fake_legoserv.rb` | `leg-stage.freshworksapi.com` (Lego HTTP). |
| `FakeCentralServ` | `spec/support/fake_central_serv.rb` | `central-staging.freshworksapi.com` (Central publish). |
| `FakeEmailserv` | `spec/support/fake_emailserv.rb` | `mailservice.email-stag.com` (email delivery). |
| `FakeKairosService` | `spec/support/fake_kairos_service.rb` | `scheduler-staging.freshworksapi.com` (Kairos scheduler). |
| `FakeAnalytics` | `spec/support/fake_analytics.rb` | `staging.freshreportsdev.com` (Freshreports). |
| `FakeStatusPageService` | `spec/support/fake_status_page_service.rb` | Status-page API. |
| `FakeJourneyService` | `spec/support/fake_journey_service.rb` | Journeys service. |
| `FakeFcm` | `spec/support/fake_fcm.rb` | FCM push notifications. |

If a new boundary needs mocking, add a `*_stub_helper.rb` or `fake_*.rb` under `spec/support/**` (see the `sinatra-mock-generator` skill) — do **not** inline a raw `stub_request` that the next spec will have to duplicate.

## `within-file-check` behavior (see `lib/within_file_order_check/main.rb`)

1. Runs `bundle exec rspec` with `--order defined` (plus `type:request` tag for integration paths).
2. Runs **N** random seeds (`--random-runs`, default **3**).
3. Exits **non-zero** if the file is not `:clean` (broken, order-dependent, or intermittent).

There is **no** `--fail-fast` flag on `within-file-check` itself; use the separate **Phase 1** RSpec command for fail-fast before invoking it.

## Classification quick reference

| Label | Meaning |
|--------|---------|
| Clean | Defined + all random runs passed |
| Broken | Fails in defined order |
| Order dependent | Defined passes; at least one random fails (not all) |
| Intermittent | Defined passes; all random runs fail |

## Task list after spec + runs

Per `SKILL.md` **Step 7**, after creating/updating the spec and running Step 5 (and Step 6 when applicable), output a **task list with status** for the user:

- Minimum rows: FR fetch, spec file, Step 5 result, Step 6 result (or skipped with reason).
- Status: **done** / **passed** / **failed** / **skipped** (with a brief reason for failures and skips).

This is required workflow output, not optional documentation.
