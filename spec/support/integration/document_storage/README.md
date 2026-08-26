# Document Storage Integration Tests

Provider-agnostic integration tests for document storage (SharePoint, Box, etc.). Same specs run for every provider in `DocumentStorageProviderRegistry`; add a provider in config + registry only—no new spec code.

---

## Add a new storage provider


| Step | File                                                          | Action                                                                                                                    |
| ---- | ------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| 1    | `config/marketplace.yml`                                      | Add `<provider_key>: <extension_id>` under `mkp_extension_ids`                                                            |
| 2    | `spec/support/document_storage_provider_registry.rb`          | Add `'<provider_key>'` to `DOCUMENT_STORAGE_PROVIDERS`                                                                    |
| 3    | `components/document_generator/lib/doc_template/constants.rb` | (Optional) Add `'<provider_key>' => 'Display Name'` to `STORAGE_PROVIDERS_DISPLAY_NAMES`                                  |
| 4    | `TC/`, `TC_mappings/`                                         | (Optional) Add `<provider_key>_document_TCs.csv` and `<provider_key>_BACKEND_COVERAGE_MAPPING.md`; add row in table below |


**Run:** `bundle exec rspec spec/integration/document_storage/ --format documentation`

**Full workflow (TC + fs-docker PR):** `.cursor/rules/add-storage-provider.mdc`  
**Checklist & spec list:** `spec/integration/document_storage/FUNCTIONAL_TEST_COVERAGE.md`

---

## Files here


| File                             | Purpose                                                                                   |
| -------------------------------- | ----------------------------------------------------------------------------------------- |
| `storage_apps_api_helper.rb`     | API helpers: storage apps, requested document, document template, storage-app-placeholder |
| `storage_provider_registry.rb`   | Re-exports registry for integration specs                                                 |
| `storage_app_shared_examples.rb` | Shared examples: index, stats, destroy, path validation                                   |
| `marketplace_stub_helper.rb`     | Stubs `get_storage_apps`; supports `app_enabled` for disable flow                         |


---

## Endpoints covered


| Endpoint                                                         | Spec(s)                                                                                                                   |
| ---------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| GET /api/_/storage_apps                                          | storage_apps_integration_spec, document_storage_configuration_integration_spec, storage_app_disable_flow_integration_spec |
| GET/DELETE /api/v2/storage_apps                                  | storage_apps_integration_spec, storage_app_uninstall_integration_spec                                                     |
| GET /api/v2/documents?include=storage_meta, PATCH storage_status | requested_documents_storage_per_provider_integration_spec                                                                 |


---

## TC CSVs and mappings


| CSV (`TC/`)                              | Mapping (`TC_mappings/`)                     |
| ---------------------------------------- | -------------------------------------------- |
| `sharepoint_document_TCs.csv`            | `sharepoint_BACKEND_COVERAGE_MAPPING.md`     |
| *new:* `<provider_key>_document_TCs.csv` | `<provider_key>_BACKEND_COVERAGE_MAPPING.md` |


