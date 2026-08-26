# WebMock Stubs Missing in `before_all` (Order-Dependent Contexts)
**Symptom**: A spec fails with `WebMock::NetConnectNotAllowedError` when run in a specific random order or defined order, but passes when run in isolation or first. The error points to an HTTP request made inside a `before_all` block (often triggered by factory creation like `create_workspaces`) or to a spec that installs required stubs only once and assumes they stay present for later examples.

**Before:**
```ruby
context 'when agent license type update' do
  before_all do
    @previous_workspace = Workspace.current
    @agent_workspace = create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it])
  end
  # ...
end
```

**After:**
```ruby
context 'when agent license type update' do
  before_all do
    stub_fake_services # Explicitly call the stubbing helper
    @previous_workspace = Workspace.current
    @agent_workspace = create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:it])
  end
  # ...
end
```

**Why**: The project configures WebMock stubs globally using `config.before(:context)` in `spec/support/webmock_helper.rb`. However, the `webmock/rspec` library automatically registers an `after(:each)` hook that calls `WebMock.reset!`, clearing all stubs after every single example. 
If a `context` block with a `before_all` runs *first*, the `before_all` runs immediately after `config.before(:context)`, so the stubs are present. But if it runs *after* other examples, those examples' `after(:each)` hooks have already wiped out the WebMock stubs. Since `config.before(:context)` doesn't run again for nested contexts, the `before_all` block executes without the necessary stubs, causing the HTTP request to fail. Explicitly calling the stubbing helper inside the `before_all` block ensures the stubs are present regardless of execution order.

### Variant: FreshID or service-specific fake endpoints

**Before:**
```ruby
before_all do
  stub_request(:any, /staging-sidekiq-payload-us\.s3\.amazonaws\.com/).to_return(status: 200, body: '')
  @account = create_test_account('freshid', account_name, freshid_v2_account: true)
end
```

**After:**
```ruby
before do
  stub_request(:any, /staging-sidekiq-payload-us\.s3\.amazonaws\.com/).to_return(status: 200, body: '')
  stub_request(:any, /freshidtest.local.dev/).to_rack(FakeFreshid)
end
```

**Why**: Some specs need non-global fake endpoints such as `freshidtest.local.dev`. Installing those stubs only during `before_all` or initial setup makes the file sensitive to earlier examples that reset WebMock. Reinstall the required service stubs in `before(:each)` so every example declares the HTTP surface it depends on.

---
