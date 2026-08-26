# RSpec Testing Guidelines for ITILDesk Rails API - Enhanced for Business Logic Coverage

## Overview
This guide prioritizes generating **high-quality, efficient unit tests** focusing on **business logic** with **100% line and branch coverage**. Tests should be **High Importance only** with clear classification into **Happy Scenarios** and **Edge Cases**.

**Target Environment**: Rails 6.1.7.8, Ruby 3.4.2, RSpec 3.13, Rspec Rails 6.1

## CRITICAL: Branch-Focused Testing Rules (MUST FOLLOW FIRST)

### 🎯 Golden Rule: Test ONLY New/Changed Code
**NEVER generate comprehensive specs for entire classes.** Always start with:

```bash
# Step 1: Check what actually changed
git diff prestaging..HEAD --name-only | grep '\.rb$'
git diff HEAD~1 lib/path/to/changed_file.rb

### Step 2: Extract the Core Business Logic
**Ask: What does the new code do?**

Example new method:
```ruby
def add_two_numbers(a, b)
  Rails.logger.info("debug stuff")  # ← Implementation detail  
  c = a + b # ← CORE LOGIC
end
```

### Step 3: Write only Focused Test on Core Logic 

### The Simple Framework:
1. **Identify**: What data transformation does the new code do?
2. **Setup**: Create minimal test data with factories
3. **Mock**: Only mock methods that are actually called
4. **Assert**: Test the one thing that changed
5. **Keep Simple**: Don't test implementation details

## Test Generation Priorities

### 1. Business Logic Coverage (High Priority)
Focus on testing core business functionality:
- **Service objects** (data processing, business rules)
- **Model validations and callbacks** (data integrity)
- **Authorization and permission logic** (security)
- **API endpoints** (integration points)
- **Critical workflows** (user journeys)

### 2. API Integration Testing (Mandatory)
All API endpoints must have integration specs:
- **Happy path scenarios** (successful requests)
- **Error handling** (4xx, 5xx responses)
- **Authentication/authorization** (access control)
- **Input validation** (malformed data)
- **External service integration** (with mocking)

### 3. Test Classification (Required)
Every test must be classified as:
- **Happy Scenarios**: Expected behavior with valid inputs
- **Edge Cases**: Boundary conditions, error states, exceptional flows

## Test File Naming
- Spec files should end with `_spec.rb`
- Name should reflect the tested component: `user_spec.rb` for `User` model
- Follow component structure: `components/communication/spec/app/models/communication/communication_channel_spec.rb`

## Basic RSpec Structure

### Standard Structure (New Specs)
```ruby
# frozen_string_literal: true

require 'rails_helper'

RSpec.describe User, type: :model do
  # Use let for setting up test data
  let(:user) { create(:user) }  # Using FactoryBot when available or create a FactoryBot for new models

# Repository pattern: Use existing test data setup
  let(:object_record) { account.tickets.first }
  let(:sender) { account.technicians.active(true).first }

  # Use context to group related tests
  context 'validations' do
    it 'is valid with valid attributes' do
      expect(user).to be_valid
    end
  end
end
```

## Best Practices for New Specs
1. Use descriptive contexts and examples
2. Follow the Four-Phase Test pattern: Setup, Exercise, Verify, Teardown
3. Use `let_it_be` for creating objects which needs to be references in multiple spec examples instead of using instance variables. `let_it_be` is better than `let` and `let!` from rspec as it creates the object only once and re-finds it subsequently. 
4. Prefer existing test data patterns over new factories when possible.
5. Keep specs isolated and independent 
6. Always prefer `before_all` instead of `before(:all)` from rspec. `before_all` from test-prof ensures that the data created in the `before_all` block is rolled back once the block completes execution. For `before(:all)` from rspec we will have to manually cleanup using the `after(:all)` block. Using `before_all` helps us prevent data leakage between specs.  
6. Use shared examples for common behavior
7. Write focused, single-responsibility tests
8. External web requests must be MOCKED
9. No need to write cases asserting Loggers. Covering Business logic should do.
10. **NEW SPECS MUST include test classification comments**
11. **COVER SPECS that covers functionality for the newly added or updated lines in the code**

## Test Data Management

### Repository Pattern (Preferred for ITILDesk)
```ruby
# Use existing test data from global setup
let(:object_record) { account.tickets.first }
let(:sender) { account.users.first }
let(:communication) { create_communication(account, object_id: object.display_id) }

# Use helper methods for test data creation
let(:params) { communication_params(object_record, sender) }
```

### FactoryBot Pattern (When Available or create FactoryBot for newly created models)
```ruby
# Using FactoryBot
FactoryBot.define do
  factory :user do
    email { Faker::Internet.email }
    password { 'password123' }

    # Define traits for variations
    trait :admin do
      admin { true }
    end
  end
end
```

## Running Specs
Specs should be run. Only the new/modified spec lines should be run

```bash
# Run all specs
bundle exec rspec

# Run specific spec file
bundle exec rspec spec/models/user_spec.rb

# Run specific line
bundle exec rspec spec/models/user_spec.rb:10

# Run with documentation format
bundle exec rspec --format documentation
```

## Repository-Specific Setup Patterns

### Helper Inclusions (Component Specs)
```ruby
RSpec.describe Communication::CommunicationChannel, type: :model do
  include CommunicationHelper
  include CommunicationChannelHelper
  include RolesHelper
  include UsersHelper
  # Include relevant helpers for the component being tested
end
```

### Authentication Setup (Controller Specs)
```ruby
before do
  @primary_workspace = Workspace.primary_workspace.make_current
  test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[manage_tickets])
  ws_info = {
    workspace_info: [
      { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [@group.id], roles: [{ role_id: test_role.id, role_type: 2 }] }
    ]
  }
  agent = add_test_esm_agent(@account, ws_info)
  log_in(agent)
  @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')
end
```
### Global Test Data Access
```ruby
# Available in all specs from global setup
@account          # Test account
@agent           # Admin agent
@group           # Test group
@primary_workspace # Primary workspace
```

## Sidekiq Jobs Testing Best Practices

### CRITICAL RULE: Use Proper Sidekiq Testing Modes
Always use appropriate Sidekiq testing modes and NEVER disable the test harness.

### Sidekiq Testing Modes

#### 1. Fake Mode (Default for Testing Queue/Job Size)
```ruby
# Use when testing job enqueuing behavior, queue sizes, and job arguments
Sidekiq::Testing.fake!

RSpec.describe EmailNotificationWorker do
  before { Sidekiq::Testing.fake! }
  after { Sidekiq::Worker.clear_all }

  describe '#perform_async' do
    # Classification: Happy Scenario
    # Business Logic: Job enqueuing verification
    # Impact: Background job system
    it 'enqueues email notification job' do
      expect {
        EmailNotificationWorker.perform_async(user_id: 123, template: 'welcome')
      }.to change(EmailNotificationWorker.jobs, :size).by(1)

      job = EmailNotificationWorker.jobs.last
      expect(job['args']).to eq([{ 'user_id' => 123, 'template' => 'welcome' }])
      expect(job['queue']).to eq('default')
    end

    # Classification: Happy Scenario
    # Business Logic: Job scheduling verification
    # Impact: Delayed job execution
    it 'schedules job for future execution' do
      freeze_time do
        EmailNotificationWorker.perform_in(1.hour, user_id: 123)
        
        job = EmailNotificationWorker.jobs.last
        expect(job['at']).to eq(1.hour.from_now.to_f)
      end
    end
  end
end
```

#### 2. Inline Mode (For Testing Job Execution)
```ruby
# Use when testing actual job execution and side effects
Sidekiq::Testing.inline!

