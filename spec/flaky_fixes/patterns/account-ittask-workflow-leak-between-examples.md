# Account-scoped ittask workflow leak between examples

**Symptom**: Task workflow controller specs fail randomly with wrong field values (e.g. Faker strings from another workflow’s actions), wrong `task.subject`, or nil where a workflow should have set a value.

**Cause**: Examples share `@account`. Active or draft **ittask** (`Workflow::WF_MODULES_LIST['ittask']`) workflows left on the account from a prior example can run in addition to the workflow under test, so Sidekiq-inline execution applies extra actions or the “winning” workflow is not the one the example created.

**Fix**:
- In contexts that build task workflows via the controller or factories, add:
  ```ruby
  before(:each) do
    @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ittask']).destroy_all
  end
  ```
- Prefer this over widening assertions or changing application code.

**Related**: `spec/flaky_fixes/patterns/non-deterministic-test-data-faker-pitfalls.md` (symptoms may look like Faker noise when another workflow wrote a random value).
