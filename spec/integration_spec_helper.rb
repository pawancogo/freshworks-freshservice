# frozen_string_literal: true

# Integration Spec Helper
#
# This file provides the configuration for integration and request specs.
# It sets up the full Rails environment with API layer support and configures
# necessary testing infrastructure for integration tests that require HTTP
# requests and external service mocking.
#
# Use the :msp tag to provision an MSP test account for examples that need
# multi-workspace / MSP mode (e.g. describe '...', msp: true).

ENV['RAILS_ENV'] ||= 'test'
ENV['API_LAYER'] = 'true'
require File.expand_path(File.join(File.dirname(__FILE__), '..', 'config', 'environment'))
require 'rspec/rails'
require 'factory_bot'
require 'faker'
require 'authlogic/test_case'

# Load test_prof for before_all support
require_relative 'support/test_prof'

# Load Sidekiq worker extensions for consistent argument handling
require_relative 'support/sidekiq_worker_extensions'

# Load gRPC mocking capabilities for testing external gRPC services
# Allows stubbing and mocking of gRPC calls in integration tests
require 'grpc_mock/rspec'

# Enable the gRPC stub adapter to intercept and mock gRPC calls
# This prevents real gRPC calls during testing and allows for controlled responses
GrpcMock::GrpcStubAdapter.enable!

# Webmock - This allows stubbing HTTP requests to external services, preventing real network calls
# during tests and enabling controlled responses for testing purposes
require 'support/webmock_helper'
require 'factory_bot_rails'

# Load all support files and helpers needed for integration tests
# This ensures all helper methods and their dependencies are properly loaded
::Dir[::File.expand_path(::File.join(::File.dirname(__FILE__), 'support/', '*.rb'))].sort.each { |file_path| require file_path }

# Load integration API helpers recursively (spec/support/integration/**/*.rb)
::Dir[::File.expand_path(::File.join(::File.dirname(__FILE__), 'support/integration/', '**/*.rb'))].sort.each { |file_path| require file_path }

# Load DocumentGeneratorHelper for document generation integration tests
require File.expand_path(File.join(File.dirname(__FILE__), '..', 'components/document_generator/spec/document_generator_helper.rb'))

