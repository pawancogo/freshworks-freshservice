---
applyTo:
  - "**"
---

Your task is to completely clean up ERM `<feature_flag>` from all the backend files (ruby, erb), legacy JavaScript files, frontend files (`frontend/` directory) and configuration files in the repository.

Backend files includes Rspec test cases as well, do not skip cleaning up Rspec test cases at any cost. Ensure that every single Rspec file has references to `<feature_flag>` completely removed.

Once you have removed all references to the `<feature_flag>` the developer will then review and work on any cleaning up any remaining references to the `<feature_flag>`. If you cleanup the `<feature_flag>` perfectly, SIGNIFICANTLY improve the quality of the developer's work, so take your time, and do a thorough job.


Cleanup Goals:
- Reduce the likelihood of a coding agent pull request being incomplete and increasing the efforts required by the developer to complete the task.
- Allow the agent to complete its task more quickly by skipping development environment setup and focusing on the cleanup task.
- DO NOT intentionally leave any references to the `<feature_flag>` in the repository due to "time constaints" or "large number of files remaining" or "don't affect production functionality" reasons.
- Take your time and ensure that the cleaned up code is syntactically correct, and the development team receives a perfect PR that can be merged without any additional work.
- NEVER perform "partial cleanup" of the `<feature_flag>` in Rspec letting the developer to clean up the remaining references.
- ENSURE **ZERO** references to `<feature_flag>` remain in the codebase


## Backend Method references for `<feature_flag>`

The below methods are available in all ruby and erb files for all `<feature_flag>` and must be removed completely.

For a given `<feature_flag>`

- `<feature_flag>?` — returns a boolean indicating whether the `<feature_flag>` is enabled for the current account.
- `enable_<feature_flag>!` — creates the `<feature_flag>`.
- `clear_<feature_flag>!` — removes the `<feature_flag>`.

In addition, there may be **wrapper methods** for this `<feature_flag>` defined in the codebase

### Wrapper Methods
A method is considered a **wrapper method** for a `<feature_flag>` if:
- Its body contains only a call to `<feature_flag>?` (with or without trivial memoization).
- It has no additional logic, conditions, or unrelated method calls.

Below examples show examples of wrapper method and non wrapper method for a sample `<feature_flag>` called `itsm_category_hierarchy`.

**Example — wrapper (safe to remove):**  

The below method is just a pass‑through to the `<feature_flag>` and can be deleted once the  `<feature_flag>` is removed.

```ruby
def category_hierarchy_enabled?  
  itsm_category_hierarchy?  
end
```

**Example — NOT a wrapper (keep method, remove only the flag check):**  
The below method is **not** a wrapper method because it contains **additional business logic** (`portal_category_customization_enabled?` and `support_v2?`).  
Even after removing the  `<feature_flag>` check, the method still has meaning and should remain in place.

```ruby
def should_show_category_hierarchy?  
  Account.current.itsm_category_hierarchy? &&  
  !Account.current.portal_category_customization_enabled? &&  
  Account.current.support_v2?
end
```

## Formatting guidelines

- Always ensure no whitespace or blank lines remain after the cleanup i.e., if the contents of a line are emptied, delete the entire line.
- Maintain spacing and indentation consistent with the surrounding code.
- **Preserve the original order of methods, classes, and modules.**
  - When modifying a method’s contents, keep it in its original position in the file.
  - Do not move methods up or down to fill gaps left by deleted methods.

## Backend `<feature_flag>` Cleanup Instructions

These instructions must be followed when cleaning up a specific `<feature_flag>` for backend code (Ruby and ERB files, including Rspec test cases).

- When removing any method definition or variables or constants ensure that all references to that is removed completely from the codebase before removing the method definition or variable or constant.
- Do not attempt to refactor or improve code beyond what is necessary for the `<feature_flag>` cleanup.
- Ensure that `<feature_flag>` are cleaned up completely without leaving any redundant boolean expressions which can be simplified.
- Do not prioritise only “critical path” files. All `*.rb` and `*.erb` files — including Rspec cases — must be cleaned before removing the flag from configuration.
- Ensure that the `<feature_flag>` references are removed completely `config/erm.yml` and `config/erm/**.yml` and `config/temp_features.yml` configuration files.
- Ensure all the references **wrapper methods** are completely removed.

