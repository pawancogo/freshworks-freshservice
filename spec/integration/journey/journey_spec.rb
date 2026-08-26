# frozen_string_literal: true

# Integration test for the Employee Journeys API endpoint
# Tests the POST /api/channel/employee_journeys/users endpoint which creates
# guest users for employee journey workflows
RSpec.describe 'API Journeys Users', type: :request do

  # Test data setup using Faker for realistic test data
  let(:headers) { {} } # HTTP headers for API requests
  let(:email) { Faker::Internet.email } # Random email address for testing
  let(:journey_request_id) { Faker::Number.number(digits: 2) } # Random journey request ID

  # Setup method that runs before each test
  before do
    headers['Authorization'] = auth_token # Set authentication token
    make_account_current do
      enable_feature(:journeys) # Enable the journeys feature for testing
    end
  end

  # Cleanup method that runs after each test
  after do
    make_account_current do
      disable_feature(:journeys) # Disable journeys feature to clean up
    end
  end

  # Test suite for the employee journeys users endpoint
  describe 'POST /api/channel/employee_journeys/users' do
    # Test case: Successful guest user creation with proper response structure
    it 'creates a guest user successfully', testID: 'FR-XXXX' do
      # Make API request to create a guest user
      post '/api/channel/employee_journeys/users',
           params: { email: email, journey_request_id: journey_request_id }.to_json,
           headers: headers

      # Verify successful creation response
      expect(response).to have_http_status(:created) # 201 Created status
      expect(response.content_type).to eq('application/json; charset=utf-8') # Correct content type

      # Parse and validate response structure
      json = JSON.parse(response.body)
      expect(json).to have_key('requester') # Response should contain requester object
      # Verify requester object contains all required fields
      expect(json['requester'].keys).to include('id', 'jrny_guest_user_info', 'name', 'phone', 'user_role')
    end

    # Test case: Verify guest user name is derived from email local-part
    it "creates a guest user and sets name from email's local-part", testID: 'FR-XXXX' do
      # Make API request to create a guest user
      post '/api/channel/employee_journeys/users',
           params: { email: email, journey_request_id: journey_request_id }.to_json,
           headers: headers

      # Verify successful creation
      expect(response).to have_http_status(:created)
      # Parse response and validate name generation logic
      json = JSON.parse(response.body)
      # Name should be email local-part + " (Guest)" suffix
      expect(json.dig('requester', 'name')).to eq(email.split('@').first + ' (Guest)')
    end

    # Test case: Verify proper error handling when feature is disabled
    it 'returns 403 when Journeys feature is disabled', testID: 'FR-XXXX' do
      # Disable the journeys feature for this test
      disable_feature(:journeys)

      # Attempt to create a guest user with feature disabled
      post '/api/channel/employee_journeys/users',
           params: { email: email, journey_request_id: journey_request_id }.to_json,
           headers: headers

      # Verify that the request is properly rejected
      expect(response).to have_http_status(:forbidden) # 403 Forbidden status
    end
  end
end