# Helper methods for integration tests
#
# FS-363080 converted specs may use JsonResponseConstants::JSON_UTF8_CONTENT_TYPE for JSON Content-Type
# (see spec/support/json_response_constants.rb). Other specs typically use the literal.
module IntegrationTestHelpers
  # Default HTTP headers hash for request specs. Specs can override with let(:headers).
  # Used by the default before(:each, type: :request) to set Accept and Content-Type.
  def headers
    @integration_request_headers ||= {}
  end

  # Captures Thread.current keys/values after setup hooks; used to undo per-example leakage.
  def snapshot_request_thread_locals
    Thread.current.keys.index_with { |key| Thread.current[key] }
  end

  # Removes thread locals added during the example and restores pre-example values.
  def restore_request_thread_locals!(snapshot)
    snapshot ||= {}

    (Thread.current.keys - snapshot.keys).each { |key| Thread.current[key] = nil }

    snapshot.each { |key, value| Thread.current[key] = value }
  end

  # Helper method to generate authentication cookies for API requests
  #
  # Creates a user_credentials cookie in the format expected by Authlogic
  # for session-based authentication. The cookie contains the user's
  # persistence token and ID separated by '::'.
  #
  # @param user [User] The user to generate authentication cookie for
  # @return [String] Formatted cookie string for HTTP_COOKIE header
  def generate_cookie(user)
    # Create the cookie value using Authlogic's expected format
    # Format: "persistence_token::user_id"
    cookie_value = "#{user.persistence_token}::#{user.id}"

    # Return as HTTP cookie header format
    "user_credentials=#{cookie_value};"
  end

  # Helper method to generate authorization headers for API requests
  #
  # Generates a Basic Auth header using the user's single access token.
  # The header is formatted as "Basic base64(token:X)",
  def generate_authorization_header(user)
    # Generate Basic Auth header using user's single access token
    # Format: "Basic base64(token:X)" where X is a placeholder password
    "Basic #{Base64.encode64("#{user.single_access_token}:X")}"
  end

  # Helper method to parse JSON response body
  #
  # Parses the response body from a request spec into a Ruby hash/array.
  # This is a convenience method for extracting JSON data from API responses.
  #
  # @return [Hash, Array] Parsed JSON data from the response body
  def parsed_response
    JSON.parse(response.body)
  end

  # JWT token generation for service authentication
  #
  # Creates a JWT token with the specified issuer and optional account_id
  # Used for internal service-to-service authentication
  #
  # @param iss [String] The issuer of the JWT token
  # @param account_id [Integer, nil] Optional account ID to include in payload
  # @return [String] JWT token
  def jwt_token_for(iss:, account_id: nil)
    payload = { 'iss' => iss, 'exp' => 2.days.from_now.to_i }
    payload['account_id'] = account_id if account_id
    # Load service configs for JWT secret
    service_configs = Psych.load_file(Rails.root.join('config/service_configs.yml'))[Rails.env].deep_symbolize_keys!
    secret = service_configs.dig(:service_configs, iss.to_sym) || ENV["#{iss.upcase}_SECRET"]
    JWT.encode(payload, secret)
  end

  # Generate authentication token with Token prefix
  #
  # Creates a token in the format "Token <jwt_token>" for HTTP Authorization headers
  #
  # @param iss [String] The issuer of the JWT token
  # @param account_id [Integer, nil] Optional account ID to include in payload
  # @return [String] Authorization token with Token prefix
  def auth_token_for(iss:, account_id: nil)
    "Token #{jwt_token_for(iss: iss, account_id: account_id)}"
  end

  # Default auth token for fsoncall_api service
  #
  # Convenience method that generates an auth token for the fsoncall_api service
  # This is commonly used in integration tests for API authentication
  #
  # @return [String] Authorization token for fsoncall_api service
  def auth_token
    auth_token_for(iss: 'fsoncall_api')
  end

  # Make account current by domain
  #
  # Finds an account by domain and makes it the current account for the test.
  # This is useful for integration tests that need to work within a specific account context.
  # If a block is provided, it will be executed within the context of the current account.
  #
  # @param domain [String] The domain to search for (defaults to 'localhost.freshgenie.com')
  # @yield [Account] The account that was made current
  # @return [Account] The account that was made current
  def make_account_current(domain = 'localhost.freshgenie.com', &block)
    account = Account.find_by!(full_domain: domain)
    account.make_current

    yield(account) if block_given?

    account
  end

  # Enable a feature for the current account
  #
  # Creates a feature for the current account if it doesn't already exist.
  # This is useful for integration tests that need specific features enabled.
  #
  # @param feature_name [Symbol] The feature name to enable (e.g., :journeys)
  # @return [void]
  def enable_feature(feature_name)
    Account.current.features.send(feature_name).create unless Account.current.features_included?(feature_name)
  end

  # Disable a feature for the current account
  #
  # Removes a feature from the current account if it exists.
  # This is useful for integration tests that need specific features disabled.
  #
  # @param feature_name [Symbol] The feature name to disable (e.g., :journeys)
  # @return [void]
  def disable_feature(feature_name)
    Account.current.features.send(feature_name).destroy if Account.current.features_included?(feature_name)
  end

  # Enable a flag for the current account
  #
  # Enables a flag for the current account if it doesn't already exist.
  # This is useful for integration tests that need specific flags enabled.
  #
  # @param flag_name [Symbol] The flag name to enable (e.g., :journeys)
  # @return [Boolean] True if the flag was enabled, false otherwise
  def enable_flag(flag_name)
    ::Account.current.send("enable_#{flag_name}!") unless ::Account.current.public_send("#{flag_name}?")
  end

  # Clear a flag for the current account
  #
  # Clears a flag for the current account if it exists.
  # This is useful for integration tests that need specific flags cleared.
  #
  # @param flag_name [Symbol] The flag name to clear (e.g., :journeys)
  # @return [Boolean] True if the flag was cleared, false otherwise
  def clear_flag(flag_name)
    ::Account.current.send("clear_#{flag_name}!") if ::Account.current.public_send("#{flag_name}?")
  end

  # Reverts setup_multiple_portals_account-style toggles on the shared integration account.
  # ESM portal flags are not rolled back with transactional fixtures, so specs that enable
  # multi-portal ITSM must clear them or later examples (or other spec files) see a sticky account.
  def teardown_multi_portal_itsm_account_setup!
    ac = ::Account.current
    return unless ac

    clear_flag(:esm_multiple_portals_itsm)
    clear_flag(:mee_multiple_portals_erm)
    ac.features.multiple_portals_itsm.destroy if ac.features_included?(:multiple_portals_itsm)
    ac.clear_account_features_cache
  end