**Clean up transitive wrapper methods**
- For a given `<feature_flag>`, if a wrapper method is referenced by another method, and that method only validates the wrapper method, then that method and it's references must also be removed.

**Example — Transitive wrapper method**

The below example illustrates this:
1. The method `category_hierarchy_enabled?` is a wrapper method for the `<feature_flag>` `itsm_category_hierarchy`.
2. The method `hierarchy_enabled?` calls `category_hierarchy_enabled?` and has no other logic.
3. During cleanup, both `category_hierarchy_enabled?` and `hierarchy_enabled?` and it's references must be removed.

```ruby
def category_hierarchy_enabled?
  Account.current.itsm_category_hierarchy?
end

def hierarchy_enabled?
  return if category_hierarchy_enabled?
  render_request_error(:require_feature, 403, feature: :itsm_category_hierarchy )
end
```

**Variable cleanup in ERB files**

  - If a variable assigned to `<feature_flag>?` or a wrapper method is found in an ERB file, **remove all references** to that variable within the same file.
  - If that variable that is assigned to `<feature_flag>?` or a wrapper method is passed to another ERB via `:locals` in a `render` call, remove all references to that variable in the partial being rendered.

  **Example — ERB variable passed to a partial**

  The below example illustrates this:
  1. The variable `isCategoryHierarchyAllowed` is assigned from `Account.current.itsm_category_hierarchy?` in the parent ERB file.
  2. The variable is passed to a partial (`app/views/catalog/shared/_categories_list.html.erb`) via `render` call with the `:locals` option.
  3. During cleanup, both the assignment in the parent ERB and all references of the variable in that partial must be removed.

**Before cleanup:**
**Parent ERB file:** `app/views/catalog/index.html.erb`
```erb
<% isCategoryHierarchyAllowed = Account.current.itsm_category_hierarchy? %>
<%= render partial: "catalog/shared/categories_list",
          locals: { sort_order: @sort_order,
                    isCategoryHierarchyAllowed: isCategoryHierarchyAllowed } %>
```

**Partial ERB file:** `app/views/catalog/shared/_categories_list.html.erb`
```erb
<% if isCategoryHierarchyAllowed %>
  <div class="category-list"></div>
<% else %>
  <div class="fallback"></div>
<% end %>
```

**After cleanup: (CORRECT)**
**Parent ERB file:** `app/views/catalog/index.html.erb`
```erb
<%= render partial: "catalog/shared/categories_list",
          locals: { sort_order: @sort_order } %>
```
**Partial ERB file:** `app/views/catalog/shared/_categories_list.html.erb`
```erb
<div class="category-list"></div>
```

**After cleanup: (INCORRECT)**
**Parent ERB file:** `app/views/catalog/index.html.erb`
```erb
<%= render partial: "catalog/shared/categories_list",
          locals: { sort_order: @sort_order,
                    isCategoryHierarchyAllowed: true } %>
```
**Partial ERB file:** `app/views/catalog/shared/_categories_list.html.erb`
```erb
<% if isCategoryHierarchyAllowed %>
  <div class="category-list"></div>
<% else %>
  <div class="fallback"></div>
<% end %>
```

**Safe Navigation in `<feature_flag>?`**
- Often `<feature_flag>` check use safe navigation operator (`&.`) prior to calling the `<feature_flag>?` method. In such cases as well, treat them as without safe navigation operator and clean them up completely.

For example, if the `<feature_flag>` being cleaned up is `itsm_category_hierarchy`, you may see code like below:

```ruby
def fetch_hierarchy_info(opts)
  return unless Workspace.current&.itsm_category_hierarchy?
  opts.dig(:hierarchy_info_cache, id, :hierarchical_info)
end
```