RSpec.describe Communication::EmailCommunicationDeliveryWorker do
  before { Sidekiq::Testing.inline! }

  let(:communication) { create_communication(account) }
  let(:worker) { described_class.new }

  describe '#perform' do
    # Classification: Happy Scenario
    # Business Logic: Email delivery processing
    # Impact: Core communication functionality
    it 'processes email delivery successfully' do
      allow(Communication::Channels::Email::EmailDeliveryService).to receive(:new).and_return(
        double(call: double(success?: true))
      )
      
      # Job executes immediately in inline mode
      expect { worker.perform(communication.id) }.not_to raise_error
    end

    # Classification: Edge Case
    # Business Logic: Error handling in job execution
    # Impact: Job reliability
    it 'handles processing errors gracefully' do
      allow(Communication::Channels::Email::EmailDeliveryService).to receive(:new)
        .and_raise(StandardError, 'Email service unavailable')
      
      expect { worker.perform(communication.id) }.not_to raise_error
      # Verify error was logged or handled appropriately
    end
  end
end
```

### Job Selection and Verification Methods

#### 1. Selecting Jobs by Queue
```ruby
RSpec.describe NotificationSystem do
  before { Sidekiq::Testing.fake! }
  after { Sidekiq::Worker.clear_all }

  describe 'priority notifications' do
    # Classification: Happy Scenario
    # Business Logic: Queue prioritization
    # Impact: Job processing order
    it 'enqueues high priority notifications to priority queue' do
      NotificationSystem.send_urgent_alert(user_id: 123)
      
      priority_jobs = Sidekiq::Queues.jobs_by_queue['high_priority']
      expect(priority_jobs.size).to eq(1)
      expect(priority_jobs.first['class']).to eq('UrgentAlertWorker')
    end
  end
end
```

#### 2. Selecting Jobs by Worker Class
```ruby
RSpec.describe BulkEmailService do
  before { Sidekiq::Testing.fake! }
  after { Sidekiq::Worker.clear_all }

  describe '#send_bulk_emails' do
    # Classification: Happy Scenario
    # Business Logic: Bulk job processing
    # Impact: Mass email delivery
    it 'enqueues individual email jobs for each recipient' do
      recipients = [123, 456, 789]
      BulkEmailService.new(recipients).send_bulk_emails
      
      # Method 1: Using Sidekiq::Queues
      email_jobs = Sidekiq::Queues.jobs_by_worker['EmailWorker']
      expect(email_jobs.size).to eq(3)
      
      # Method 2: Using worker class directly
      expect(EmailWorker.jobs.size).to eq(3)
      
      # Verify all recipients are covered
      user_ids = EmailWorker.jobs.map { |job| job['args'].first }
      expect(user_ids).to match_array(recipients)
    end
  end
end
```
### Testing Job Retry and Error Handling

#### 1. Retry Logic Testing
```ruby
RSpec.describe PaymentProcessingWorker do
  include ActiveJob::TestHelper

  before { Sidekiq::Testing.inline! }

  describe 'retry behavior' do
    # Classification: Edge Case
    # Business Logic: Job retry mechanism
    # Impact: Payment reliability
    it 'retries failed payment processing jobs' do
      allow(PaymentGateway).to receive(:process_payment)
        .and_raise(PaymentGateway::TemporaryError)
        .twice
        .then.return(double(success?: true))

      expect { PaymentProcessingWorker.perform_async(payment_id: 123) }
        .not_to raise_error
      
      # In real scenario, job would be retried automatically
      # Test the retry count configuration
      expect(PaymentProcessingWorker.get_sidekiq_options['retry']).to eq(5)
    end
  end
end
```

#### 2. Dead Job Handling
```ruby
RSpec.describe CriticalDataWorker do
  before { Sidekiq::Testing.fake! }
  after { Sidekiq::Worker.clear_all }

  describe 'failure handling' do
    # Classification: Edge Case
    # Business Logic: Critical failure handling
    # Impact: Data integrity
    it 'moves to dead queue after max retries' do
      # Test dead job configuration
      expect(CriticalDataWorker.get_sidekiq_options['dead']).to eq(false)
      expect(CriticalDataWorker.get_sidekiq_options['retry']).to eq(10)
    end
  end
end
```
### Critical Rules for Sidekiq Testing

1. **MUST** use `Sidekiq::Testing.fake!` for testing job enqueuing and queue behavior
2. **MUST** use `Sidekiq::Testing.inline!` for testing job execution and side effects
3. **MUST** verify job arguments, queue names, and scheduling times
4. **MUST** test retry behavior and error handling
5. **MUST** test job dependencies and workflow sequences
6. **MUST** use appropriate job selection methods (`jobs_by_queue`, `jobs_by_worker`, `WorkerClass.jobs`)
7. **MUST NOT** use `Sidekiq::Testing.disable!` as it enqueues jobs in Redis
8. **MUST** test both happy path and error scenarios for job execution
9. **MUST** verify job configuration (retry count, queue name, dead job handling)
10. **MUST** mock external dependencies when testing inline job execution

## Mocking and Stubbing

### Repository Patterns (Commonly Used)
```ruby
# Allow any instance pattern (heavily used in repository)
allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)

# Cloud/Storage mocking
allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
allow(CloudAdapter::Storage).to receive(:read).and_return('{"msg":"This is a test message"}')

# Account features
allow_any_instance_of(Account).to receive(:zoom_integration?).and_return(true)
```

### Best Practice Patterns (For New Specs)
```ruby
# Using instance_double (preferred for new specs)
let(:service) { instance_double(PaymentService) }
let(:api_response) { instance_double('HTTParty::Response', body: response_body) }

# Stubbing methods
before do
  allow(service).to receive(:process).and_return(true)
  allow(described_class).to receive(:patch_request).and_return(api_response)
end

# Expecting calls
expect(service).to have_received(:process).with(user)
```

### CRITICAL RULE: All External HTTP Requests Must Be Stubbed
Every external network call must be stubbed using WebMock to prevent real HTTP requests during testing.

### Setup Requirements
```ruby
# In spec_helper.rb or rails_helper.rb
require 'webmock/rspec'

