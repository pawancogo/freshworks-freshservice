# Shadowing Global Built-in Helpers
**Symptom**: Integration specs crash with `undefined method 'foo' for nil:NilClass` on an object that should be seeded. The error trace points to a custom `let` block or a global `before(:each)` block being evaluated prematurely.

**Before:**
```ruby
::RSpec.describe 'Some Integration API', type: :request do
  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  
  # This shadows the built-in Rails request spec 'headers' method!
  let(:headers) do
    { 'Authorization' => admin_user.single_access_token }
  end
end
```

**After:**
```ruby
::RSpec.describe 'Some Integration API', type: :request do
  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  
  # Use a distinct name to avoid shadowing the built-in helper
  let(:api_headers) do
    { 'Authorization' => admin_user.single_access_token }
  end
  
  it 'does something' do
    post '/api/v2/endpoint', headers: api_headers
  end
end
```

**Why**: The `integration_spec_helper.rb` might have a `config.before(:each)` block that interacts with the built-in `headers` method *before* `load_account` and DB seeding have happened. The custom `let(:headers)` overrides it, causing it to trigger the DB lookup for `admin_user` prematurely, which returns `nil` and causes a crash.

---
