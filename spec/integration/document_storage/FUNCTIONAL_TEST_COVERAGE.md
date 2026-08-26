# Document Storage – Functional Test Coverage (Backend)

Maps **functional test areas** to **backend specs**. Suite is provider-agnostic: add provider to config + registry; all specs loop over `DocumentStorageProviderRegistry.all`—no new spec files.

---

## 1. Storage apps configuration

| Functional area | Spec |
|-----------------|------|
| List storage apps (GET index), 403 unauthenticated, 500 marketplace fail | `storage_apps_integration_spec.rb` – "GET /api/_/storage_apps", shared examples |
| Stats (valid/invalid), disconnect (DELETE 202), invalid provider 400 | Same – "storage provider stats and destroy", shared examples |

---

## 2. Document template storage configuration

| Functional area | Spec |
|-----------------|------|
| Template storage_app_id / storage_config | `document_template_spec.rb`, `templates_controller_spec.rb` |
| Storage path validation (empty, invalid chars, placeholders, trim) | `document_storage_configuration_integration_spec.rb` – "document template storage path validation" |

---

## 3. Requested document – storage status (callback)

| Functional area | Spec |
|-----------------|------|
| PATCH storage_status (upload_success / upload_failed), invalid → 400, required fields | `requested_documents_controller_storage_status_spec.rb`, **per-provider:** `requested_documents_storage_per_provider_integration_spec.rb` |
| Preserve meta, clear error_code on success, clear path on fail | Same |

---

## 4. Requested document – index with storage_meta

| Functional area | Spec |
|-----------------|------|
| GET documents?include=storage_meta, storage_meta fields, no storage when no storage_app_id | `requested_documents_controller_spec.rb`, **per-provider:** `requested_documents_storage_per_provider_integration_spec.rb` |

---

## 5. Service layer

| Functional area | Spec |
|-----------------|------|
| DocumentStorageStatusUpdate upload_success/upload_failed, validation | `document_storage_status_update_spec.rb` (per provider with app_id) |

---

## 6. Storage data destroyer

| Functional area | Spec |
|-----------------|------|
| Clears templates/documents for storage_provider_app_id | `storage_data_destroyer_spec.rb` |

---

## 7. App uninstall (disconnect) – FS-345651

| Functional area | Spec |
|-----------------|------|
| DELETE 202, linked templates cleared, no templates linked | `storage_apps_integration_spec.rb`, `storage_app_uninstall_integration_spec.rb` |

---

## 8. App disable flow – FS-345650

| Functional area | Spec |
|-----------------|------|
| GET storage_apps app_enabled, storage_app_enabled?(app_id) | `storage_app_disable_flow_integration_spec.rb`, `storage_utils_spec.rb` |

---

## Adding a new storage provider

1. **Config:** `config/marketplace.yml` – add `<provider_key>: <extension_id>`; optionally `constants.rb` display name.
2. **Registry:** `spec/support/document_storage_provider_registry.rb` – add `'<provider_key>'` to `DOCUMENT_STORAGE_PROVIDERS`.
3. **(Optional)** TC CSV in `TC/`, mapping in `TC_mappings/`, row in support README.
4. **Verify:** `bundle exec rspec spec/integration/document_storage/ --format documentation`

**Specs that auto-include new provider:** `storage_apps_integration_spec`, `storage_app_uninstall_integration_spec`, `requested_documents_storage_per_provider_integration_spec`, `document_storage_status_update_spec`. Full steps: `spec/support/integration/document_storage/README.md`, `.cursor/rules/add-storage-provider.mdc`.

---

## TC mappings and functional sheet

| Provider | CSV (`TC/`) | Backend mapping (`TC_mappings/`) |
|----------|-------------|-----------------------------------|
| SharePoint | `sharepoint_document_TCs.csv` | `sharepoint_BACKEND_COVERAGE_MAPPING.md` |

Map sheet columns (Test case ID, Provider, Expected result) to "Functional area" and "Spec" above. Optional column: spec file + example name for traceability.
