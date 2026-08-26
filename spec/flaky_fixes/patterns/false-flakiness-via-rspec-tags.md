# False Flakiness via RSpec Tags in CI Reruns (Integration Specs)

**Symptom**: An integration test fails in the initial CI run with a `400 Bad Request` (`ActionController::UnpermittedParameters`) but passes in the CI rerun. It also passes locally if run without the `--tag type:request` flag.

**Context**: Integration tests run in CI via `rake spec:integration_spec_group` automatically append `--tag type:request`. This loads `integration_spec_helper.rb`, which enforces strict parameter checking (`action_on_unpermitted_parameters = :raise` via `API_LAYER`).

However, the Jenkins rerun script (`RspecV3.groovy`) runs `rspec <file_path>` directly *without* appending `--tag type:request`. This causes the rerun to fall back to loading `spec_helper.rb`, which has a global override disabling strict parameter checking (`action_on_unpermitted_parameters = nil`). 

**Fix:** 
1. Run locally with `--tag type:request` to reproduce the 400 error.
2. Fix the controller by adding the missing parameters to the permitted `additional_fields` list.
3. Do not treat this as a test isolation issue; it is a genuine bug hidden by the rerun configuration.