end

def load_account(accounts)
  @account = accounts.first
  host! @account.full_domain
  @account.make_current
  Workspace.primary_workspace&.make_current
end

# RSpec configuration for integration tests
RSpec.configure do |config|
  config.use_transactional_fixtures = true
  # config.mock_with :rspec
  # config.fixture_path = "#{Rails.root}/spec/fixtures/"
  Kernel.srand config.seed
  Faker::Config.random = Random.new(config.seed)

  config.include IntegrationTestHelpers, type: :request
  config.include Authlogic::TestCase
  config.include FactoryBot::Syntax::Methods

  config.before(:all) do
    create_msp_account
  end

  # Configure default HTTP headers for all request specs
  # Sets JSON as the default Accept and Content-Type for API testing
  config.before(:each, type: :request) do
    # RequestStore is not cleared between examples on the same thread; clear so flags like
    # :partner_migration do not leak across request specs.
    RequestStore.clear!
    User.reset_current

    # Set the default host for request specs to match the application domain
    # This ensures all HTTP requests in tests use the correct host header
    load_account(Account.itsm)

    @agent = User.find_by!(email: 'sample@freshservice.com')

    headers['Accept'] = 'application/json'
    headers['Content-Type'] = 'application/json'

    activate_authlogic

    pin_database_connection

    # Override UserSession signed cookie to false for integration tests
    allow(UserSession).to receive(:sign_cookie).and_return(false)
    # Enable APIKey settings by default to use API keys in integration tests
    allow_any_instance_of(User).to receive(:api_key_enabled?).and_return(true)
  end

  # Snapshot thread locals after all before hooks, then restore after the example so keys
  # set during HTTP handling (e.g. zenimport_<account_id> from partner migration) do not leak.
  config.around(:each, type: :request) do |example|
    thread_locals_snapshot = snapshot_request_thread_locals
    example.run
  ensure
    restore_request_thread_locals!(thread_locals_snapshot)
  end

  # Email specs opt into ActionMailer::Base.perform_deliveries = true for MockSmtp capture.
  # Reset after every example so a forgotten teardown cannot leak to unrelated request specs.
  config.after(:each, type: :request) do
    ActionMailer::Base.perform_deliveries = Rails.application.config.action_mailer.perform_deliveries
  end

  # Pin database connection to ensure consistent transaction context across RSpec tests
  #
  # This method addresses a critical issue with RSpec's use_transactional_fixtures
  # and database connection pooling in integration tests.
  #
  # Problem:
  # - RSpec uses use_transactional_fixtures=true to wrap each test in a database transaction
  # - Each test's database changes are only visible within its own transaction context
  # - When switching between different database connections (from a pool of 5 connections),
  #   transactional changes made in one connection are not visible to other connections
  # - Methods like Sharding.run_on_primary and other sharding utilities can switch the
  #   database connection during test execution, causing the test to lose visibility of
  #   transactional changes made earlier in the same test
  # - This causes integration tests to fail because they can't see data created in the same test
  #   when connection switching occurs mid-test
  #
  # Solution:
  # - This method "pins" RSpec to use the same database connection throughout the test
  # - By mocking ActiveRecord::Base.connection and connection_pool.connection to always
  #   return the same connection instance, we ensure all database operations in a test
  #   use the same connection and transaction context
  # - This makes transactional changes visible across all database operations in the test
  #
  # Usage:
  # - Called automatically in the before(:each) hook for all request specs
  # - Ensures that database operations in integration tests are consistent and predictable
  #
  # @return [void]
  def pin_database_connection
    # Capture the current database connection to reuse throughout the test
    original_connection = ActiveRecord::Base.connection

    # Mock ActiveRecord::Base.connection to always return the same connection
    # This prevents RSpec from switching to different connections from the pool
    allow(ActiveRecord::Base).to receive(:connection) do
      original_connection
    end

    # Mock the connection pool to also return the same connection
    # This ensures consistency even when ActiveRecord internally uses the pool
    allow(ActiveRecord::Base.connection_pool).to receive(:connection) do
      original_connection
    end
  end

  def create_msp_account
    return if Account.msp.exists?

    Account.reset_current_account
    SeedFu::PopulateSeed.populate('spec/fixtures/seeds')
  end

  config.before(:each, msp: true) do
    create_msp_account unless Account.msp.exists?

    load_account(Account.msp)

    # allow(Workspace).to receive(:single_workspace_mode).and_return(false)
  end
end
