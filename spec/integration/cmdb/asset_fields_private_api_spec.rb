# frozen_string_literal: true

HARDWARE_FIELDS = ['Warranty', 'Acquisition Date', 'Warranty Expiry Date', 'Domain', 'Asset State', 'Serial Number'].freeze
RDS_FIELDS = [
  'Hosted Zone ID', 'Maintenance Window', 'Auto Minor Version Upgrade',
  'Storage Type', 'Deletion Protection', 'Authentication Enabled'
].freeze
DEFAULT_FIELD_NAMES = %w[name ci_type_name location_name used_by department_name agent_name impact asset_tag group_name].freeze
DEFAULT_FIELD_LABELS = [
  'Display Name', 'Asset Type', 'Location', 'Used By', 'Department', 'Managed By', 'Impact', 'Asset Tag', 'Managed By Group'
].freeze

RSpec.describe 'API Asset Fields (Private)', type: :request do
  include Integration::Assets::AssetFieldsApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentApiHelper

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end
  let(:read_headers) { cookie_headers.except('CONTENT_TYPE') }

  before { @account.make_current }

  describe 'GET /api/_/asset-type-fields?field_type=type_fields' do
    it 'returns type fields with hardware and RDS ancestry and valid ids', testID: '61643949' do
      json = list_type_fields_index(headers: read_headers)

      expect(response).to have_http_status(:ok)
      expect(json).to have_key('type_fields')
      expect(json).to have_key('meta')
      expect(json['meta']).to have_key('type_fields_count')

      type_fields = json['type_fields']
      ids = type_fields.map { |f| f['type_field_id'] }
      labels = type_fields.map { |f| f['label'] }
      ancestries = type_fields.map { |f| f['ancestry'] }

      HARDWARE_FIELDS.each do |field|
        index = labels.index(field)
        expect(index).to be_present, "Expected label '#{field}' in type_fields"
        expect(ancestries[index]).to include('Hardware')
        expect(ids[index]).not_to eq(0)
        expect(ids[index]).not_to be_nil
      end

      RDS_FIELDS.each do |field|
        index = labels.index(field)
        expect(index).to be_present, "Expected label '#{field}' in type_fields"
        expect(ancestries[index]).to include('Cloud', 'Database', 'AWS RDS')
        expect(ids[index]).not_to eq(0)
        expect(ids[index]).not_to be_nil
      end

      expect(ids.size).to eq(labels.size)
      expect(ids.size).to eq(ids.uniq.size)
      expect(json['meta']['type_fields_count']).to eq(labels.size)
    end

    it 'returns type fields with pagination', testID: '61643957' do
      json_default = list_type_fields_index(headers: read_headers)
      expect(response).to have_http_status(:ok)

      page = 2
      per_page = 4
      json_param = list_type_fields_index(page: page, per_page: per_page, headers: read_headers)
      expect(response).to have_http_status(:ok)

      id_default = json_default['type_fields'].map { |f| f['type_field_id'] }
      label_default = json_default['type_fields'].map { |f| f['label'] }
      ancestry_default = json_default['type_fields'].map { |f| f['ancestry'] }

      id_param = json_param['type_fields'].map { |f| f['type_field_id'] }
      label_param = json_param['type_fields'].map { |f| f['label'] }
      ancestry_param = json_param['type_fields'].map { |f| f['ancestry'] }

      (0..(per_page - 1)).each do |i|
        expect(id_param[i]).to eq(id_default[i + per_page])
        expect(label_param[i]).to eq(label_default[i + per_page])
        expect(ancestry_param[i]).to eq(ancestry_default[i + per_page])
      end
      expect(json_param['meta']['type_fields_count']).to eq(json_default['meta']['type_fields_count'])
    end

    it 'returns 403 for agent without view_ci and 200 for agent with view_ci', testID: '61643958' do
      role_without_ci = create_role(
        name: "no_ci_#{SecureRandom.hex(4)}",
        role_type: 1,
        privileges: %w[manage_tickets],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      role_id = role_without_ci.dig('role', 'id')

      agent_res = create_agent(
        email: "agent_no_ci_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'NoCI',
        roles: [{ role_id: role_id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      agent_user_id = agent_res.dig('agent', 'id')

      agent_cookie = { 'HTTP_COOKIE' => generate_cookie(User.find(agent_user_id)) }
      agent_read_headers = read_headers.merge(agent_cookie)

      list_type_fields_index(headers: agent_read_headers)
      expect(response).to have_http_status(:forbidden)
      body = JSON.parse(response.body)
      expect(body['code']).to eq('access_denied')
      expect(body['message']).to be_present

      role_with_ci = create_role(
        name: "view_ci_#{SecureRandom.hex(4)}",
        role_type: 1,
        privileges: %w[manage_tickets view_ci],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      role_id = role_with_ci.dig('role', 'id')

      agent_res = create_agent(
        email: "agent_view_ci_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'ViewCI',
        roles: [{ role_id: role_id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      # Recalculate workspace privileges from roles and clear cache. The create-agent API
      # may save workspace_privileges before roles are assigned; without this, privilege?
      # returns false and the asset fields endpoint returns 403. See app/models/user/callbacks.rb
      # populate_privileges and spec/integration/ticket/related_tickets_parent_association_spec.rb.
      agent_user_id = agent_res.dig('agent', 'id')
      agent_user = User.find(agent_user_id)
      @account.make_current
      agent_user.populate_privileges
      agent_read_headers = {
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(agent_user)
      }

      json = list_type_fields_index(headers: agent_read_headers)

      expect(response).to have_http_status(:ok)
      expect(json).to have_key('type_fields')
      expect(json).to have_key('meta')
      ids = json['type_fields'].map { |f| f['type_field_id'] }
      labels = json['type_fields'].map { |f| f['label'] }
      ancestries = json['type_fields'].map { |f| f['ancestry'] }

      RDS_FIELDS.each do |field|
        index = labels.index(field)
        expect(index).to be_present, "Expected label '#{field}' in type_fields"
        expect(ancestries[index]).to include('Cloud', 'Database', 'AWS RDS')
        expect(ids[index]).not_to eq(0)
        expect(ids[index]).not_to be_nil
      end
      expect(ids.size).to eq(labels.size)
      expect(ids.size).to eq(ids.uniq.size)
      expect(json['meta']['type_fields_count']).to eq(labels.size)
    end
  end

  describe 'GET /api/_/asset-type-fields?field_type=default_fields' do
    it 'returns default fields with expected names and labels', testID: '61643950' do
      json = list_default_asset_fields_index(headers: read_headers)

      expect(response).to have_http_status(:ok)
      expect(json).to have_key('default_fields')

      names = json['default_fields'].map { |f| f['name'] }
      labels = json['default_fields'].map { |f| f['label'] }

      DEFAULT_FIELD_NAMES.each do |name|
        expect(names).to include(name)
      end
      DEFAULT_FIELD_LABELS.each do |label|
        expect(labels).to include(label)
      end
    end

    it 'returns default fields after update_default_fields', testID: '61643956' do
      update_default_asset_fields(
        default_fields: [{ 'name' => 'asset_tag', 'required' => false, 'is_unique' => false }],
        headers: cookie_headers
      )
      expect(response).to have_http_status(:ok)
      json = list_default_asset_fields_index(headers: read_headers)
      expect(response).to have_http_status(:ok)

      names = json['default_fields'].map { |f| f['name'] }
      labels = json['default_fields'].map { |f| f['label'] }

      DEFAULT_FIELD_NAMES.each do |name|
        expect(names).to include(name)
      end
      DEFAULT_FIELD_LABELS.each do |label|
        expect(labels).to include(label)
      end
    end
  end
end
