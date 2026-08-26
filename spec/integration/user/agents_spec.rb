# frozen_string_literal: true

# Integration tests for Agents API endpoints
#
# This test suite validates the behavior of agent-related API endpoints,
# focusing on authentication, authorization, and response format validation.
# These tests simulate real HTTP requests and verify the complete request/response cycle.

RSpec.describe 'API Agents Integration', type: :request do
  # Test user fixture - represents a sample user from the test database
  # This user should have appropriate permissions to access agent endpoints
  let(:user) do
    User.find_by(email: 'sample@freshservice.com')
  end

  # Base headers for HTTP requests
  # Can be extended with authentication cookies, content-type, etc.
  let(:headers) do
    {}
  end

  # Test suite for GET /api/_/agents endpoint
  # This endpoint returns a list of agents in the system
  describe 'GET /api/_/agents' do

    # Test case: Successful agent listing with proper authentication
    # Validates that authenticated users can retrieve agent list
    it 'List agents', testID: '-' do
      # Set up authentication cookie in request headers
      headers['HTTP_COOKIE'] = generate_cookie(user)

      # Make the API request to list agents
      get '/api/_/agents',  headers: headers

      # Verify successful response status
      expect(response).to have_http_status(:ok)

      # Verify correct content type for JSON API response
      expect(response.content_type).to eq('application/json; charset=utf-8')

      # Parse and validate response data structure
      agents = JSON.parse(response.body)['agents']

      # Ensure at least one agent is returned (system should have agents)
      expect(agents.size).to be > 0
    end

    # Test case: Access denied for unauthenticated requests
    # Validates that the endpoint properly rejects requests without authentication
    it 'List agents as unauthenticated user', testID: '-' do
      # Explicitly set no authentication cookie to simulate unauthenticated request
      headers['HTTP_COOKIE'] = nil

      # Make the API request without authentication
      get '/api/_/agents',  headers: headers

      # Verify that access is properly denied with 403 Forbidden status
      expect(response).to have_http_status(:forbidden)
    end

    # Test case: Access denied for deactivated requests
    # Validates that the endpoint properly rejects requests for deactivate user authentication
    it 'List agents as deactivated user', testID: '-' do
      user = User.find_by(email: 'rachel@freshservice.com')
      headers['HTTP_COOKIE'] = generate_cookie(user)

      # Make the API request with deactivate user cookie
      get '/api/_/agents',  headers: headers

      # Verify that access is properly denied with 403 Forbidden status
      expect(response).to have_http_status(:forbidden)
    end

    # Test case: Access denied for requester user types
    # Validates that the endpoint properly rejects requests for requester user authentication
    it 'List agents as a requester', testID: '-' do
      user = User.find_by(email: 'jack@freshservice.com')
      headers['HTTP_COOKIE'] = generate_cookie(user)

      # Make the API request with deactivate user cookie
      get '/api/_/agents',  headers: headers

      # Verify that access is properly denied with 403 Forbidden status
      expect(response).to have_http_status(:forbidden)
    end

  end
end
