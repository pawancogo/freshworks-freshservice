# frozen_string_literal: true

# API Contacts Create Integration Tests
#
# This test suite validates the complete CRUD operations for the API v2 requesters endpoint.
# It tests contact/requester management functionality including creation, retrieval,
# updating, and deletion through HTTP API calls with proper authentication.

RSpec.describe 'API Contacts Create', type: :request do
  # Test user for authentication - uses a predefined user from the test database
  # This user should exist in test fixtures or be created in test setup
  let(:user) do
    User.find_by(email: 'sample@freshservice.com')
  end

  # Default attributes for creating a new requester/contact
  # Includes minimal required fields for successful contact creation
  let(:attributes) do
    {
      first_name: 'Jane',
      primary_email: 'jane@example.com'
    }
  end

  # Base headers for HTTP requests
  let(:headers) do
    {}
  end

  # Test suite for creating new requesters/contacts via POST endpoint
  describe 'POST /api/v2/requesters' do
    # Happy path: Test successful contact creation with minimal required data
    it 'creates a contact with minimal required attributes', testID: '61649034' do
      headers['Authorization'] = generate_authorization_header(user)
      # Send POST request with contact attributes wrapped in api_contact parameter
      post '/api/v2/requesters', params: { api_contact: attributes }.to_json, headers: headers

      # Verify successful creation response
      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      # Parse and validate response data
      json_response = JSON.parse(response.body)

      # Verify the created contact has the expected attributes
      expect(json_response['requester']['first_name']).to eq('Jane')
      expect(json_response['requester']['primary_email']).to eq('jane@example.com')
    end

    # Error case: Test validation when required field is missing
    it 'returns validation error when primary_email is missing', testID: '61648838' do
      # Create attributes without the required primary_email field
      invalid_attributes = {
        first_name: 'Jane'
        # primary_email is missing - should trigger validation error
      }

      # Attempt to create contact with invalid data
      headers['Authorization'] = generate_authorization_header(user)
      post '/api/v2/requesters', params: { api_contact: invalid_attributes }.to_json, headers: headers

      # Verify bad request response for validation failure
      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      # Verify error response structure and content
      json_response = JSON.parse(response.body)
      expect(json_response['errors']).to be_present
      expect(json_response['errors'].first['field']).to include('email')
    end
  end

  # Test suite for retrieving individual requesters/contacts via GET endpoint
  describe 'GET /api/v2/requesters/:id' do
    # Error case: Test behavior when requesting non-existent resource
    it 'returns 404 when requester does not exist', testID: '-' do
      # Use an ID that definitely doesn't exist in the test database
      non_existent_id = 999999

      headers['Authorization'] = generate_authorization_header(user)
      # Attempt to retrieve non-existent requester
      get "/api/v2/requesters/#{non_existent_id}", headers: headers

      # Verify not found response
      expect(response).to have_http_status(:not_found)
      expect(response.content_type).to eq('text/html') # bug ?? - should probably be JSON
    end
  end

  # Test suite for listing all requesters/contacts via GET endpoint
  describe 'GET /api/v2/requesters' do
    # Security test: Verify authentication is required for accessing requesters list
    it 'returns 403 when authentication headers not sent', testID: '-' do
      # Make request without authentication headers
      get '/api/v2/requesters'

      # Verify forbidden response when authentication is missing
      expect(response).to have_http_status(:forbidden)
    end
  end

  # Test suite for updating existing requesters/contacts via PATCH endpoint
  describe 'PATCH /api/v2/requesters/:id' do
    # Helper to create a requester for update testing
    # Creates a fresh requester and returns its data for use in update tests
    let(:existing_requester) do
      headers['Authorization'] = generate_authorization_header(user)
      # Create a requester first to update
      post '/api/v2/requesters', params: { api_contact: attributes }.to_json, headers: headers
      JSON.parse(response.body)['requester']
    end

    # Happy path: Test successful update of existing requester
    it 'updates an existing requester', testID: '-' do
      # Get the created requester data
      requester = existing_requester
      requester_id = requester['id']

      # Define attributes to update (partial update)
      update = {
        first_name: 'John',
        last_name: 'Doe'
      }

      # Send PATCH request to update the requester
      headers['Authorization'] = generate_authorization_header(user)
      patch "/api/v2/requesters/#{requester_id}",
            params: { api_contact: update }.to_json,
            headers: headers

      # Verify successful update response
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      # Verify updated and unchanged fields in response
      json_response = JSON.parse(response.body)
      expect(json_response['requester']['first_name']).to eq('John')
      expect(json_response['requester']['last_name']).to eq('Doe')
      expect(json_response['requester']['primary_email']).to eq('jane@example.com') # unchanged
    end

    # Error case: Test update attempt on non-existent resource
    it 'returns 404 when trying to update non-existent requester', testID: '-' do
      # Use an ID that doesn't exist
      non_existent_id = 999999
      update = { first_name: 'John' }

      # Attempt to update non-existent requester
      headers['Authorization'] = generate_authorization_header(user)
      patch "/api/v2/requesters/#{non_existent_id}",
            params: { api_contact: update }.to_json,
            headers: headers

      # Verify not found response
      expect(response).to have_http_status(:not_found)
    end
  end

  # Test suite for deleting requesters/contacts via DELETE endpoint
  describe 'DELETE /api/v2/requesters/:id' do
    # Helper to create a requester for deletion testing
    # Creates a fresh requester and returns its data for use in delete tests
    let(:existing_requester) do
      # Create a requester first to delete
      headers['Authorization'] = generate_authorization_header(user)
      post '/api/v2/requesters', params: { api_contact: attributes }.to_json, headers: headers
      JSON.parse(response.body)['requester']
    end

    # Happy path: Test successful deletion of existing requester
    it 'deletes an existing requester', testID: '-' do
      # Get the created requester data
      requester = existing_requester
      requester_id = requester['id']

      # Send DELETE request to remove the requester
      headers['Authorization'] = generate_authorization_header(user)
      delete "/api/v2/requesters/#{requester_id}", headers: headers

      # Verify successful deletion response (no content returned)
      expect(response).to have_http_status(:no_content)
      expect(response.body).to be_empty
    end

    # Error case: Test deletion attempt on non-existent resource
    it 'returns 404 when trying to delete non-existent requester', testID: '-' do
      # Use an ID that doesn't exist
      non_existent_id = 999999

      # Attempt to delete non-existent requester
      headers['Authorization'] = generate_authorization_header(user)
      delete "/api/v2/requesters/#{non_existent_id}", headers: headers

      # Verify not found response
      expect(response).to have_http_status(:not_found)
    end
  end
end