**Correct cleanup** must be cleaned up as below:
- Treat `Workspace.current&.itsm_category_hierarchy?` as `Workspace.current.itsm_category_hierarchy?` and clean it up accordingly.

```ruby
def fetch_hierarchy_info(opts)
  opts.dig(:hierarchy_info_cache, id, :hierarchical_info)
end
```

**Incorrect cleanup** that must be avoided:
```ruby
def fetch_hierarchy_info(opts)
  return unless Workspace.current
  opts.dig(:hierarchy_info_cache, id, :hierarchical_info)
end
```

## RSpec test cases Cleanup Instructions

- Cleaning up `<feature_flag>` in RSpec test cases are critical and must not be skipped at any cost.
- RSpec tests often include setup and teardown logic tied to `<feature_flag>`. When cleaning up a GA'd `<feature_flag>`, follow these rules to ensure specs remain valid and error‑free.

### Enabled `<feature_flag>` Scenarios

These scenarios validate business logic gated by the `<feature_flag>` being **enabled**.

- `enable_<feature_flag>!`
- `allow_any_instance_of(<Class>).to receive(:<feature_flag>?).and_return(true)`
- `allow(<Class>).to receive_message_chain(:..., :<feature_flag>?).and_return(true)`

**Actions:**
- Remove the enabling call or stub from the test setup.
- Remove any expectations or assertions tied to the `<feature_flag>` enabled behaviour.
- If the spec no longer makes sense without the `<feature_flag>`, remove the entire example or block.

> ✅ These must be removed because the predicate method `<feature_flag>?` will no longer exist.

### Disabled `<feature_flag>` Scenarios

These scenarios validate behaviour when the <feature_flag> is **disabled**.

- `clear_<feature_flag>!`
- `allow_any_instance_of(<Class>).to receive(:<feature_flag>?).and_return(false)`
- `allow(<Class>).to receive_message_chain(:..., :<feature_flag>?).and_return(false)`
- `allow(<instance>).to receive(:<feature_flag>?).and_return(false)`

#### a. Any stub to `false` means “flag disabled” scenario

If a spec — whether in a `before`/`after` hook, `let` block, or **directly inside the `it` body** — contains a stub that forces `<feature_flag>?` to return `false`:

- The test is explicitly validating behaviour when the `<feature_flag>` is disabled.
- Once the `<feature_flag>` is GA, this scenario is obsolete.
- **Remove the entire `it` block, context, or file** gated by this setup, even if there are other assertions unrelated to the `<feature_flag>`.

**Example — remove entire spec**
```ruby
# Before
it 'loads categories and sets defaults' do
  allow(account).to receive(:itsm_category_hierarchy?).and_return(false)
  controller.send(:load_categories)
  expect(assigns(:categories)).to be_present
  expect(assigns(:default_category)).to eq('General')
end

# After
# Entire `it` block removed
```
*Reason:* The stub to `false` means the test is for the disabled `<feature_flag>` scenario.

#### b. Test teardown (isolation only)

If the stub to `false` appears **only in teardown** (e.g., `after(:each)`) to reset state after enabling the `<feature_flag>` earlier in the test:

- Remove the teardown call.
- Do **not** remove the spec itself unless it also contains a stub to `false` in its setup or body.

**Example — teardown only**
```ruby
# Before
after(:each) do
  allow(account).to receive(:itsm_category_hierarchy?).and_return(false)
end

# After
# Entire after block removed
```

> ✅ Always remove any spec that stubs `<feature_flag>?` to `false` in its setup or body — regardless of other assertions — because it is inherently a “flag disabled” scenario.


### Preserving `context` blocks with `before` hooks

When removing `<feature_flag>` related lines from specs, be careful not to broaden the scope of `before` hooks unintentionally.

**Do not delete a `context` block if:**
- It is the **only** `context` wrapping the remaining code, **and**
- It contains a `before`, `before(:each)`, `before(:all)`, or `before_all` block after flag‑related lines are removed.

**Why:** Removing the `context` in this case will move the `before` block to a broader scope (e.g., file‑level), causing it to run for every example in the file instead of only the intended subset.

