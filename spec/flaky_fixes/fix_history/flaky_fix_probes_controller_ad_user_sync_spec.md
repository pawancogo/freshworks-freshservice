# Flaky Fix: probes_controller_ad_user_sync_spec

## Spec
`components/cmdb/spec/controllers/itil/probes_controller_ad_user_sync_spec.rb`

## Failure
`not able to find service_authentication with type: probe for the account`

## Seeds
62381, 9630

## Rate
1 failure, 2%

## Root Cause
The spec calls `current_account.registration_key(:probe)` which internally calls
`discovery_register_secret_cache('probe')` → `Account.current.service_authentications.find_by(service_type: 'probe').secret`.

The `service_authentication` record with `service_type: 'probe'` is created by a data migration
(`20230803085000_add_discovery_secrets_to_service_authentications`) during bootstrap. Under certain
test orderings, this record may not exist (e.g., if the test DB slot was bootstrapped without
running this migration, or if transactional rollback from a `before_all` in another spec removed it).

## Fix
Added a `before_all` block that ensures the `service_authentication` record exists via
`find_or_create_by`, matching the pattern used in `probes_controller_spec.rb:166`.

## Date
2026-06-02
