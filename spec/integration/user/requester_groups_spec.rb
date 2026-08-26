# frozen_string_literal: true

# Manual groups: created via POST /api/v2/requester_groups (what this spec exercises).
# Conditional (rule-based) groups: ApiRequesterGroupsController#create forces
# manual_addition = true — there is no public v2 endpoint to create conditional groups
# (see api/app/controllers/api_requester_groups_controller.rb). Those records are built
# with create_conditional_requester_group! below for setup-only data, not as the subject of API-create tests.

RSpec.describe 'API V2 Requester Groups', type: :request do
  before_all do
    @account = make_account_current
  end

  let(:admin_user) { @account.account_managers.first }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  # Rack env uses CONTENT_TYPE; except('Content-Type') does not remove it.
  let(:get_headers) { headers.except('CONTENT_TYPE') }

  before { @account.make_current }

  def create_conditional_requester_group!(name:, description: nil)
    group = @account.requester_groups.new(
      name: name,
      description: description,
      manual_addition: false,
      filter_data: { match_type: 'all', filters: [] },
      workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    )
    group.save!
    group
  end

  # ────────────────────────────────────────────
  # POST /api/v2/requester_groups
  # ────────────────────────────────────────────

  describe 'POST /api/v2/requester_groups' do
    it 'creates a manual requester group with valid fields', testID: '61649113' do
      payload = { name: "Requester Group #{SecureRandom.hex(4)}", description: 'When valid values passed' }

      post '/api/v2/requester_groups', params: payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = parsed_response
      aggregate_failures do
        expect(json.dig('requester_group', 'id')).to be_present
        expect(json.dig('requester_group', 'name')).to eq(payload[:name])
        expect(json.dig('requester_group', 'description')).to eq(payload[:description])
        expect(json.dig('requester_group', 'type')).to eq('manual')
      end
    end

    it 'returns validation error when name is blank', testID: '61649114' do
      payload = { name: '', description: 'provided with blank name' }

      post '/api/v2/requester_groups', params: payload.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = parsed_response
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        name_err = json['errors'].find { |e| e['field'] == 'name' }
        expect(name_err).to be_present
        expect(name_err['code']).to eq('invalid_value')
      end
    end

    it 'returns conflict error when name already exists', testID: '61649115' do
      group_name = "UniqueGroup #{SecureRandom.hex(4)}"
      post '/api/v2/requester_groups', params: { name: group_name }.to_json, headers: headers
      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)

      post '/api/v2/requester_groups', params: { name: group_name }.to_json, headers: headers

      expect(response).to have_http_status(:conflict)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = parsed_response
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        name_err = json['errors'].find { |e| e['field'] == 'name' }
        expect(name_err).to be_present
        expect(name_err['code']).to eq('duplicate_value')
      end
    end
  end

  # ────────────────────────────────────────────
  # PUT /api/v2/requester_groups/:id
  # ────────────────────────────────────────────

  describe 'PUT /api/v2/requester_groups/:id' do
    let(:manual_group) do
      post '/api/v2/requester_groups',
           params: { name: "ManualGroup #{SecureRandom.hex(4)}", description: 'for update tests' }.to_json,
           headers: headers
      expect(response).to have_http_status(:ok)
      parsed_response.dig('requester_group')
    end

    let(:conditional_group) do
      create_conditional_requester_group!(
        name: "ConditionalGroup #{SecureRandom.hex(4)}",
        description: 'conditional group'
      )
    end

    it 'updates a requester group with valid fields', testID: '61649116' do
      update_payload = {
        name: "Updated Group #{SecureRandom.hex(4)}",
        description: 'requester group updated'
      }

      put "/api/v2/requester_groups/#{manual_group['id']}", params: update_payload.to_json, headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = parsed_response
      aggregate_failures do
        expect(json.dig('requester_group', 'name')).to eq(update_payload[:name])
        expect(json.dig('requester_group', 'description')).to eq(update_payload[:description])
      end
    end

    it 'returns validation error when updating with blank name', testID: '61649117' do
      put "/api/v2/requester_groups/#{manual_group['id']}",
          params: { name: '' }.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = parsed_response
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        name_err = json['errors'].find { |e| e['field'] == 'name' }
        expect(name_err).to be_present
        expect(name_err['code']).to eq('invalid_value')
      end
    end

    it 'returns error when updating a conditional requester group', testID: '61649118' do
      put "/api/v2/requester_groups/#{conditional_group.id}",
          params: { name: 'name should not be updated' }.to_json, headers: headers

      expect(response).to have_http_status(:bad_request)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = parsed_response
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        type_err = json['errors'].find { |e| e['field'] == 'group_type' }
        expect(type_err).to be_present
        expect(type_err['message']).to eq('only_manual_groups_can_be_updated')
      end
    end
  end

  # ────────────────────────────────────────────
  # GET /api/v2/requester_groups/:id
  # ────────────────────────────────────────────

  describe 'GET /api/v2/requester_groups/:id' do
    let(:manual_group) do
      post '/api/v2/requester_groups',
           params: { name: "ViewManual #{SecureRandom.hex(4)}", description: 'display manual group' }.to_json,
           headers: headers
      expect(response).to have_http_status(:ok)
      parsed_response.dig('requester_group')
    end

    let(:conditional_group) do
      create_conditional_requester_group!(
        name: "ViewConditional #{SecureRandom.hex(4)}",
        description: 'conditional view group'
      )
    end

    it 'returns manual requester group details', testID: '61649119' do
      get "/api/v2/requester_groups/#{manual_group['id']}", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = parsed_response
      aggregate_failures do
        expect(json.dig('requester_group', 'id')).to eq(manual_group['id'])
        expect(json.dig('requester_group', 'name')).to eq(manual_group['name'])
        expect(json.dig('requester_group', 'description')).to eq(manual_group['description'])
        expect(json.dig('requester_group', 'type')).to eq('manual')
      end
    end

    it 'returns conditional requester group details', testID: '61649120' do
      get "/api/v2/requester_groups/#{conditional_group.id}", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = parsed_response
      aggregate_failures do
        expect(json.dig('requester_group', 'id')).to eq(conditional_group.id)
        expect(json.dig('requester_group', 'name')).to eq(conditional_group.name)
        expect(json.dig('requester_group', 'description')).to eq(conditional_group.description)
        expect(json.dig('requester_group', 'type')).to eq('rule_based')
      end
    end
  end

  # ────────────────────────────────────────────
  # GET /api/v2/requester_groups
  # ────────────────────────────────────────────

  describe 'GET /api/v2/requester_groups' do
    it 'lists both manual and conditional requester groups', testID: '61649121' do
      manual_name = "ListManual #{SecureRandom.hex(4)}"
      post '/api/v2/requester_groups', params: { name: manual_name }.to_json, headers: headers
      expect(response).to have_http_status(:ok)

      conditional_name = "ListConditional #{SecureRandom.hex(4)}"
      create_conditional_requester_group!(name: conditional_name, description: 'conditional for list')

      get '/api/v2/requester_groups', headers: get_headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      json = parsed_response
      names = json['requester_groups'].map { |g| g['name'] }
      aggregate_failures do
        expect(names).to include(manual_name)
        expect(names).to include(conditional_name)
      end
    end
  end

  # ────────────────────────────────────────────
  # DELETE /api/v2/requester_groups/:id
  # ────────────────────────────────────────────

  describe 'DELETE /api/v2/requester_groups/:id' do
    it 'deletes a manual requester group', testID: '61649122' do
      post '/api/v2/requester_groups',
           params: { name: "DeleteManual #{SecureRandom.hex(4)}" }.to_json,
           headers: headers
      group_id = parsed_response.dig('requester_group', 'id')

      delete "/api/v2/requester_groups/#{group_id}", headers: headers

      expect(response).to have_http_status(:no_content)

      get "/api/v2/requester_groups/#{group_id}", headers: headers
      expect(response).to have_http_status(:not_found)
    end

    it 'deletes a conditional requester group', testID: '61649123' do
      group = create_conditional_requester_group!(name: "DeleteConditional #{SecureRandom.hex(4)}")

      delete "/api/v2/requester_groups/#{group.id}", headers: headers

      expect(response).to have_http_status(:no_content)

      get "/api/v2/requester_groups/#{group.id}", headers: headers
      expect(response).to have_http_status(:not_found)
    end
  end

  # ────────────────────────────────────────────
  # POST /api/v2/requester_groups/:id/members/:member_id  (add requester)
  # DELETE /api/v2/requester_groups/:id/members/:member_id (remove requester)
  # GET /api/v2/requester_groups/:id/members              (list members)
  # ────────────────────────────────────────────

  describe 'manual group membership' do
    let(:manual_group) do
      post '/api/v2/requester_groups',
           params: { name: "MemberGroup #{SecureRandom.hex(4)}" }.to_json,
           headers: headers
      expect(response).to have_http_status(:ok)
      parsed_response.dig('requester_group')
    end

    let(:requester_one) do
      post '/api/v2/requesters',
           params: { first_name: 'FirstRequester', primary_email: "req1_#{SecureRandom.hex(4)}@example.com" }.to_json,
           headers: headers
      expect(response).to be_successful
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      parsed_response['requester']
    end

    let(:requester_two) do
      post '/api/v2/requesters',
           params: { first_name: 'SecondRequester', primary_email: "req2_#{SecureRandom.hex(4)}@example.com" }.to_json,
           headers: headers
      expect(response).to be_successful
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      parsed_response['requester']
    end

    let(:requester_three) do
      post '/api/v2/requesters',
           params: { first_name: 'ThirdRequester', primary_email: "req3_#{SecureRandom.hex(4)}@example.com" }.to_json,
           headers: headers
      expect(response).to be_successful
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      parsed_response['requester']
    end

    describe 'POST /api/v2/requester_groups/:id/members/:member_id' do
      it 'adds a requester to an existing manual requester group', testID: '61649124' do
        post "/api/v2/requester_groups/#{manual_group['id']}/members/#{requester_one['id']}",
             params: {}.to_json, headers: headers
        expect(response).to have_http_status(:ok)

        post "/api/v2/requester_groups/#{manual_group['id']}/members/#{requester_two['id']}",
             params: {}.to_json, headers: headers
        expect(response).to have_http_status(:ok)

        post "/api/v2/requester_groups/#{manual_group['id']}/members/#{requester_three['id']}",
             params: {}.to_json, headers: headers
        expect(response).to have_http_status(:ok)

        get "/api/v2/requester_groups/#{manual_group['id']}/members",
            headers: get_headers
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        member_ids = parsed_response['requesters'].map { |r| r['id'] }
        expect(member_ids).to match_array([requester_one['id'], requester_two['id'], requester_three['id']])
      end
    end

    describe 'DELETE /api/v2/requester_groups/:id/members/:member_id' do
      it 'removes a requester from a manual requester group', testID: '61649125' do
        post "/api/v2/requester_groups/#{manual_group['id']}/members/#{requester_one['id']}",
             params: {}.to_json, headers: headers
        post "/api/v2/requester_groups/#{manual_group['id']}/members/#{requester_two['id']}",
             params: {}.to_json, headers: headers

        delete "/api/v2/requester_groups/#{manual_group['id']}/members/#{requester_two['id']}",
               headers: headers
        expect(response).to have_http_status(:no_content)

        get "/api/v2/requester_groups/#{manual_group['id']}/members",
            headers: get_headers
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        member_ids = parsed_response['requesters'].map { |r| r['id'] }
        expect(member_ids).to include(requester_one['id'])
        expect(member_ids).not_to include(requester_two['id'])
      end
    end

    describe 'GET /api/v2/requester_groups/:id/members' do
      it 'lists requesters in a manual requester group', testID: '61649126' do
        post "/api/v2/requester_groups/#{manual_group['id']}/members/#{requester_one['id']}",
             params: {}.to_json, headers: headers
        post "/api/v2/requester_groups/#{manual_group['id']}/members/#{requester_three['id']}",
             params: {}.to_json, headers: headers

        get "/api/v2/requester_groups/#{manual_group['id']}/members",
            headers: get_headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        requesters = json['requesters']
        member_ids = requesters.map { |r| r['id'] }
        first_names = requesters.map { |r| r['first_name'] }
        aggregate_failures do
          expect(member_ids).to include(requester_one['id'])
          expect(member_ids).to include(requester_three['id'])
          expect(first_names).to include('FirstRequester')
          expect(first_names).to include('ThirdRequester')
        end
      end
    end
  end

  # ────────────────────────────────────────────
  # Conditional group membership error scenarios
  # ────────────────────────────────────────────

  describe 'conditional group membership errors' do
    let(:conditional_group) do
      create_conditional_requester_group!(name: "ConditionalMember #{SecureRandom.hex(4)}")
    end

    let(:requester) do
      post '/api/v2/requesters',
           params: { first_name: 'ConditionalRequester', primary_email: "condreq_#{SecureRandom.hex(4)}@example.com" }.to_json,
           headers: headers
      expect(response).to be_successful
      expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
      parsed_response['requester']
    end

    describe 'POST /api/v2/requester_groups/:id/members/:member_id' do
      it 'returns error when adding requester to conditional group', testID: '61649127' do
        post "/api/v2/requester_groups/#{conditional_group.id}/members/#{requester['id']}",
             params: {}.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        aggregate_failures do
          type_err = json['errors'].find { |e| e['field'] == 'group_type' }
          expect(type_err).to be_present
          expect(type_err['message']).to eq('only_manual_groups_can_be_updated')
        end
      end
    end

    describe 'DELETE /api/v2/requester_groups/:id/members/:member_id' do
      it 'returns error when removing requester from conditional group', testID: '61649128' do
        delete "/api/v2/requester_groups/#{conditional_group.id}/members/#{requester['id']}",
               headers: headers

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        aggregate_failures do
          type_err = json['errors'].find { |e| e['field'] == 'group_type' }
          expect(type_err).to be_present
          expect(type_err['message']).to eq('only_manual_groups_can_be_updated')
        end
      end
    end

    describe 'GET /api/v2/requester_groups/:id/members' do
      it 'lists requesters for conditional requester group', testID: '61649129' do
        get "/api/v2/requester_groups/#{conditional_group.id}/members",
            headers: get_headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        aggregate_failures do
          expect(json).to have_key('requesters')
          expect(json['requesters']).to be_an(Array)
        end
      end
    end
  end

  # ────────────────────────────────────────────
  # Adding an agent to a manual group (error)
  # ────────────────────────────────────────────

  describe 'POST /api/v2/requester_groups/:id/members/:member_id' do
    context 'with an agent user' do
      let(:manual_group) do
        post '/api/v2/requester_groups',
             params: { name: "AgentTestGroup #{SecureRandom.hex(4)}" }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        parsed_response.dig('requester_group')
      end

      it 'returns error when adding an agent to a manual requester group', testID: '61649130' do
        post "/api/v2/requester_groups/#{manual_group['id']}/members/#{admin_user.id}",
             params: {}.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        aggregate_failures do
          member_err = json['errors'].find { |e| e['field'] == 'member_id' }
          expect(member_err).to be_present
          expect(member_err['message']).to eq('requester_not_found')
        end
      end
    end
  end

  # ────────────────────────────────────────────
  # Nil description (nilify_blanks)
  # ────────────────────────────────────────────

  describe 'GET /api/v2/requester_groups/:id' do
    context 'when description is not provided' do
      it 'returns nil description for group created without description', testID: '61649131' do
        post '/api/v2/requester_groups',
             params: { name: "NoDescGroup #{SecureRandom.hex(4)}" }.to_json,
             headers: headers
        expect(response).to have_http_status(:ok)
        group_id = parsed_response.dig('requester_group', 'id')

        get "/api/v2/requester_groups/#{group_id}", headers: headers

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json.dig('requester_group', 'description')).to be_nil
      end
    end
  end
end