**Allowed removals:**
- If the `context` is nested inside another `context` or `describe` and removing it does not broaden the scope of any `before` block.
- If the `context` contains no `before` block after cleanup.

**Example:**
# Before cleanup
```ruby
context 'when itsm_category_hierarchy is enabled' do
  before do
    allow(account).to receive(:itsm_category_hierarchy?).and_return(true)
    allow(controller).to receive(:catalog_hierarchy_max_level).and_return(3)
  end

  it 'sets hierarchy related variables' do
    controller.send(:load_categories)
    expect(assigns(:category_update_in_progress)).to eq(true)
  end
end
```
# Incorrect cleanup – broadens scope
```ruby
before do
  allow(controller).to receive(:catalog_hierarchy_max_level).and_return(3)
end

it 'sets hierarchy related variables' do
  controller.send(:load_categories)
  expect(assigns(:category_update_in_progress)).to eq(true)
end
```
# Correct cleanup – keep the context
```ruby
context 'when itsm_category_hierarchy is enabled' do
  before do
    allow(controller).to receive(:catalog_hierarchy_max_level).and_return(3)
  end

  it 'sets hierarchy related variables' do
    controller.send(:load_categories)
    expect(assigns(:category_update_in_progress)).to eq(true)
  end
end
```

### RSpec hook cleanup (with empty‑block removal)

When removing `<feature_flag>?` stubs, mocks, or any other code inside an RSpec hook (`before`, `after`, `around`, `before_all`):

1. **Remove only the `<feature_flag>?`‑related lines**.
2. **Immediately check** if the hook body is now empty (no executable code, only whitespace or comments).
3. **If empty**:
   - Delete the entire hook block, including the `before(:each) do` / `end` lines (or `{ ... }` form).
   - Do not leave `before do … end` shells in the file.
4. **If not empty**:
   - Keep the hook and leave the remaining logic intact.
5. DO NOT remove the RSpec block if the contents of the blocks are not touched as part of `<feature_flag>` cleanup.

**Example – (CORRECT) Safe to remove before hook**

```ruby
# Before
before(:each) do
  allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(true)
end

# After
# Entire before block removed
```

**Example – (INCORRECT) DO NOT REMOVE before hook**
- Removing the entire `before` block is incorrect here because other setup logic remains in the block.
- The correct way is to remove only the line related to the `<feature_flag>`.

```ruby
# Before
before(:all) do
  allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(true)
  setup_test_data
end

# After (GA = true)
before(:all) do
  setup_test_data
end
```

**Example – (CORRECT) Safe to remove single line before hook**
```ruby
# Before
before { allow(Account.current).to receive(:itsm_category_hierarchy?).and_return(true) }

# After
# Entire before block removed
```

## Legacy JavaScript `<feature_flag>` Cleanup Instructions
- JavaScript files in the `public/javascripts` directory are considered as legacy javascript files.
- These files may contain references to `<feature_flag>` which is passed from the backend to the frontend via `TEMP_FLAGS` constant present in `app/views/layouts/_portal_v2_head.erb` ERB file.
- If `<feature_flag>` is passed to the frontend via `TEMP_FLAGS`, remove all references to that `<feature_flag>` in all legacy javascript files present in `public/javascripts` directory.
- Remove the corresponding entry from `TEMP_FLAGS` in `app/views/layouts/_portal_v2_head.erb` file.
- For example, if the `<feature_flag>` being cleaned up is `itsm_category_hierarchy`, then remove all references to `TEMP_FLAGS.is_category_hierarchy_allowed` in `public/javascripts` directory.

```erb
  # app/views/layouts/_portal_v2_head.erb
  <%= javascript_tag do %>
  TEMP_FLAGS = {
    "is_category_hierarchy_allowed":  <%= current_account.itsm_category_hierarchy? || false %>
  };
  <% end %>
```


## Frontend `<feature_flag>` Cleanup Instructions

