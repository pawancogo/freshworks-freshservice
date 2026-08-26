# ITILDesk Repository - GitHub Copilot Code Review Instructions

## 🎯 **Purpose**
Additional code review guidelines specific to ITILDesk beyond GitHub Copilot's default reviews.

---

## 🚨 **Critical ITILDesk-Specific Violations**

### **Security & Configuration**
- Hardcoded secrets, tokens, or credentials in code
- Production URLs or environment-specific URLs in source code
- API keys or passwords in YAML files
- Authentication bypasses or security workarounds

### **Framework & Architecture**
- **Rails**: Business logic in controllers (should use service objects in `app/services/`)
- **Ember**: Direct DOM manipulation (should use data binding/actions)
- **RSpec**: Missing repository patterns (use existing test data vs FactoryBot.create)
- **Karafka**: Business logic in consumers (should delegate to services)

### **ITILDesk Test Patterns**
- Missing `@account.make_current` in multi-tenant tests
- Missing helper inclusions (`AccountHelper`, `UsersHelper`, `setup :activate_authlogic`)
- Missing `create_test_account` helper usage
- Missing authentication setup (`log_in(@agent)` in before blocks)
- Improper Sidekiq testing modes (`fake!` vs `inline!`)
- Real API calls instead of mocking services
- Missing type metadata (`type: :model`, `type: :controller`)
- Hardcoded test data instead of repository patterns
- Missing `let_it_be` for expensive setup
- Using `should` syntax instead of `expect` syntax
- Missing `aggregate_failures` for multiple assertions

### **Performance & Caching**
- N+1 queries without `includes`/`preload`
- Missing Rails.cache for expensive operations
- Large frontend bundles without code splitting
- Missing background jobs for long-running operations
- Inefficient data processing without pagination/batching

### **Thread Safety (Sidekiq Multi-threaded Environment)**
- Shared global state or class variables that can be modified concurrently
- Non-thread-safe operations on shared resources (file systems, caches)
- Thread-unsafe third-party gems without proper synchronization
- Race conditions in database transactions without proper locking
- Concurrent modification of shared data structures outside worker scope

---

## 📝 **Comment Format**

Use this standard template for all code review comments:

```
🚨 **[ISSUE TYPE]**: [Brief Description]

**Problem**: [Detailed explanation of the issue]
**File**: `path/to/file.rb`
**Line(s)**: [Line numbers if applicable]

**Fix Required**:
```ruby
# ❌ Current approach
[current code showing the problem]

# ✅ ITILDesk pattern
[corrected code following ITILDesk conventions]
```

**Rationale**: [Why this violates ITILDesk guidelines and must be fixed]
```

---

## 🧪 **RSpec Code Review Guidelines**

### **Critical RSpec Violations**

#### **Test Data & Setup Patterns**
- Missing repository patterns (use existing test data vs `FactoryBot.create`)
- Missing `@account.make_current` in multi-tenant tests
- Missing helper inclusions (`AccountHelper`, `UsersHelper`, `setup :activate_authlogic`)
- Missing `create_test_account` helper usage
- Missing authentication setup (`log_in(@agent)` in before blocks)
- Hardcoded test data instead of repository patterns
- Missing `let_it_be` for expensive setup shared across examples

#### **Test Structure & Syntax**
- Using `should` syntax instead of `expect` syntax
- Missing `aggregate_failures` for multiple related assertions
- Missing type metadata (`type: :model`, `type: :controller`)
- Testing implementation details instead of business logic outcomes
- Real API calls instead of mocking external services

#### **Worker & Consumer Testing**
- Improper Sidekiq testing modes (`fake!` vs `inline!`)
- Missing `Karafka::Testing::RSpec::Helpers` for consumers
- Missing `Sidekiq::Worker.clear_all` in after blocks
- Missing thread safety considerations for worker tests

### **RSpec Best Practices**

#### **Repository Pattern (Preferred)**
```ruby
# ✅ Use existing test data
let(:user_record) { account.users.first }
let(:ticket_record) { account.tickets.first }

# ❌ Avoid creating new data when existing data available
let(:user) { FactoryBot.create(:user) }
```

#### **Authentication & Multi-Tenant Setup**
```ruby
# ✅ Required setup for ITILDesk tests
RSpec.describe SomeController, type: :controller do
  include AccountHelper, UsersHelper
  setup :activate_authlogic

  before(:each) do
    create_test_account
    @account.make_current
    log_in(@agent)
  end
end
```

#### **Proper Assertion Patterns**
```ruby
# ✅ Use expect syntax with aggregate_failures
it "processes user data correctly" do
  aggregate_failures do
    expect(user.name).to eq("John Doe")
    expect(user.email).to eq("john@example.com")
    expect(user.active?).to be true
  end
end

# ❌ Avoid should syntax
user.name.should eq("John Doe") # Don't use this
```

#### **Worker Testing Patterns**
```ruby
# ✅ Proper Sidekiq worker testing
RSpec.describe ProcessOrderWorker, type: :worker do
  after { Sidekiq::Worker.clear_all }

  it "enqueues job correctly" do
    Sidekiq::Testing.fake!
    expect { ProcessOrderWorker.perform_async(order.id) }
      .to change(ProcessOrderWorker.jobs, :size).by(1)
  end

  it "processes order correctly" do
    Sidekiq::Testing.inline!
    expect { ProcessOrderWorker.perform_async(order.id) }
      .to change { order.reload.status }.to("processed")
  end
end
```

---

## 🔧 **Key Principles**
- **Service objects** for business logic, not controllers
- **Repository patterns** for test data over hardcoded values  
- **Mock external services** - never real API calls
- **Include proper metadata** (`type: :model`, helpers)
- **Use containerized environment** (`fs-jarvis`) when possible
- **Multi-tenant awareness** - always call `@account.make_current`
- **Authentication setup** - use helper inclusions and proper setup
- **Thread safety** - avoid shared state modifications, use thread-safe patterns for concurrent operations

---

**🚨 CRITICAL**: Always include code snippets showing both current and fixed versions. Comments without code examples will be rejected.