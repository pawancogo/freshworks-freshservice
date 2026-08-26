# frozen_string_literal: true

RSpec.describe 'API Asset Types', type: :request do
  include Integration::Assets::AssetTypeApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(admin_user) } }
  let(:all_asset_types) { list_asset_types(per_page: 200, headers: auth_headers)['asset_types'] }
  let(:hardware_type) { all_asset_types.find { |at| at['name'] == 'Hardware' } }
  let(:laptop_type) { all_asset_types.find { |at| at['name'] == 'Laptop' } }

  before do
    @account = make_account_current
    enable_feature(:cmdb)
  end

  after do
    make_account_current do
      disable_feature(:cmdb)
    end
  end

  # ── LIST ──────────────────────────────────────────

  describe 'GET /api/_/asset_types' do
    it 'lists all default asset types', testID: '61643452' do
      json = list_asset_types(per_page: 200, headers: auth_headers)

      expect(response).to have_http_status(:ok)
      names = json['asset_types'].map { |at| at['name'] }
      expect(names).to include('Hardware', 'Server', 'Unix Server')
    end

    it 'lists custom asset types alongside defaults', testID: '61643453' do
      custom_name_one = "custom_list_1_#{SecureRandom.hex(6)}"
      custom_name_two = "custom_list_2_#{SecureRandom.hex(6)}"
      create_asset_type(name: custom_name_one, parent_asset_type_id: hardware_type['id'], headers: auth_headers)
      create_asset_type(name: custom_name_two, parent_asset_type_id: laptop_type['id'], headers: auth_headers)

      json = list_asset_types(per_page: 200, headers: auth_headers)

      expect(response).to have_http_status(:ok)
      names = json['asset_types'].map { |at| at['name'] }
      expect(names).to include(custom_name_one, custom_name_two)
    end

    it 'does not list a deleted asset type', testID: '61643455' do
      create_json = create_asset_type(name: "deletable_#{SecureRandom.hex(6)}", headers: auth_headers)
      created_id = create_json.dig('asset_type', 'id')

      delete_asset_type(id: created_id, headers: auth_headers)
      expect(response).to have_http_status(:no_content)

      json = list_asset_types(per_page: 200, headers: auth_headers)

      expect(response).to have_http_status(:ok)
      ids = json['asset_types'].map { |at| at['id'] }
      expect(ids).not_to include(created_id)
    end

    context 'with unauthorized user' do
      let(:restricted_role) do
        json = create_role(
          name: "no_ci_#{SecureRandom.hex(4)}",
          role_type: 2,
          privileges: [:manage_tickets],
          headers: auth_headers.merge('Content-Type' => 'application/json')
        )
        json.dig('role', 'id')
      end
      let(:restricted_agent_email) { "restricted_ci_#{SecureRandom.hex(4)}@freshservice.com" }
      let(:restricted_user) do
        create_agent!(
          email: restricted_agent_email,
          first_name: 'Restricted',
          roles: [{ role_id: restricted_role, assignment_scope: 'entire_helpdesk' }],
          headers: auth_headers.merge('Content-Type' => 'application/json')
        )
        User.find_by!(email: restricted_agent_email)
      end
      let(:restricted_headers) { { 'HTTP_COOKIE' => generate_cookie(restricted_user) } }

      it 'returns 403 for user without inventory access privilege', testID: '61643454' do
        json = list_asset_types(headers: restricted_headers)

        expect(response).to have_http_status(:forbidden)
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end
    end
  end

  # ── CREATE ────────────────────────────────────────

  describe 'POST /api/_/asset_types' do
    it 'creates an asset type at root level (level 0)', testID: '61643456' do
      type_name = "root_level_0_#{SecureRandom.hex(6)}"
      json = create_asset_type(name: type_name, headers: auth_headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('asset_type', 'name')).to eq(type_name)
    end

    it 'creates an asset type at level 1 under Hardware', testID: '61643457' do
      type_name = "child_level_1_#{SecureRandom.hex(6)}"
      json = create_asset_type(name: type_name, parent_asset_type_id: hardware_type['id'], headers: auth_headers)

      expect(response).to have_http_status(:created)
      expect(json.dig('asset_type', 'name')).to eq(type_name)
    end

    it 'returns error when creating more than 5 root-level custom types', testID: '61643458' do
      5.times { |i| create_asset_type(name: "root_limit_#{i}_#{SecureRandom.hex(4)}", headers: auth_headers) }

      json = create_asset_type(name: "root_limit_6_#{SecureRandom.hex(4)}", headers: auth_headers)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'message')).to eq('Cannot add more than 5 custom Asset types at root level.')
    end

    it 'returns error when creating at depth exceeding 5 levels', testID: '61643459' do
      level_0_id = create_asset_type(name: "depth_0_#{SecureRandom.hex(4)}", headers: auth_headers).dig('asset_type', 'id')
      level_1_id = create_asset_type(name: "depth_1_#{SecureRandom.hex(4)}", parent_asset_type_id: level_0_id, headers: auth_headers).dig('asset_type', 'id')
      level_2_id = create_asset_type(name: "depth_2_#{SecureRandom.hex(4)}", parent_asset_type_id: level_1_id, headers: auth_headers).dig('asset_type', 'id')
      level_3_id = create_asset_type(name: "depth_3_#{SecureRandom.hex(4)}", parent_asset_type_id: level_2_id, headers: auth_headers).dig('asset_type', 'id')
      level_4_id = create_asset_type(name: "depth_4_#{SecureRandom.hex(4)}", parent_asset_type_id: level_3_id, headers: auth_headers).dig('asset_type', 'id')

      json = create_asset_type(name: "depth_5_#{SecureRandom.hex(4)}", parent_asset_type_id: level_4_id, headers: auth_headers)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'message')).to eq('We allow only 5 levels.')
    end

    it 'returns error when creating with a duplicate name', testID: '61643460' do
      dup_name = "dup_name_#{SecureRandom.hex(6)}"
      create_asset_type(name: dup_name, headers: auth_headers)
      expect(response).to have_http_status(:created)

      json = create_asset_type(name: dup_name, headers: auth_headers)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('name')
      expect(json.dig('errors', 0, 'message')).to eq('Name has already been taken')
    end

    it 'returns error when name is blank', testID: '61643461' do
      json = create_asset_type(name: '', headers: auth_headers)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('name')
      expect(json.dig('errors', 0, 'message')).to eq('It should not be blank as this is a mandatory field')
    end

    it 'returns error for invalid parent_asset_type_id', testID: '61643462' do
      json = create_asset_type(name: "bad_parent_#{SecureRandom.hex(6)}", parent_asset_type_id: rand(100_000_000..999_999_999), headers: auth_headers)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('parent_asset_type_id')
      expect(json.dig('errors', 0, 'message')).to eq('invalid parent asset type id')
    end
  end

  # ── SHOW ──────────────────────────────────────────

  describe 'GET /api/_/asset_types/:id' do
    it 'returns asset type details by ID', testID: '61643463' do
      type_name = "viewable_#{SecureRandom.hex(6)}"
      created_id = create_asset_type(name: type_name, parent_asset_type_id: hardware_type['id'], headers: auth_headers).dig('asset_type', 'id')

      json = view_asset_type(id: created_id, headers: auth_headers)

      expect(response).to have_http_status(:ok)
      expect(json.dig('asset_type', 'name')).to eq(type_name)
    end
  end

  # ── UPDATE ────────────────────────────────────────

  describe 'PUT /api/_/asset_types/:id' do
    it 'updates name and description of a root-level custom type', testID: '61643464' do
      created_id = create_asset_type(name: "updatable_#{SecureRandom.hex(6)}", headers: auth_headers).dig('asset_type', 'id')

      json = update_asset_type(id: created_id, name: 'updated_name', description: 'updated description', headers: auth_headers)

      expect(response).to have_http_status(:ok)
      expect(json.dig('asset_type', 'name')).to eq('updated_name')
      expect(json.dig('asset_type', 'description')).to eq('updated description')
    end

    it 'updates name of a child-level custom type', testID: '61643465' do
      created_id = create_asset_type(name: "child_updatable_#{SecureRandom.hex(6)}", parent_asset_type_id: hardware_type['id'], headers: auth_headers).dig('asset_type', 'id')

      json = update_asset_type(id: created_id, name: 'name_updated', headers: auth_headers)

      expect(response).to have_http_status(:ok)
      expect(json.dig('asset_type', 'name')).to eq('name_updated')
    end

    it 'returns error when trying to update parent_asset_type_id', testID: '61643466' do
      created_id = create_asset_type(name: "no_reparent_#{SecureRandom.hex(6)}", parent_asset_type_id: hardware_type['id'], headers: auth_headers).dig('asset_type', 'id')

      json = update_asset_type(id: created_id, name: 'reparent_attempt', headers: auth_headers, parent_asset_type_id: laptop_type['id'])

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('parent_asset_type_id')
      expect(json.dig('errors', 0, 'message')).to eq('Unexpected/invalid field in request')
    end

    it 'returns error when trying to disable a custom asset type', testID: '61643468' do
      created_id = create_asset_type(name: "no_disable_#{SecureRandom.hex(6)}", headers: auth_headers).dig('asset_type', 'id')

      json = update_asset_type(id: created_id, visible: 'false', headers: auth_headers)

      expect(response).to have_http_status(:bad_request)
      expect(json.dig('errors', 0, 'field')).to eq('id')
      expect(json.dig('errors', 0, 'message')).to eq('Custom asset types cannot be disabled/enabled')
    end
  end

  # ── DELETE ────────────────────────────────────────

  describe 'DELETE /api/_/asset_types/:id' do
    it 'deletes a custom asset type', testID: '61643467' do
      created_id = create_asset_type(
        name: "deletable_#{SecureRandom.hex(6)}",
        parent_asset_type_id: hardware_type['id'],
        headers: auth_headers
      ).dig('asset_type', 'id')

      delete_asset_type(id: created_id, headers: auth_headers)

      expect(response).to have_http_status(:no_content)
    end
  end

  # ── SUBTYPES ──────────────────────────────────────

  describe 'GET /api/_/asset_types/subtypes' do
    it 'lists child subtypes for Services root by ref_id', testID: '61643469' do
      services_id = all_asset_types.find { |at| at['name'] == 'Services' }['id']
      services_root_ref_id = Cmdb::CiType.find(services_id).ref_id

      json = list_asset_type_subtypes(ref_id: services_root_ref_id, headers: auth_headers)

      expect(response).to have_http_status(:ok)
      expect(json['asset_types']).to be_an(Array)
      expect(json['asset_types'].size).to eq(8)
    end

    it 'returns validation error when ref_id is not provided', testID: '61643470' do
      get '/api/_/asset_types/subtypes', headers: auth_headers

      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      expect(json.dig('errors', 0, 'field')).to eq('ref_id')
      expect(json.dig('errors', 0, 'message')).to eq('This field cannot be empty')
      expect(json.dig('errors', 0, 'code')).to eq('missing_field')
    end
  end
end