These instructions must be followed when cleaning up a specific `<feature_flag>` for frontend code (Ember.js components and templates).

### Frontend Method References for `<feature_flag>`

The below method pattern is available in all frontend JavaScript files for `<feature_flag>` and must be removed completely:

- `this.currentAccount.hasTempFeature('<feature_flag>')` — returns a boolean indicating whether the `<feature_flag>` is enabled for the current account.

In addition, there may be **wrapper methods** for this `<feature_flag>` defined in frontend components.

### Frontend Wrapper Methods

A method is considered a **wrapper method** for a `<feature_flag>` if:
- Its body contains only a call to `this.currentAccount.hasTempFeature('<feature_flag>')` (computed property getter).
- It has no additional logic, conditions, or unrelated method calls.

**Example — wrapper (safe to remove completely):**
```javascript
get isCategoryHierarchyAllowed() {
  return this.currentAccount.hasTempFeature('itsm_category_hierarchy');
}
```

**Example — NOT a wrapper (keep method, remove only the flag check):**
```javascript
get showDisableEobBanner() {
  return this.currentAccount.isEmployeeOnboardingEnabled && this.currentAccount.hasTempFeature('esm_journeys_transition') && this.currentUser.hasAbility('admin_tasks');
}
```

### Frontend Cleanup Requirements

- When removing any method definition or variables ensure that all references to that are removed completely from the codebase before removing the method definition or variable.
- If a variable is assigned to `this.currentAccount.hasTempFeature('<feature_flag>')` or a wrapper method is found in a component file, **remove all references** to that variable within the same file.
- **Remove all references to `hasTempFeature('<feature_flag>')` calls** across the entire `frontend/` directory.
- Ensure all **wrapper methods** are completely removed.
- Clean up corresponding `.hbs` template files that reference removed methods.
- Do not attempt to refactor or improve code beyond what is necessary for the `<feature_flag>` cleanup.


### Template Cleanup (.hbs files)

- When any `<feature_flag>` related method, property, or helper is removed from an ember component, **remove all references** to it within the associated template files.
- Ensure that all references to `has-temp-feature <'feature_flag'>` helper are appropriately cleaned up in all `.hbs` files.
### Frontend Cleanup Strategy
1. **Search for all `hasTempFeature('<feature_flag>')`** calls across the `frontend/` directory
2. **Remove wrapper methods completely** - do not replace with boolean literals  
3. **Apply appropriate cleanup action** for each usage pattern
4. **Clean up all template references** in corresponding `.hbs` files
5. **Verify zero references remain** to both the flag and any removed wrapper methods


## 📝 Pull Request Format

Use the input `<FR_ID>` to construct the pull request title.
The title must follow this format exactly:
```
[<FR_ID>]: Cleanup ERM flag <feature_flag>
```

Where:
- `<FR_ID>` is a unique identifier provided in the prompt (e.g. `FR-1234`)
- `<feature_flag>` is the name of the ERM flag being removed

In the pull request description, at the very top include a table of the method definitions and variables removed in the backend, frontend and legacy javascript files.

This will help reviewers to quickly identify the references have been removed.


`<feature_flag>` cleanup validation steps:

The `<feature_flag>` cleanup task is considered **not complete** until **all** of the following are true:

- Verify all methods references to `<feature_flag>` are removed completely
    - If any reference to the **wrapper methods** or the `<feature_flag>` methods or variables that evaluate to boolean literal(true/false) remain in the codebase, trigger cleanup again untill all references are removed completely.
    - Verify that all references to `<feature_flag>` are removed completely from `config/erm.yml` and `config/erm/**.yml` and `config/temp_features.yml` configuration files.
    - Verify that all references to `<feature_flag>` are removed completely from Rspec test cases.
- Verify that a constant or a method definition or a variable is removed completely only after all references to that constant or method definition or variable is removed completely from the codebase.
- Ensure that all the formatting rules defined under **Formatting guidelines** are followed exactly, including preservation of method/class/module order.
- If the above checks fails then the task is considered incomplete and must be re‑run until all conditions are completely met.
