# Anti-Pattern: Mocking ActiveRecord Relations (`and_wrap_original` / `define_singleton_method`)

## Description
This anti-pattern occurs when attempting to force an unordered database query (like `Account.current.agents.first`) to return a specific record by intercepting the ActiveRecord relation and redefining its methods (e.g., using `and_wrap_original` combined with `define_singleton_method`).

**Status:** STRICTLY PROHIBITED. Do not use this approach to fix flaky tests.

## Why This is Bad
1. **Breaks Chainability:** ActiveRecord relations are meant to be chainable. Overriding core methods like `.first` or `.last` on a specific relation can cause cascading failures if the application code or another test in the same file attempts to chain additional scopes (e.g., `relation.where(...).first`).
2. **Hides Test Intent:** It obfuscates what is actually happening. A developer reading `Account.current.agents.first` expects standard database behavior, not a secretly injected `joins` and `order` clause.
3. **Masks Brittle Assertions:** This hack is usually employed to force the database to match a poorly written test assertion (e.g., hardcoding an expected array index like `[0]`). Tests should assert against explicit IDs, not implicit sorting orders.

## The Anti-Pattern (DO NOT DO THIS)
Do not use `and_wrap_original` to intercept relations and redefine their methods to force a sort order:

```ruby
# ❌ BAD: Hacking the relation to force a specific sort order
before(:each) do
  acct = Account.current
  allow(acct).to receive(:agents).and_wrap_original do |m, *args|
    relation = m.call(*args)
    relation.define_singleton_method(:first) do
      acct.all_agents.joins(:user).order('users.name', 'users.string_uc02').first
    end
    relation
  end
end
```

## The Correct Approach
If a test is failing because the mocked database record does not match the order returned by the API or controller, **fix the assertion or explicit query in the test block.**

### Solution 1: Assert against explicit IDs instead of array indexes (Preferred)
Do not assert against `parsed_response['agents'][0]`. Instead, grab any agent, mock the service, and find that agent by ID in the JSON response.

```ruby
# ✅ GOOD: Make the assertion independent of sorting order
it 'returns the agent data' do
  agent = Account.current.agents.first 
  
  # ... mock services for `agent.user_id` ...
  
  get :index
  
  # Find the agent by ID instead of relying on index [0]
  response_agent = parsed_response['agents'].find { |a| a['user_id'] == agent.user_id }
  expect(response_agent['skill_count']).to eq(4)
end
```

### Solution 2: Explicitly query the sorted record in the test
If the test *must* assert against index `[0]`, explicitly fetch the correctly sorted record in the test setup rather than hiding it in a mock.

```ruby
# ✅ GOOD: Explicitly query what the controller will return first
it 'returns the sorted agent at index 0' do
  # Write the explicit query to get the exact agent the controller will put first
  first_sorted_agent = Account.current.all_agents.joins(:user).order('users.name', 'users.string_uc02').first
  
  # ... mock services for `first_sorted_agent.user_id` ...
  
  get :index
  
  expect(parsed_response['agents'][0]['skill_count']).to be_present
end
```

## Agent Instruction
If you detect a test failing due to a sorting mismatch between Faker/DB records and an API response, you MUST use Solution 1 or Solution 2. You MUST NOT use `and_wrap_original` on ActiveRecord relation methods.
```
