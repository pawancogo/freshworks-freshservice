# SharePoint Document Storage – Backend Coverage Mapping

Maps **sharepoint_document_TCs.csv** to backend specs or Frontend/E2E. Same backend behaviour for any provider in `DocumentStorageProviderRegistry` and `MarketplaceConfig::MKP_EXTENSION_IDS`.

**CSV:** `TC/sharepoint_document_TCs.csv` · **Linked:** FS-322653, FS-323558, FS-323562, FS-351965

---

## Summary

| Coverage | Count |
|----------|-------|
| Total CSV test cases | 156 |
| Backend (spec examples) | ~26 |
| Frontend / E2E / UI | ~130 |

**Run:** `bundle exec rspec spec/integration/document_storage/ --format documentation`

---

## Backend TC → spec (Storage Configuration, TC-61788216–58)

| TC IDs | Coverage | Spec / example |
|--------|----------|----------------|
| TC-61788216 | ✅ | Empty list when no storage app – `document_storage_configuration_integration_spec.rb` |
| TC-61788219 | ✅ | Dropdown only installed+enabled – shared example "storage apps list includes only installed when stubbed" |
| TC-61788222, 45–48 | ✅ | Valid static path – "returns 200 when storage path is valid static path" |
| TC-61788223, 24, 26, 32, 43, 50 | ✅ | Supported placeholder – "returns 200 when storage path has supported placeholder" |
| TC-61788227 | ✅ | Placeholder dropdown (type `{{`) – "GET document_templates/storage-app-placeholder" |
| TC-61788233, 44 | ✅ | Invalid characters 422 – "returns 422 when storage path has invalid characters" |
| TC-61788234 | ✅ | Empty path 422 – "returns 422 when storage path is empty (storage_app_id set)" |
| TC-61788235, 49, 51 | ✅ | Unsupported placeholder 422 – "returns 422 when storage path has unsupported placeholder" |
| TC-61788252, 53 | ✅ | Trim leading/trailing spaces – "trims leading and trailing spaces from storage path" |
| TC-61788217–18, 20–21, 28–31, 36–42, 54–58 | ⚪ | Frontend / E2E (UI layout, keyboard, tooltips, copy) |

---

## Document upload (TC-61788368–402, TC-61794698–99)

| Range | Coverage | Notes |
|-------|----------|--------|
| TC-61788368 | ✅ | Nested placeholder – path/placeholder validation in config spec |
| TC-61788369–402, TC-61794698–99 | ⚪ | Upload UI, green tick, dialogs – Frontend/E2E |

---

## App uninstall (TC-61788456–69) · App disable (TC-61788616–32)

| Section | Backend | Spec |
|---------|---------|------|
| Uninstall (14 cases) | ✅ subset | `storage_app_uninstall_integration_spec.rb` – disconnect, clear linked templates |
| Disable (17 cases) | ✅ subset | `storage_app_disable_flow_integration_spec.rb` – GET storage_apps `app_enabled` |

Rest of cases: ⚪ Frontend (confirmation, reinstall, re-enable UI).

---

## Audit, retry, localisation, API (remaining)

| Range | Coverage | Notes |
|-------|----------|--------|
| TC-61790043–49 (7) | ⚪ | Audit log – E2E |
| TC-61790187–96 (10) | ⚪ | Retry, bulk, sanitisation, messages – E2E/Security |
| TC-61791065, TC-61793256–71 | ⚪ | Localisation |
| TC-61791916 | ✅ | Get Documents API – request/integration if added |

---

## Traceability: TC ID ↔ testID in specs

Backend TCs are set as **testID** on `it`/`describe`. Multiple TCs → array (e.g. `testID: %w[TC-61788252 TC-61788253]`).

| TC IDs | Example name | testID in spec |
|--------|--------------|----------------|
| TC-61788216 | "when no storage app is installed (empty list stubbed)" | TC-61788216 |
| TC-61788219 | "returns storage_apps array where installed apps have installed_app_id" | TC-61788219 |
| TC-61788222, 45–48 | "returns 200 when storage path is valid static path" | %w[TC-61788222 TC-61788245 … TC-61788248] |
| TC-61788223, 24, 26, 32, 43, 50 | "returns 200 when storage path has supported placeholder" | %w[TC-61788223 …] |
| TC-61788227 | "returns 200 and placeholder data for storage path input" | TC-61788227 |
| TC-61788233, 44 | "returns 422 when storage path has invalid characters" | %w[TC-61788233 TC-61788244] |
| TC-61788234 | "returns 422 when storage path is empty (storage_app_id set)" | TC-61788234 |
| TC-61788235, 49, 51 | "returns 422 when storage path has unsupported placeholder" | %w[TC-61788235 TC-61788249 TC-61788251] |
| TC-61788252, 53 | "trims leading and trailing spaces from storage path" | %w[TC-61788252 TC-61788253] |
| TC-61788456 | "DELETE /api/v2/storage_apps (disconnect) clears linked templates" | TC-61788456 |
| TC-61788616 | "GET /api/_/storage_apps" (app_enabled) | TC-61788616 |

---

## Key integration specs

- `document_storage_configuration_integration_spec.rb` – config, placeholders, path validation
- `storage_apps_integration_spec.rb` – list, stats, disconnect
- `storage_app_uninstall_integration_spec.rb` – disconnect clears templates
- `storage_app_disable_flow_integration_spec.rb` – app_enabled in list