# Disable real HTTP connections
WebMock.disable_net_connect!(allow_localhost: true)
```

### Common Stubbing Patterns

#### 1. Formserv API Requests Examples
```ruby
# Stub Formserv PUT requests - Error Response
stub_request(:put, /#{FORMSERV_CONFIG["formserv_url"]}/)
  .to_return(
    status: 400,
    body: {
      "status": 400,
      "code": 1015,
      "message": "Multiple Fields with same attribute cannot be created",
      "link": "",
      "developerMessage": "attribute 'name' : 'cf_duplicatefield' already exists"
    }.to_json,
    headers: { 'Content-Type' => 'application/json' }
  )

# Stub# Formserv PUT requests - Success Response
stub_request(:put, /#{FORMSERV_CONFIG["formserv_url"]}/)
  .to_return(
    status: 200,
    body: {
      "status": 200,
      "data": {
        "field_id": "12345",
        "name": "cf_custom_field",
        "type": "text"
      }
    }.to_json,
    headers: { 'Content-Type' => 'application/json' }
  )
```

#### 2. Freshservice API Requests
```ruby
# Stub Freshservice API calls
stub_request(:get, /#{FRESHSERVICE_CONFIG["api_url"]}\/api\/v2\/tickets/)
  .with(headers: { 'Authorization' => /Bearer .+/ })
  .to_return(
    status: 200,
    body: {
      "tickets": [
        {
          "id": 1,
          "subject": "Test Ticket",
          "status": "Open"
        }
      ]
    }.to_json
  )

# Stub Freshservice webhook calls
stub_request(:post, /webhook\.freshservice\.com/)
  .to_return(status: 200, body: '{"success": true}')
```

#### 3. External Integration APIs
```ruby
# Stub Slack API requests
stub_request(:post, "https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXXXXXXXXXXXXXX")
  .to_return(status: 200, body: "ok")

# Stub Zoom API requests
stub_request(:post, /api\.zoom\.us\/v2\/meetings/)
  .with(headers: { 'Authorization' => /Bearer .+/ })
  .to_return(
    status: 201,
    body: {
      "id": 123456789,
      "host_id": "abcdef123456",
      "topic": "Test Meeting",
      "join_url": "https://zoom.us/j/123456789"
    }.to_json
  )

# Stub Microsoft Teams API
stub_request(:post, /graph\.microsoft\.com\/v1\.0\/teams/)
  .to_return(
    status: 201,
    body: {
      "id": "team-id-123",
      "displayName": "Test Team"
    }.to_json
  )
```

#### 4. Cloud Storage and CDN Requests
```ruby
# Stub AWS S3 requests
stub_request(:put, /s3\.amazonaws\.com/)
  .to_return(status: 200, body: "")

stub_request(:get, /s3\.amazonaws\.com/)
  .to_return(
    status: 200,
    body: "file content",
    headers: { 'Content-Type' => 'application/octet-stream' }
  )

# Stub CloudFront requests
stub_request(:get, /cloudfront\.net/)
  .to_return(status: 200, body: "cached content")

# Stub Google Cloud Storage
stub_request(:post, /storage\.googleapis\.com/)
  .to_return(status: 200, body: '{"name": "uploaded-file.txt"}')
```

#### 5. Authentication and SSO Requests
```ruby
# Stub SAML SSO requests
stub_request(:post, /sso\.company\.com\/saml\/login/)
  .to_return(
    status: 200,
    body: '<samlp:Response>...</samlp:Response>',
    headers: { 'Content-Type' => 'text/xml' }
  )

# Stub OAuth requests
stub_request(:post, /oauth\.provider\.com\/token/)
  .to_return(
    status: 200,
    body: {
      "access_token": "abc123",
      "token_type": "Bearer",
      "expires_in": 3600
    }.to_json
  )
```

### Advanced Stubbing Patterns

#### 1. Dynamic Response Based on Request
```ruby
# Stub with request matching and dynamic responses
stub_request(:post, /#{FORMSERV_CONFIG["formserv_url"]}\/fields/)
  .with(body: hash_including(name: "duplicate_field"))
  .to_return(
    status: 400,
    body: {
      "status": 400,
      "code": 1015,
      "message": "Field name already exists"
    }.to_json
  )

stub_request(:post, /#{FORMSERV_CONFIG["formserv_url"]}\/fields/)
  .with(body: hash_including(name: "valid_field"))
  .to_return(
    status: 201,
    body: {
      "field": {
        "id": "12345",
        "name": "valid_field"
      }
    }.to_json
  )
```

#### 2. Request Header Validation
```ruby
# Stub with header requirements
stub_request(:get, /api\.service\.com/)
  .with(headers: {
    'Authorization' => /Bearer .+/,
    'X-API-Key' => 'expected-api-key',
    'Content-Type' => 'application/json'
  })
  .to_return(status: 200, body: '{"success": true}')

# Stub for requests missing required headers
stub_request(:get, /api\.service\.com/)
  .with(headers: { 'Authorization' => nil })
  .to_return(status: 401, body: '{"error": "Unauthorized"}')
```

#### 3. Timeout and Network Error Simulation
```ruby
# Simulate timeout
stub_request(:get, /slow\.api\.com/)
  .to_timeout

# Simulate network error
stub_request(:post, /unreliable\.api\.com/)
  .to_raise(Faraday::ConnectionFailed)

# Simulate server error
stub_request(:put, /error\.api\.com/)
  .to_return(status: 500, body: '{"error": "Internal Server Error"}')
```

### WebMock Verification and Debugging

#### 1. Request Verification
```ruby
# Verify specific requests were made
expect(WebMock).to have_requested(:post, /#{FORMSERV_CONFIG["formserv_url"]}\/fields/)
  .with(body: hash_including(name: 'cf_test_field'))
  .once

# Verify request count
expect(WebMock).to have_requested(:get, /api\.service\.com/)
  .times(3)

# Verify no unwanted requests
expect(WebMock).not_to have_requested(:delete, /sensitive\.api\.com/)
```

#### 2. Request History Inspection
```ruby
# Access request history for debugging
after do
  # Print all requests made during test (for debugging)
  WebMock.requests_executed.each do |request|
    puts "#{request.method.upcase} #{request.uri} - #{request.body}"
  end
end
```

### Critical Rules for External Network Stubbing

1. **MUST** stub ALL external HTTP requests using WebMock
2. **MUST** include both success and error response scenarios
3. **MUST** verify external requests are made with correct parameters
4. **MUST** simulate network failures and timeouts for resilience testing
5. **MUST** stub requests for all HTTP methods (GET, POST, PUT, DELETE, PATCH)
6. **MUST** include proper Content-Type headers in stubs
7. **MUST** use realistic response bodies that match actual API responses
8. **MUST** test authentication failures and authorization errors
9. **MUST** stub requests with request body validation where applicable
10. **MUST** clean up WebMock state between tests to prevent interference
11. **MUST** Do not use WebMock.allow_net_connect!

## Common Matchers

### Repository-Specific Matchers
- HTTP Status: `expect(response).to have_http_status(:created)`
- JSON Response: `expect(parsed_response['communications']['subject']).to eq(params[:subject])`
- Record Changes: `expect { action }.to change(Communication::CommunicationMessage, :count).by(1)`
- Shoulda Matchers: `it { is_expected.to belong_to(:account) }`
- Enum Validation: `expect(described_class.new).to define_enum_for(:channel_type).with_values(email: 1, zoom: 2)`

### Standard Matchers
- Equality: `expect(actual).to eq(expected)`
- Truthiness: `expect(actual).to be_truthy` / `expect(actual).to be_falsey`
- Presence: `expect(actual).to be_present`
- Errors: `expect { action }.to raise_error(ErrorClass)`
- Change: `expect { action }.to change { object.value }.from(old).to(new)`
- Errors Object: `expect(response.item.errors).to be_of_kind(:sender_id, :datatype_mismatch)`

## Required Steps for New Spec Generation (MUST Follow in Order)

### 1. FIRST: Analyze Only What Changed (CRITICAL)
```bash
# Check what files changed in this branch
git diff prestaging..HEAD --name-only | grep '\.rb$'

# For each changed file, see EXACTLY what lines changed
git diff HEAD~1 lib/path/to/file.rb

# ONLY generate specs for NEW/CHANGED functionality
# DO NOT write comprehensive specs for entire classes
```

### 2. Generate Targeted Coverage
```bash
# Get files changed compared to prestaging branch (if needed)
git diff prestaging..HEAD --name-only | grep '\.rb$' > changed_files.txt

# Run coverage analysis for changed files
COVERAGE=true bundle exec rspec $(cat changed_files.txt | sed 's/^/spec\//' | sed 's/\.rb$/\_spec.rb/' | xargs ls 2>/dev/null) --format documentation
```

### 3. Run Only the New Specs generated (new/modified lines in the spec)

#### ❌ PROBLEM: Interactive Sessions Cause Halting
```bash
# DON'T DO THIS - Opens interactive session and halt
fs-jarvis container-bash --rails
bundle exec rspec spec/path/to/new_spec.rb  # This never runs!
```

#### ✅ SOLUTION: Use Non-Interactive Commands
```bash
# Run spec file
bundle exec rspec spec/path/to/new_spec.rb --format documentation

# With coverage
COVERAGE=true bundle exec rspec spec/path/to/new_spec.rb --format documentation

# Specific line
bundle exec rspec spec/path/to/new_spec.rb:20 --format documentation

# Specific lines of tests
bundle exec rspec spec/path/to/new_spec.rb:20-45 --format documentation
```

### 4. Handle Failed Specs
For each failed spec:
1. Rerun in Podman container with debug output
2. Classify as either:
   - **Spec Issue**: Fix and rerun at least 5 times until consistently passing
   - **Genuine Bug**: Mark as failed, create ticket, add TODO comment

### 5. Verify Branch Coverage
Check 100% line and branch coverage for all changed files between prestaging..HEAD. Read the SimpleCov coverage data from coverage/ folder and ensure 100% line and branch coverage requirement is met.

## Test Classification Requirements (NEW SPECS ONLY)

**IMPORTANT**: Test classifications are required for NEW specs only. Existing specs in the repository do not have these comments, and that's acceptable for existing code.

### Required Comment Structure for NEW Specs
EVERY NEW spec MUST have these classification comments:
```ruby
# Classification: [High Importance|Low Importance|Invalid]
# Type: [Happy Path|Edge Case|N/A]
# Scenario: [Brief description]
# Impact: [Business impact]
```

### Classification Guidelines

#### High Importance Criteria
- Core business functionality (CRUD operations, API endpoints)
- Security-related features (authentication, authorization)
- Data integrity and validation
- Payment or billing operations
- Critical workflow steps

#### Low Importance Criteria
- UI/UX features (themes, preferences)
- Logging and monitoring
- Configuration settings
- Helper methods
- Formatting and display logic

#### Invalid Criteria
- Framework internals (Rails, gem internals)
- Third-party library behavior
- Database engine specifics
- Browser-specific behavior

### Examples of Properly Classified NEW Specs

#### High Importance Example
```ruby
RSpec.describe Communication::CommunicationCreateService do
  # Classification: High Importance
  # Type: Happy Path
  # Scenario: Creating communication record
  # Impact: Core business functionality
  it 'creates communication successfully' do
    response = described_class.new(params: params).call
    expect(response.success).to be_truthy
  end

  # Classification: High Importance
  # Type: Edge Case
  # Scenario: Invalid sender ID provided
  # Impact: Data validation and error handling
  it 'handles invalid sender gracefully' do
    params[:sender_id] = 'invalid-type'
    response = described_class.new(params: params).call
    expect(response.success).to be_falsey
  end
end
```

#### Low Importance Example
```ruby
# Classification: Low Importance
# Type: Happy Path
# Scenario: Worker queue configuration
# Impact: Job processing setup
it 'uses correct queue' do
  expect(described_class.get_sidekiq_options['queue']).to eq(:communication)
end
```

#### Invalid Example
```ruby
# Classification: Invalid
# Type: N/A
# Scenario: Rails internal validation
# Impact: None - Framework internal
# REASON FOR INVALIDITY: Framework implementation detail
xit 'should not test rails internals' do
  # Invalid test - do not implement
end
```

### Handling Failed Specs

#### Genuine Bug Example
```ruby
# Classification: High Importance
# Type: Edge Case
# Scenario: Decimal amount handling in billing
# Impact: Financial accuracy
# Status: FAILED - Genuine Bug
# TODO: Bug - Incorrect decimal rounding in payment processor
xit 'handles decimal amounts correctly' do
  payment = create(:payment, amount: 10.99)
  expect(PaymentProcessor.new(payment).process).to be_successful
end
```

#### Fixed Spec Issue Example
```ruby
# Classification: High Importance  
# Type: Happy Path
# Scenario: User authentication
# Impact: Security
# Status: Fixed - Was spec setup issue
it 'authenticates valid user' do
  user = create(:user, :with_valid_credentials)
  expect(AuthService.new(user).authenticate).to be_successful
end
```

## Final Review Checklist for New Specs
Before submitting, verify:

1. **Test Execution** ✓
   - [ ] All new tests added run successfully
   - [ ] All new specs either pass or are marked as failed bugs with TODO comments
   - [ ] No flaky tests (run at least 5 times if previously failed)

2. **Coverage Requirements** ✓
   - [ ] 100% line coverage for branch diff (prestaging..HEAD)
   - [ ] 100% branch coverage for branch diff (prestaging..HEAD)
   - [ ] Coverage report generated and verified

3. **Classification** ✓ (NEW SPECS ONLY)
   - [ ] Every NEW spec has required classification comments
   - [ ] All edge cases identified and properly classified
   - [ ] No unclassified new specs exist
   - [ ] Existing specs without classification are acceptable

4. **Repository Standards** ✓
   - [ ] Proper helper includes for component being tested
   - [ ] External services properly mocked
   - [ ] Authentication setup follows repository patterns
   - [ ] Follows repository file structure and naming conventions

5. **Bug Documentation** ✓
   - [ ] Failed specs due to genuine bugs have TODO comments
   - [ ] Tickets created for genuine bugs found during testing
   - [ ] Spec issues fixed and verified stable

## Critical Rules for ITILDesk Spec Generation

### The Focused Approach Rules:
1. **MUST** use `git diff HEAD~1` to see EXACTLY what lines changed
2. **MUST** identify the core business logic in new code
3. **MUST** write only focused tests that covers business logic
4. **MUST** use simple factory setup (create(:model)) with minimal data
5. **MUST** mock only methods that are actually called by new code
6. **MUST** test the actual behavior, not implementation details
7. **MUST** test data transformations, not logging or debug statements
8. **MUST** ensure any newly added or renamed spec file is appropriately updated in `spec/containers_with_specs.yml`. 
`spec/containers_with_specs.yml` contains glob patterns and actual file paths that map which specs run in which container.


### Traditional Rules (Still Apply):
8. **MUST** achieve 100% line and branch coverage for branch diff (new code only)
9. **MUST** use repository-specific authentication and setup patterns for complex specs
10. **MUST** include test classification comments for ALL new specs
11. **MUST** run new specs for final verification
12. **MUST** prioritize test quality over quantity - focus on critical business logic
13. **MUST** follow existing repository patterns for consistency
14. **MUST** document genuine bugs with TODO comments and create tickets
15. **MUST** verify specs pass consistently (run multiple times if needed)

### What NOT to Do:
- ❌ Don't write comprehensive specs for entire classes
- ❌ Don't test Rails.logger calls, debug statements, or implementation details
- ❌ Don't create complex test setup when simple factories work
- ❌ Don't stub internal Rails methods (ActiveRecord, etc.)
- ❌ Don't write integration tests when unit tests are sufficient
- ❌ Don't halt after opening container - ALWAYS complete the full cycle: generate → run → verify

## Coverage Gap Analysis Command
```bash
# Generate coverage for current branch vs prestaging
git diff prestaging..HEAD --name-only | grep '\.rb$' | grep -v _spec.rb > source_files.txt

# Check which files have missing spec coverage
while read file; do
  spec_file=$(echo "$file" | sed 's|^app/|spec/|' | sed 's|^lib/|spec/lib/|' | sed 's|^components/\([^/]*\)/app/|components/\1/spec/app/|' | sed 's/\.rb$/_spec.rb/')
  if [ ! -f "$spec_file" ]; then
    echo "MISSING SPEC: $file -> $spec_file"
  fi
done < source_files.txt
```

This enhanced guide ensures optimal, efficient test generation focusing on business logic with clear Happy Scenario and Edge Case classification while maintaining 100% coverage for critical functionality.
# RSpec Testing Guidelines for ITILDesk Rails API - Enhanced for Business Logic Coverage

## Overview
This guide prioritizes generating **high-quality, efficient unit tests** focusing on **business logic** with **100% line and branch coverage**. Tests should be **High Importance only** with clear classification into **Happy Scenarios** and **Edge Cases**.

**Target Environment**: Rails 6.1.7.8, Ruby 3.4.2, RSpec 3.13, Rspec Rails 6.1

## CRITICAL: Branch-Focused Testing Rules (MUST FOLLOW FIRST)

### 🎯 Golden Rule: Test ONLY New/Changed Code
**NEVER generate comprehensive specs for entire classes.** Always start with:

```bash
# Step 1: Check what actually changed
git diff prestaging..HEAD --name-only | grep '\.rb$'
git diff HEAD~1 lib/path/to/changed_file.rb

### Step 2: Extract the Core Business Logic
**Ask: What does the new code do?**

Example new method:
```ruby
def add_two_numbers(a, b)
  Rails.logger.info("debug stuff")  # ← Implementation detail  
  c = a + b # ← CORE LOGIC
end
```

### Step 3: Write only Focused Test on Core Logic 

### The Simple Framework:
1. **Identify**: What data transformation does the new code do?
2. **Setup**: Create minimal test data with factories
3. **Mock**: Only mock methods that are actually called
4. **Assert**: Test the one thing that changed
5. **Keep Simple**: Don't test implementation details

## Test Generation Priorities

### 1. Business Logic Coverage (High Priority)
Focus on testing core business functionality:
- **Service objects** (data processing, business rules)
- **Model validations and callbacks** (data integrity)
- **Authorization and permission logic** (security)
- **API endpoints** (integration points)
- **Critical workflows** (user journeys)

### 2. API Integration Testing (Mandatory)
All API endpoints must have integration specs:
- **Happy path scenarios** (successful requests)
- **Error handling** (4xx, 5xx responses)
- **Authentication/authorization** (access control)
- **Input validation** (malformed data)
- **External service integration** (with mocking)

### 3. Test Classification (Required)
Every test must be classified as:
- **Happy Scenarios**: Expected behavior with valid inputs
- **Edge Cases**: Boundary conditions, error states, exceptional flows

## Test File Naming
- Spec files should end with `_spec.rb`
- Name should reflect the tested component: `user_spec.rb` for `User` model
- Follow component structure: `components/communication/spec/app/models/communication/communication_channel_spec.rb`

## Basic RSpec Structure

### Standard Structure (New Specs)
```ruby
# frozen_string_literal: true

require 'rails_helper'

RSpec.describe User, type: :model do
  # Use let for setting up test data
  let(:user) { create(:user) }  # Using FactoryBot when available or create a FactoryBot for new models

# Repository pattern: Use existing test data setup
  let(:object_record) { account.tickets.first }
  let(:sender) { account.technicians.active(true).first }

  # Use context to group related tests
  context 'validations' do
    it 'is valid with valid attributes' do
      expect(user).to be_valid
    end
  end
end
```

## Best Practices for New Specs
1. Use descriptive contexts and examples
2. Follow the Four-Phase Test pattern: Setup, Exercise, Verify, Teardown
3. Use `let_it_be` for creating objects which needs to be references in multiple spec examples instead of using instance variables. `let_it_be` is better than `let` and `let!` from rspec as it creates the object only once and re-finds it subsequently. 
4. Prefer existing test data patterns over new factories when possible.
5. Keep specs isolated and independent 
6. Always prefer `before_all` instead of `before(:all)` from rspec. `before_all` from test-prof ensures that the data created in the `before_all` block is rolled back once the block completes execution. For `before(:all)` from rspec we will have to manually cleanup using the `after(:all)` block. Using `before_all` helps us prevent data leakage between specs.  
6. Use shared examples for common behavior
7. Write focused, single-responsibility tests
8. External web requests must be MOCKED
9. No need to write cases asserting Loggers. Covering Business logic should do.
10. **NEW SPECS MUST include test classification comments**
11. **COVER SPECS that covers functionality for the newly added or updated lines in the code**

## Test Data Management

### Repository Pattern (Preferred for ITILDesk)
```ruby
# Use existing test data from global setup
let(:object_record) { account.tickets.first }
let(:sender) { account.users.first }
let(:communication) { create_communication(account, object_id: object.display_id) }

# Use helper methods for test data creation
let(:params) { communication_params(object_record, sender) }
```

### FactoryBot Pattern (When Available or create FactoryBot for newly created models)
```ruby
# Using FactoryBot
FactoryBot.define do
  factory :user do
    email { Faker::Internet.email }
    password { 'password123' }

    # Define traits for variations
    trait :admin do
      admin { true }
    end
  end
end
```

## Running Specs
Specs should be run. Only the new/modified spec lines should be run

```bash
# Run all specs
bundle exec rspec

# Run specific spec file
bundle exec rspec spec/models/user_spec.rb

# Run specific line
bundle exec rspec spec/models/user_spec.rb:10

# Run with documentation format
bundle exec rspec --format documentation
```

## Repository-Specific Setup Patterns

### Helper Inclusions (Component Specs)
```ruby
RSpec.describe Communication::CommunicationChannel, type: :model do
  include CommunicationHelper
  include CommunicationChannelHelper
  include RolesHelper
  include UsersHelper
  # Include relevant helpers for the component being tested
end
```

### Authentication Setup (Controller Specs)
```ruby
before do
  @primary_workspace = Workspace.primary_workspace.make_current
  test_role = create_role(name: Faker::Lorem.word, privilege_list: %w[manage_tickets])
  ws_info = {
    workspace_info: [
      { workspace_id: @primary_workspace.display_id, observer_of: [], member_of: [@group.id], roles: [{ role_id: test_role.id, role_type: 2 }] }
    ]
  }
  agent = add_test_esm_agent(@account, ws_info)
  log_in(agent)
  @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(agent.single_access_token, 'X')
end
```
### Global Test Data Access
```ruby
# Available in all specs from global setup
@account          # Test account
@agent           # Admin agent
@group           # Test group
@primary_workspace # Primary workspace
```

## Sidekiq Jobs Testing Best Practices

### CRITICAL RULE: Use Proper Sidekiq Testing Modes
Always use appropriate Sidekiq testing modes and NEVER disable the test harness.

### Sidekiq Testing Modes

#### 1. Fake Mode (Default for Testing Queue/Job Size)
```ruby
# Use when testing job enqueuing behavior, queue sizes, and job arguments
Sidekiq::Testing.fake!

RSpec.describe EmailNotificationWorker do
  before { Sidekiq::Testing.fake! }
  after { Sidekiq::Worker.clear_all }

  describe '#perform_async' do
    # Classification: Happy Scenario
    # Business Logic: Job enqueuing verification
    # Impact: Background job system
    it 'enqueues email notification job' do
      expect {
        EmailNotificationWorker.perform_async(user_id: 123, template: 'welcome')
      }.to change(EmailNotificationWorker.jobs, :size).by(1)

      job = EmailNotificationWorker.jobs.last
      expect(job['args']).to eq([{ 'user_id' => 123, 'template' => 'welcome' }])
      expect(job['queue']).to eq('default')
    end

    # Classification: Happy Scenario
    # Business Logic: Job scheduling verification
    # Impact: Delayed job execution
    it 'schedules job for future execution' do
      freeze_time do
        EmailNotificationWorker.perform_in(1.hour, user_id: 123)
        
        job = EmailNotificationWorker.jobs.last
        expect(job['at']).to eq(1.hour.from_now.to_f)
      end
    end
  end
end
```

#### 2. Inline Mode (For Testing Job Execution)
```ruby
# Use when testing actual job execution and side effects
Sidekiq::Testing.inline!

RSpec.describe Communication::EmailCommunicationDeliveryWorker do
  before { Sidekiq::Testing.inline! }

  let(:communication) { create_communication(account) }
  let(:worker) { described_class.new }

  describe '#perform' do
    # Classification: Happy Scenario
    # Business Logic: Email delivery processing
    # Impact: Core communication functionality
    it 'processes email delivery successfully' do
      allow(Communication::Channels::Email::EmailDeliveryService).to receive(:new).and_return(
        double(call: double(success?: true))
      )
      
      # Job executes immediately in inline mode
      expect { worker.perform(communication.id) }.not_to raise_error
    end

    # Classification: Edge Case
    # Business Logic: Error handling in job execution
    # Impact: Job reliability
    it 'handles processing errors gracefully' do
      allow(Communication::Channels::Email::EmailDeliveryService).to receive(:new)
        .and_raise(StandardError, 'Email service unavailable')
      
      expect { worker.perform(communication.id) }.not_to raise_error
      # Verify error was logged or handled appropriately
    end
  end
end
```

### Job Selection and Verification Methods

#### 1. Selecting Jobs by Queue
```ruby
RSpec.describe NotificationSystem do
  before { Sidekiq::Testing.fake! }
  after { Sidekiq::Worker.clear_all }

  describe 'priority notifications' do
    # Classification: Happy Scenario
    # Business Logic: Queue prioritization
    # Impact: Job processing order
    it 'enqueues high priority notifications to priority queue' do
      NotificationSystem.send_urgent_alert(user_id: 123)
      
      priority_jobs = Sidekiq::Queues.jobs_by_queue['high_priority']
      expect(priority_jobs.size).to eq(1)
      expect(priority_jobs.first['class']).to eq('UrgentAlertWorker')
    end
  end
end
```

#### 2. Selecting Jobs by Worker Class
```ruby
RSpec.describe BulkEmailService do
  before { Sidekiq::Testing.fake! }
  after { Sidekiq::Worker.clear_all }

  describe '#send_bulk_emails' do
    # Classification: Happy Scenario
    # Business Logic: Bulk job processing
    # Impact: Mass email delivery
    it 'enqueues individual email jobs for each recipient' do
      recipients = [123, 456, 789]
      BulkEmailService.new(recipients).send_bulk_emails
      
      # Method 1: Using Sidekiq::Queues
      email_jobs = Sidekiq::Queues.jobs_by_worker['EmailWorker']
      expect(email_jobs.size).to eq(3)
      
      # Method 2: Using worker class directly
      expect(EmailWorker.jobs.size).to eq(3)
      
      # Verify all recipients are covered
      user_ids = EmailWorker.jobs.map { |job| job['args'].first }
      expect(user_ids).to match_array(recipients)
    end
  end
end
```
### Testing Job Retry and Error Handling

#### 1. Retry Logic Testing
```ruby
RSpec.describe PaymentProcessingWorker do
  include ActiveJob::TestHelper

  before { Sidekiq::Testing.inline! }

  describe 'retry behavior' do
    # Classification: Edge Case
    # Business Logic: Job retry mechanism
    # Impact: Payment reliability
    it 'retries failed payment processing jobs' do
      allow(PaymentGateway).to receive(:process_payment)
        .and_raise(PaymentGateway::TemporaryError)
        .twice
        .then.return(double(success?: true))

      expect { PaymentProcessingWorker.perform_async(payment_id: 123) }
        .not_to raise_error
      
      # In real scenario, job would be retried automatically
      # Test the retry count configuration
      expect(PaymentProcessingWorker.get_sidekiq_options['retry']).to eq(5)
    end
  end
end
```

#### 2. Dead Job Handling
```ruby
RSpec.describe CriticalDataWorker do
  before { Sidekiq::Testing.fake! }
  after { Sidekiq::Worker.clear_all }

  describe 'failure handling' do
    # Classification: Edge Case
    # Business Logic: Critical failure handling
    # Impact: Data integrity
    it 'moves to dead queue after max retries' do
      # Test dead job configuration
      expect(CriticalDataWorker.get_sidekiq_options['dead']).to eq(false)
      expect(CriticalDataWorker.get_sidekiq_options['retry']).to eq(10)
    end
  end
end
```
### Critical Rules for Sidekiq Testing

1. **MUST** use `Sidekiq::Testing.fake!` for testing job enqueuing and queue behavior
2. **MUST** use `Sidekiq::Testing.inline!` for testing job execution and side effects
3. **MUST** verify job arguments, queue names, and scheduling times
4. **MUST** test retry behavior and error handling
5. **MUST** test job dependencies and workflow sequences
6. **MUST** use appropriate job selection methods (`jobs_by_queue`, `jobs_by_worker`, `WorkerClass.jobs`)
7. **MUST NOT** use `Sidekiq::Testing.disable!` as it enqueues jobs in Redis
8. **MUST** test both happy path and error scenarios for job execution
9. **MUST** verify job configuration (retry count, queue name, dead job handling)
10. **MUST** mock external dependencies when testing inline job execution

## Mocking and Stubbing

### Repository Patterns (Commonly Used)
```ruby
# Allow any instance pattern (heavily used in repository)
allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true)
allow_any_instance_of(Communication::CommunicationDelegator).to receive(:valid?).and_return(true)

# Cloud/Storage mocking
allow(CloudAdapter::Storage).to receive(:store).and_return(nil)
allow(CloudAdapter::Storage).to receive(:read).and_return('{"msg":"This is a test message"}')

# Account features
allow_any_instance_of(Account).to receive(:zoom_integration?).and_return(true)
```

### Best Practice Patterns (For New Specs)
```ruby
# Using instance_double (preferred for new specs)
let(:service) { instance_double(PaymentService) }
let(:api_response) { instance_double('HTTParty::Response', body: response_body) }

# Stubbing methods
before do
  allow(service).to receive(:process).and_return(true)
  allow(described_class).to receive(:patch_request).and_return(api_response)
end

# Expecting calls
expect(service).to have_received(:process).with(user)
```

### CRITICAL RULE: All External HTTP Requests Must Be Stubbed
Every external network call must be stubbed using WebMock to prevent real HTTP requests during testing.

### Setup Requirements
```ruby
# In spec_helper.rb or rails_helper.rb
require 'webmock/rspec'

# Disable real HTTP connections
WebMock.disable_net_connect!(allow_localhost: true)
```

### Common Stubbing Patterns

#### 1. Formserv API Requests Examples
```ruby
# Stub Formserv PUT requests - Error Response
stub_request(:put, /#{FORMSERV_CONFIG["formserv_url"]}/)
  .to_return(
    status: 400,
    body: {
      "status": 400,
      "code": 1015,
      "message": "Multiple Fields with same attribute cannot be created",
      "link": "",
      "developerMessage": "attribute 'name' : 'cf_duplicatefield' already exists"
    }.to_json,
    headers: { 'Content-Type' => 'application/json' }
  )

# Stub# Formserv PUT requests - Success Response
stub_request(:put, /#{FORMSERV_CONFIG["formserv_url"]}/)
  .to_return(
    status: 200,
    body: {
      "status": 200,
      "data": {
        "field_id": "12345",
        "name": "cf_custom_field",
        "type": "text"
      }
    }.to_json,
    headers: { 'Content-Type' => 'application/json' }
  )
```

#### 2. Freshservice API Requests
```ruby
# Stub Freshservice API calls
stub_request(:get, /#{FRESHSERVICE_CONFIG["api_url"]}\/api\/v2\/tickets/)
  .with(headers: { 'Authorization' => /Bearer .+/ })
  .to_return(
    status: 200,
    body: {
      "tickets": [
        {
          "id": 1,
          "subject": "Test Ticket",
          "status": "Open"
        }
      ]
    }.to_json
  )

# Stub Freshservice webhook calls
stub_request(:post, /webhook\.freshservice\.com/)
  .to_return(status: 200, body: '{"success": true}')
```

#### 3. External Integration APIs
```ruby
# Stub Slack API requests
stub_request(:post, "https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXXXXXXXXXXXXXX")
  .to_return(status: 200, body: "ok")

# Stub Zoom API requests
stub_request(:post, /api\.zoom\.us\/v2\/meetings/)
  .with(headers: { 'Authorization' => /Bearer .+/ })
  .to_return(
    status: 201,
    body: {
      "id": 123456789,
      "host_id": "abcdef123456",
      "topic": "Test Meeting",
      "join_url": "https://zoom.us/j/123456789"
    }.to_json
  )

# Stub Microsoft Teams API
stub_request(:post, /graph\.microsoft\.com\/v1\.0\/teams/)
  .to_return(
    status: 201,
    body: {
      "id": "team-id-123",
      "displayName": "Test Team"
    }.to_json
  )
```

#### 4. Cloud Storage and CDN Requests
```ruby
# Stub AWS S3 requests
stub_request(:put, /s3\.amazonaws\.com/)
  .to_return(status: 200, body: "")

stub_request(:get, /s3\.amazonaws\.com/)
  .to_return(
    status: 200,
    body: "file content",
    headers: { 'Content-Type' => 'application/octet-stream' }
  )

# Stub CloudFront requests
stub_request(:get, /cloudfront\.net/)
  .to_return(status: 200, body: "cached content")

# Stub Google Cloud Storage
stub_request(:post, /storage\.googleapis\.com/)
  .to_return(status: 200, body: '{"name": "uploaded-file.txt"}')
```

#### 5. Authentication and SSO Requests
```ruby
# Stub SAML SSO requests
stub_request(:post, /sso\.company\.com\/saml\/login/)
  .to_return(
    status: 200,
    body: '<samlp:Response>...</samlp:Response>',
    headers: { 'Content-Type' => 'text/xml' }
  )

# Stub OAuth requests
stub_request(:post, /oauth\.provider\.com\/token/)
  .to_return(
    status: 200,
    body: {
      "access_token": "abc123",
      "token_type": "Bearer",
      "expires_in": 3600
    }.to_json
  )
```

### Advanced Stubbing Patterns

#### 1. Dynamic Response Based on Request
```ruby
# Stub with request matching and dynamic responses
stub_request(:post, /#{FORMSERV_CONFIG["formserv_url"]}\/fields/)
  .with(body: hash_including(name: "duplicate_field"))
  .to_return(
    status: 400,
    body: {
      "status": 400,
      "code": 1015,
      "message": "Field name already exists"
    }.to_json
  )

stub_request(:post, /#{FORMSERV_CONFIG["formserv_url"]}\/fields/)
  .with(body: hash_including(name: "valid_field"))
  .to_return(
    status: 201,
    body: {
      "field": {
        "id": "12345",
        "name": "valid_field"
      }
    }.to_json
  )
```

#### 2. Request Header Validation
```ruby
# Stub with header requirements
stub_request(:get, /api\.service\.com/)
  .with(headers: {
    'Authorization' => /Bearer .+/,
    'X-API-Key' => 'expected-api-key',
    'Content-Type' => 'application/json'
  })
  .to_return(status: 200, body: '{"success": true}')

# Stub for requests missing required headers
stub_request(:get, /api\.service\.com/)
  .with(headers: { 'Authorization' => nil })
  .to_return(status: 401, body: '{"error": "Unauthorized"}')
```

#### 3. Timeout and Network Error Simulation
```ruby
# Simulate timeout
stub_request(:get, /slow\.api\.com/)
  .to_timeout

# Simulate network error
stub_request(:post, /unreliable\.api\.com/)
  .to_raise(Faraday::ConnectionFailed)

# Simulate server error
stub_request(:put, /error\.api\.com/)
  .to_return(status: 500, body: '{"error": "Internal Server Error"}')
```

### WebMock Verification and Debugging

#### 1. Request Verification
```ruby
# Verify specific requests were made
expect(WebMock).to have_requested(:post, /#{FORMSERV_CONFIG["formserv_url"]}\/fields/)
  .with(body: hash_including(name: 'cf_test_field'))
  .once

# Verify request count
expect(WebMock).to have_requested(:get, /api\.service\.com/)
  .times(3)

# Verify no unwanted requests
expect(WebMock).not_to have_requested(:delete, /sensitive\.api\.com/)
```

#### 2. Request History Inspection
```ruby
# Access request history for debugging
after do
  # Print all requests made during test (for debugging)
  WebMock.requests_executed.each do |request|
    puts "#{request.method.upcase} #{request.uri} - #{request.body}"
  end
end
```

### Critical Rules for External Network Stubbing

1. **MUST** stub ALL external HTTP requests using WebMock
2. **MUST** include both success and error response scenarios
3. **MUST** verify external requests are made with correct parameters
4. **MUST** simulate network failures and timeouts for resilience testing
5. **MUST** stub requests for all HTTP methods (GET, POST, PUT, DELETE, PATCH)
6. **MUST** include proper Content-Type headers in stubs
7. **MUST** use realistic response bodies that match actual API responses
8. **MUST** test authentication failures and authorization errors
9. **MUST** stub requests with request body validation where applicable
10. **MUST** clean up WebMock state between tests to prevent interference
11. **MUST** Do not use WebMock.allow_net_connect!

## Common Matchers

### Repository-Specific Matchers
- HTTP Status: `expect(response).to have_http_status(:created)`
- JSON Response: `expect(parsed_response['communications']['subject']).to eq(params[:subject])`
- Record Changes: `expect { action }.to change(Communication::CommunicationMessage, :count).by(1)`
- Shoulda Matchers: `it { is_expected.to belong_to(:account) }`
- Enum Validation: `expect(described_class.new).to define_enum_for(:channel_type).with_values(email: 1, zoom: 2)`

### Standard Matchers
- Equality: `expect(actual).to eq(expected)`
- Truthiness: `expect(actual).to be_truthy` / `expect(actual).to be_falsey`
- Presence: `expect(actual).to be_present`
- Errors: `expect { action }.to raise_error(ErrorClass)`
- Change: `expect { action }.to change { object.value }.from(old).to(new)`
- Errors Object: `expect(response.item.errors).to be_of_kind(:sender_id, :datatype_mismatch)`

## Required Steps for New Spec Generation (MUST Follow in Order)

### 1. FIRST: Analyze Only What Changed (CRITICAL)
```bash
# Check what files changed in this branch
git diff prestaging..HEAD --name-only | grep '\.rb$'

# For each changed file, see EXACTLY what lines changed
git diff HEAD~1 lib/path/to/file.rb

# ONLY generate specs for NEW/CHANGED functionality
# DO NOT write comprehensive specs for entire classes
```

### 2. Generate Targeted Coverage
```bash
# Get files changed compared to prestaging branch (if needed)
git diff prestaging..HEAD --name-only | grep '\.rb$' > changed_files.txt

# Run coverage analysis for changed files
COVERAGE=true bundle exec rspec $(cat changed_files.txt | sed 's/^/spec\//' | sed 's/\.rb$/\_spec.rb/' | xargs ls 2>/dev/null) --format documentation
```

### 3. Run Only the New Specs generated (new/modified lines in the spec)

#### ❌ PROBLEM: Interactive Sessions Cause Halting
```bash
# DON'T DO THIS - Opens interactive session and halt
fs-jarvis container-bash --rails
bundle exec rspec spec/path/to/new_spec.rb  # This never runs!
```

#### ✅ SOLUTION: Use Non-Interactive Commands
```bash
# Run spec file
bundle exec rspec spec/path/to/new_spec.rb --format documentation

# With coverage
COVERAGE=true bundle exec rspec spec/path/to/new_spec.rb --format documentation

# Specific line
bundle exec rspec spec/path/to/new_spec.rb:20 --format documentation

# Specific lines of tests
bundle exec rspec spec/path/to/new_spec.rb:20-45 --format documentation
```

### 4. Handle Failed Specs
For each failed spec:
1. Rerun in Podman container with debug output
2. Classify as either:
   - **Spec Issue**: Fix and rerun at least 5 times until consistently passing
   - **Genuine Bug**: Mark as failed, create ticket, add TODO comment

### 5. Verify Branch Coverage
Check 100% line and branch coverage for all changed files between prestaging..HEAD. Read the SimpleCov coverage data from coverage/ folder and ensure 100% line and branch coverage requirement is met.

## Test Classification Requirements (NEW SPECS ONLY)

**IMPORTANT**: Test classifications are required for NEW specs only. Existing specs in the repository do not have these comments, and that's acceptable for existing code.

### Required Comment Structure for NEW Specs
EVERY NEW spec MUST have these classification comments:
```ruby
# Classification: [High Importance|Low Importance|Invalid]
# Type: [Happy Path|Edge Case|N/A]
# Scenario: [Brief description]
# Impact: [Business impact]
```

### Classification Guidelines

#### High Importance Criteria
- Core business functionality (CRUD operations, API endpoints)
- Security-related features (authentication, authorization)
- Data integrity and validation
- Payment or billing operations
- Critical workflow steps

#### Low Importance Criteria
- UI/UX features (themes, preferences)
- Logging and monitoring
- Configuration settings
- Helper methods
- Formatting and display logic

#### Invalid Criteria
- Framework internals (Rails, gem internals)
- Third-party library behavior
- Database engine specifics
- Browser-specific behavior

### Examples of Properly Classified NEW Specs

#### High Importance Example
```ruby
RSpec.describe Communication::CommunicationCreateService do
  # Classification: High Importance
  # Type: Happy Path
  # Scenario: Creating communication record
  # Impact: Core business functionality
  it 'creates communication successfully' do
    response = described_class.new(params: params).call
    expect(response.success).to be_truthy
  end

  # Classification: High Importance
  # Type: Edge Case
  # Scenario: Invalid sender ID provided
  # Impact: Data validation and error handling
  it 'handles invalid sender gracefully' do
    params[:sender_id] = 'invalid-type'
    response = described_class.new(params: params).call
    expect(response.success).to be_falsey
  end
end
```

#### Low Importance Example
```ruby
# Classification: Low Importance
# Type: Happy Path
# Scenario: Worker queue configuration
# Impact: Job processing setup
it 'uses correct queue' do
  expect(described_class.get_sidekiq_options['queue']).to eq(:communication)
end
```

#### Invalid Example
```ruby
# Classification: Invalid
# Type: N/A
# Scenario: Rails internal validation
# Impact: None - Framework internal
# REASON FOR INVALIDITY: Framework implementation detail
xit 'should not test rails internals' do
  # Invalid test - do not implement
end
```

### Handling Failed Specs

#### Genuine Bug Example
```ruby
# Classification: High Importance
# Type: Edge Case
# Scenario: Decimal amount handling in billing
# Impact: Financial accuracy
# Status: FAILED - Genuine Bug
# TODO: Bug - Incorrect decimal rounding in payment processor
xit 'handles decimal amounts correctly' do
  payment = create(:payment, amount: 10.99)
  expect(PaymentProcessor.new(payment).process).to be_successful
end
```

#### Fixed Spec Issue Example
```ruby
# Classification: High Importance  
# Type: Happy Path
# Scenario: User authentication
# Impact: Security
# Status: Fixed - Was spec setup issue
it 'authenticates valid user' do
  user = create(:user, :with_valid_credentials)
  expect(AuthService.new(user).authenticate).to be_successful
end
```

## Final Review Checklist for New Specs
Before submitting, verify:

1. **Test Execution** ✓
   - [ ] All new tests added run successfully
   - [ ] All new specs either pass or are marked as failed bugs with TODO comments
   - [ ] No flaky tests (run at least 5 times if previously failed)

2. **Coverage Requirements** ✓
   - [ ] 100% line coverage for branch diff (prestaging..HEAD)
   - [ ] 100% branch coverage for branch diff (prestaging..HEAD)
   - [ ] Coverage report generated and verified

3. **Classification** ✓ (NEW SPECS ONLY)
   - [ ] Every NEW spec has required classification comments
   - [ ] All edge cases identified and properly classified
   - [ ] No unclassified new specs exist
   - [ ] Existing specs without classification are acceptable

4. **Repository Standards** ✓
   - [ ] Proper helper includes for component being tested
   - [ ] External services properly mocked
   - [ ] Authentication setup follows repository patterns
   - [ ] Follows repository file structure and naming conventions

5. **Bug Documentation** ✓
   - [ ] Failed specs due to genuine bugs have TODO comments
   - [ ] Tickets created for genuine bugs found during testing
   - [ ] Spec issues fixed and verified stable

## Critical Rules for ITILDesk Spec Generation

### The Focused Approach Rules:
1. **MUST** use `git diff HEAD~1` to see EXACTLY what lines changed
2. **MUST** identify the core business logic in new code
3. **MUST** write only focused tests that covers business logic
4. **MUST** use simple factory setup (create(:model)) with minimal data
5. **MUST** mock only methods that are actually called by new code
6. **MUST** test the actual behavior, not implementation details
7. **MUST** test data transformations, not logging or debug statements
8. **MUST** ensure any newly added or renamed spec file is appropriately updated in `spec/containers_with_specs.yml`. 
`spec/containers_with_specs.yml` contains glob patterns and actual file paths that map which specs run in which container.


### Traditional Rules (Still Apply):
8. **MUST** achieve 100% line and branch coverage for branch diff (new code only)
9. **MUST** use repository-specific authentication and setup patterns for complex specs
10. **MUST** include test classification comments for ALL new specs
11. **MUST** run new specs for final verification
12. **MUST** prioritize test quality over quantity - focus on critical business logic
13. **MUST** follow existing repository patterns for consistency
14. **MUST** document genuine bugs with TODO comments and create tickets
15. **MUST** verify specs pass consistently (run multiple times if needed)

### What NOT to Do:
- ❌ Don't write comprehensive specs for entire classes
- ❌ Don't test Rails.logger calls, debug statements, or implementation details
- ❌ Don't create complex test setup when simple factories work
- ❌ Don't stub internal Rails methods (ActiveRecord, etc.)
- ❌ Don't write integration tests when unit tests are sufficient
- ❌ Don't halt after opening container - ALWAYS complete the full cycle: generate → run → verify

## Coverage Gap Analysis Command
```bash
# Generate coverage for current branch vs prestaging
git diff prestaging..HEAD --name-only | grep '\.rb$' | grep -v _spec.rb > source_files.txt

# Check which files have missing spec coverage
while read file; do
  spec_file=$(echo "$file" | sed 's|^app/|spec/|' | sed 's|^lib/|spec/lib/|' | sed 's|^components/\([^/]*\)/app/|components/\1/spec/app/|' | sed 's/\.rb$/_spec.rb/')
  if [ ! -f "$spec_file" ]; then
    echo "MISSING SPEC: $file -> $spec_file"
  fi
done < source_files.txt
```

This enhanced guide ensures optimal, efficient test generation focusing on business logic with clear Happy Scenario and Edge Case classification while maintaining 100% coverage for critical functionality.