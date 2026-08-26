# frozen_string_literal: true

# Converted below file to RSpec:
# https://github.com/freshdesk/freshservice_automation/blob/prestaging/spec/ESM/API_V2/Admin/cab_spec.rb
# https://github.com/freshdesk/freshservice_automation/blob/prestaging/spec/ESM/API_V2/Admin/cab2_spec.rb

RSpec.describe 'API CABs', type: :request do
  include Integration::Admin::CabApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentApiHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
    }
  end
  let(:cookie_headers) do
    { 'HTTP_COOKIE' => generate_cookie(admin_user), 'Content-Type' => 'application/json' }
  end

  let(:invalid_cab_id) { 1_234_567_898_765_432 }
  let(:cab) { create_cab_via_api!(admin_user: admin_user, headers: headers) }

  before do
    @account.make_current
    enable_feature(:itil_modules)
  end

  after do
    make_account_current
    disable_feature(:itil_modules)
  end

  # -- LIST --
  describe 'GET /api/v2/cabs' do
    it 'returns all CABs with expected details', testID: '61691658' do
      cab # ensure cab is created before listing
      get '/api/v2/cabs', headers: headers
      expect(response).to have_http_status(:ok), -> { "status=#{response.status} body=#{response.body}" }
      json = JSON.parse(response.body)
      expect(json['cabs']).to be_an(Array)

      listed_cab = json['cabs'].detect { |c| c['id'] == cab['id'] }
      expect(listed_cab).to be_present
      expect(listed_cab['name']).to eq(cab['name'])
      expect(listed_cab['description']).to eq(cab['description'])
    end
  end

  # -- SHOW --
  describe 'GET /api/v2/cabs/:id' do
    it 'returns all CAB-related details', testID: '61691657' do
      get "/api/v2/cabs/#{cab['id']}", headers: headers

      expect(response).to have_http_status(:ok), -> { "status=#{response.status} body=#{response.body}" }
      json = JSON.parse(response.body)
      expect(json['cab']).to include('id', 'name', 'description', 'created_at', 'updated_at', 'members')
    end

    it 'returns member_details when include=member_details is passed', testID: '61691659' do
      get "/api/v2/cabs/#{cab['id']}?include=member_details", headers: headers

      expect(response).to have_http_status(:ok), -> { "status=#{response.status} body=#{response.body}" }
      json = JSON.parse(response.body)
      expect(json['cab']).to include('member_details')
      expect(json.dig('cab', 'name')).to eq(cab['name'])
      expect(json.dig('cab', 'description')).to eq(cab['description'])
      expect(json.dig('cab', 'members')).to eq([admin_user.id])

      member = json['cab']['member_details'].detect { |m| m['id'] == admin_user.id }
      expect(member).to be_present
      expect(member['email']).to eq(admin_user.email)
    end

    it 'returns validation error for invalid include params', testID: '61691660' do
      get "/api/v2/cabs/#{cab['id']}?include=invalid_params", headers: headers

      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json.dig('errors', 0, 'field')).to eq('include')
      expect(json.dig('errors', 0, 'message')).to eq("It should be one of these values: 'member_details'")
      expect(json.dig('errors', 0, 'code')).to eq('invalid_value')
    end
  end

  # -- DELETE --
  describe 'DELETE /api/v2/cabs/:id' do
    it 'deletes a CAB when provided a valid cab_id', testID: '61691662' do
      delete "/api/v2/cabs/#{cab['id']}", headers: headers

      expect(response).to have_http_status(:no_content)

      get "/api/v2/cabs/#{cab['id']}", headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'returns 404 when deleting a CAB with an invalid cab_id', testID: '61691661' do
      delete '/api/v2/cabs/1234567898765432', headers: headers
      expect(response).to have_http_status(:not_found)
    end
  end

  # -- CREATE (from freshservice_automation ESM/API_V2/Admin/cab2_spec.rb) --
  describe 'POST /api/v2/cabs' do
    it 'creates a CAB with proper member ID and gives proper response', testID: '61692578' do
      second_agent = create_restricted_agent(privilege_list: %w[view_changes create_changes delete_changes], cookie_headers: cookie_headers)
      second_agent_id = second_agent['user_id'] || second_agent['id']
      payload = {
        api_cab: {
          name: "CAB_#{SecureRandom.hex(10)}",
          description: 'New CAB Description',
          add_members: [admin_user.id, second_agent_id]
        }
      }
      post '/api/v2/cabs', params: payload.to_json, headers: headers
      expect(response).to have_http_status(:ok), -> { "status=#{response.status} body=#{response.body}" }
      json = JSON.parse(response.body)
      expect(json['cab']['members'].sort).to eq([admin_user.id, second_agent_id].sort)
      expect(json['cab']['name']).to eq(payload[:api_cab][:name])
      expect(json['cab']['description']).to eq(payload[:api_cab][:description])
      get "/api/v2/cabs/#{json['cab']['id']}", headers: headers
      expect(response).to have_http_status(:ok)
      show_json = JSON.parse(response.body)
      expect(show_json['cab']['members'].sort).to eq([admin_user.id, second_agent_id].sort)
      expect(show_json['cab']['name']).to eq(payload[:api_cab][:name])
      expect(show_json['cab']['description']).to eq(payload[:api_cab][:description])
    end

    it 'creates a CAB with invalid member ID and gives proper error message', testID: '61693225' do
      payload = {
        api_cab: {
          name: "CAB_#{SecureRandom.hex(10)}",
          description: 'New CAB Description',
          add_members: [invalid_cab_id]
        }
      }
      post '/api/v2/cabs', params: payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to eq('members')
      expect(json['errors'].first['message']).to eq("There are no records matching the ids: '#{invalid_cab_id}'")
      expect(json['errors'].first['code']).to eq('invalid_value')
    end

    it 'creates a CAB with same name and returns unique validation error', testID: '61693226' do
      name = "CAB_#{SecureRandom.hex(10)}"
      payload = { api_cab: { name: name, description: 'New CAB Description', add_members: [admin_user.id] } }
      post '/api/v2/cabs', params: payload.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      post '/api/v2/cabs', params: payload.to_json, headers: headers
      expect(response).to have_http_status(:conflict)
      json = JSON.parse(response.body)
      expect(json['errors'].first['field']).to eq('name')
      expect(json['errors'].first['message']).to eq('It should be a unique value')
      expect(json['errors'].first['code']).to eq('duplicate_value')
    end

    it 'returns validation error when remove_members is sent in create payload', testID: '61693227' do
      payload = {
        api_cab: {
          name: "CAB_#{SecureRandom.hex(10)}",
          description: 'New CAB Description',
          add_members: [admin_user.id],
          remove_members: [invalid_cab_id]
        }
      }
      post '/api/v2/cabs', params: payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to eq('remove_members')
      expect(json['errors'].first['message']).to eq('Unexpected/invalid field in request')
      expect(json['errors'].first['code']).to eq('invalid_field')
    end

    it 'returns validation error when name exceeds 255 characters', testID: '61693228' do
      payload = {
        api_cab: {
          name: 'x' * 256,
          description: 'New CAB Description',
          add_members: [admin_user.id]
        }
      }
      post '/api/v2/cabs', params: payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to eq('name')
      expect(json['errors'].first['message']).to eq('Has 256 characters, it can have maximum of 255 characters')
      expect(json['errors'].first['code']).to eq('invalid_value')
    end

    it 'returns validation error when add_members exceeds 100 users', testID: '61693229' do
      too_many_ids = (1..101).to_a
      payload = {
        api_cab: {
          name: "CAB_#{SecureRandom.hex(8)}",
          description: 'New CAB Description',
          add_members: too_many_ids
        }
      }
      post '/api/v2/cabs', params: payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to eq('add_members')
      expect(json['errors'].first['message']).to eq('Total add_members params size is 101, it should not exceed 100')
      expect(json['errors'].first['code']).to eq('invalid_value')
    end

    it 'returns 403 when user lacks CAB create privilege', testID: '61693230' do
      agent_data = create_restricted_agent(privilege_list: %w[view_changes create_changes delete_changes], cookie_headers: cookie_headers)
      agent_user_id = agent_data['user_id'] || agent_data['id']
      restricted_user = User.find(agent_user_id)
      restricted_headers = { 'Authorization' => generate_authorization_header(restricted_user), 'Content-Type' => 'application/json' }
      payload = {
        api_cab: {
          name: "CAB_#{SecureRandom.hex(10)}",
          description: 'New CAB Description',
          add_members: [agent_user_id]
        }
      }
      post '/api/v2/cabs', params: payload.to_json, headers: restricted_headers
      expect(response).to have_http_status(:forbidden)
      json = JSON.parse(response.body)
      expect(json['code']).to eq('access_denied')
      expect(json['message']).to eq('You are not authorized to perform this action.')
    end
  end

  # -- UPDATE (from freshservice_automation ESM/API_V2/Admin/cab2_spec.rb) --
  describe 'PATCH /api/v2/cabs/:id' do
    it 'updates a CAB with proper name and member id and returns proper response', testID: '61693231' do
      second_agent = create_restricted_agent(privilege_list: %w[view_changes create_changes delete_changes], cookie_headers: cookie_headers)
      second_agent_id = second_agent['user_id'] || second_agent['id']
      created = create_cab_via_api!(admin_user: admin_user, headers: headers, add_members: [admin_user.id, second_agent_id])
      @account.make_current # re-set after API call clears Account.current
      third_agent = create_restricted_agent(privilege_list: %w[view_changes], cookie_headers: cookie_headers)
      third_agent_id = third_agent['user_id'] || third_agent['id']
      new_name = "CAB_updated_#{SecureRandom.hex(8)}"
      payload = {
        api_cab: {
          name: new_name,
          description: 'New CAB Description',
          add_members: [third_agent_id]
        }
      }
      patch "/api/v2/cabs/#{created['id']}", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:ok), -> { "status=#{response.status} body=#{response.body}" }
      json = JSON.parse(response.body)
      expect(json['cab']['members'].sort).to eq([admin_user.id, second_agent_id, third_agent_id].sort)
      expect(json['cab']['name']).to eq(new_name)
      expect(json['cab']['description']).to eq(payload[:api_cab][:description])
      get "/api/v2/cabs/#{created['id']}", headers: headers
      expect(response).to have_http_status(:ok)
      show_json = JSON.parse(response.body)
      expect(show_json['cab']['members'].sort).to eq([admin_user.id, second_agent_id, third_agent_id].sort)
      expect(show_json['cab']['name']).to eq(new_name)
      expect(show_json['cab']['description']).to eq(payload[:api_cab][:description])
    end

    it 'updates a CAB with remove_members and removes member from the cab list', testID: '61693232' do
      second_agent = create_restricted_agent(privilege_list: %w[view_changes create_changes delete_changes], cookie_headers: cookie_headers)
      second_agent_id = second_agent['user_id'] || second_agent['id']
      created = create_cab_via_api!(admin_user: admin_user, headers: headers, add_members: [admin_user.id, second_agent_id])
      new_name = "CAB_updated_#{SecureRandom.hex(8)}"
      payload = {
        api_cab: {
          name: new_name,
          description: 'New CAB Description',
          remove_members: [second_agent_id]
        }
      }
      patch "/api/v2/cabs/#{created['id']}", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:ok), -> { "status=#{response.status} body=#{response.body}" }
      json = JSON.parse(response.body)
      expect(json['cab']['members'].sort).to eq([admin_user.id])
      expect(json['cab']['name']).to eq(new_name)
      get "/api/v2/cabs/#{created['id']}", headers: headers
      expect(response).to have_http_status(:ok)
      show_json = JSON.parse(response.body)
      expect(show_json['cab']['members'].sort).to eq([admin_user.id])
      expect(show_json['cab']['name']).to eq(new_name)
    end

    it 'returns 404 when update is called with invalid CAB ID', testID: '61692582' do
      payload = { api_cab: { name: "CAB_#{SecureRandom.hex(8)}" } }
      patch "/api/v2/cabs/#{invalid_cab_id}", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'returns error when invalid user ID is passed to remove_members on update', testID: '61692581' do
      created = create_cab_via_api!(admin_user: admin_user, headers: headers)
      payload = {
        api_cab: {
          name: "CAB_#{SecureRandom.hex(8)}",
          description: 'New CAB Description',
          remove_members: [invalid_cab_id]
        }
      }
      patch "/api/v2/cabs/#{created['id']}", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:bad_request)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to eq('members')
      expect(json['errors'].first['message']).to eq("There are no records matching the ids: '#{invalid_cab_id}'")
      expect(json['errors'].first['code']).to eq('invalid_value')
    end

    it 'returns 403 when restricted user tries to update a CAB', testID: '61692578' do
      created = create_cab_via_api!(admin_user: admin_user, headers: headers)
      @account.make_current # re-set after API call clears Account.current
      agent_data = create_restricted_agent(privilege_list: %w[view_changes create_changes delete_changes], cookie_headers: cookie_headers)
      agent_user_id = agent_data['user_id'] || agent_data['id']
      restricted_user = User.find(agent_user_id)
      restricted_headers = headers.merge('Authorization' => generate_authorization_header(restricted_user))
      payload = { api_cab: { name: 'hello' } }
      patch "/api/v2/cabs/#{created['id']}", params: payload.to_json, headers: restricted_headers
      expect(response).to have_http_status(:forbidden)
      json = JSON.parse(response.body)
      expect(json['code']).to eq('access_denied')
      expect(json['message']).to eq('You are not authorized to perform this action.')
    end

    it 'returns 409 when update uses duplicate CAB name', testID: '61692578' do
      created = create_cab_via_api!(admin_user: admin_user, headers: headers)
      other_name = "CAB_other_#{SecureRandom.hex(5)}"
      create_cab_via_api!(admin_user: admin_user, headers: headers, name: other_name)
      payload = { api_cab: { name: other_name } }
      patch "/api/v2/cabs/#{created['id']}", params: payload.to_json, headers: headers
      expect(response).to have_http_status(:conflict)
      json = JSON.parse(response.body)
      expect(json['errors']).to be_present
      expect(json['errors'].first['field']).to eq('name')
      expect(json['errors'].first['message']).to eq('It should be a unique value')
      expect(json['errors'].first['code']).to eq('duplicate_value')
    end
  end
end
