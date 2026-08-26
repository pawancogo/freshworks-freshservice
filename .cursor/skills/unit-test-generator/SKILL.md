---
name: unit-test-generator
description: Generate focused RSpec unit specs for Ruby code using ITILDesk conventions. Use when the user asks to write or update unit tests, when creating/editing files under /service, /service_objects, or files named *_service.rb and wants specs, or when the /write unit test command is invoked.
---

# Unit Test Generator (ITILDesk)

Generate isolated, fast unit specs that target **only new or changed logic**.

## When to apply

- The user asks to write or update unit tests.
- The user creates/edits files under `/service`, `/service_objects`, or files named `*_service.rb` and wants specs (e.g., "along with spec cases").
- The `/write unit test` command is invoked.

## Workflow

1. **Identify target file**
   - If the user specified a path, use it.
   - Else use the currently open file.
   - If unclear, ask which file to test.
2. **Base branch**
   - Default to `origin/prestaging` unless the user specifies another base.
3. **Diff for changed lines only**
   - `git diff <base_branch>..HEAD -- <file>`
4. **Extract core business logic**
   - Test data transformations and outcomes, not logging or implementation details.
5. **Write or update the spec**
   - If a spec already exists, **edit in place**:
     - Do **not** re-add headers (`# frozen_string_literal: true`) or duplicate `require` lines.
     - Add new examples/contexts for the changed logic, or adjust existing examples that would fail.
   - If no spec exists, create one under `unit/` (or component `unit/`) mirroring the source path.
   - Declare `type: :unit`.
   - Require the file under test directly (no full Rails stack unless needed).
6. **Run the spec**
   - `bundle exec rspec <spec_path> --tag type:unit`
7. **Optional full unit suite**
   - `bundle exec rake -f Rakefile.unit spec:unit`

## Required conventions

### Describe and type

```ruby
RSpec.describe Some::Service, type: :unit do
```

### Require the file under test

```ruby
require "#{ROOT}/lib/some/service"
```

### Subject naming

Use `subject(:name)` with snake_case based on the described class so specs read cleanly (e.g., `account_service.call`):

```ruby
subject(:some_service) { described_class.new(args) }
```

### Doubles for collaborators

```ruby
let(:entity) { instance_double(Helpdesk::Ticket, display_id: 123) }
let(:group) { double('Group', intelligent_assignment_enabled?: true) }
```

### Stub constants and externals

```ruby
before do
  stub_const('Ticket::IntelligentAssignWorker', class_double('Ticket::IntelligentAssignWorker'))
  allow(SomeService).to receive(:call).and_return(result)
end
```

### If Rails/ActiveRecord constants are referenced

Unit specs may run without Rails loaded. Stub only what is needed to load the file:

```ruby
before do
  stub_const('ActiveRecord::Base', Class.new)
  stub_const('Rails', double('Rails', logger: double(info: nil, error: nil)))
end
```

## Do NOT in unit specs

- No DB, Redis, HTTP, or real I/O.
- No `before_all` / `let_it_be`.
- No `allow_any_instance_of`.
- Do not test logging or debug statements.
- Do not write comprehensive tests for entire classes; focus only on new/changed code.

## Critical rules

1. Use `git diff <base_branch>..HEAD` to scope tests.
2. Test only business logic from new/changed lines.
3. Mock only methods that are actually called.
5. If a new/renamed unit spec maps to a container, update `spec/containers_with_specs.yml`.

## References

- `Rakefile.unit` for `rake spec:unit`
- `spec/containers_with_specs.yml` for `unit_spec_group`

