# frozen_string_literal: true

RSpec.describe 'API Asset Type Fields', type: :request do
  include Integration::Assets::AssetTypeApiHelper
  include Integration::Assets::AssetFieldsApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:auth_headers) { { 'HTTP_COOKIE' => generate_cookie(admin_user) } }
  let(:all_asset_types) { list_asset_types(per_page: 200, headers: auth_headers)['asset_types'] }
  let(:laptop_type) { all_asset_types.find { |at| at['name'] == 'Laptop' } }
  let(:hardware_type) { all_asset_types.find { |at| at['name'] == 'Hardware' } }
  let(:custom_field_configs) do
    [
      { name_key: 'single_line', label: 'Single Line',  col_type: 'text',      column_name: 'string_ci_01',   field_type: 'custom_text' },
      { name_key: 'number',      label: 'Number',       col_type: 'number',    column_name: 'decimal_ci_01',  field_type: 'custom_number' },
      { name_key: 'paragraph',   label: 'Paragraph',    col_type: 'paragraph', column_name: 'text_ci_01',     field_type: 'custom_paragraph' },
      { name_key: 'date',        label: 'Date',         col_type: 'date',      column_name: 'datetime_ci_01', field_type: 'custom_date' },
      { name_key: 'dependent1',  label: 'Dependent',    col_type: 'dropdown',  column_name: 'string_ci_02',   field_type: 'nested_field' },
      { name_key: 'dropdown',    label: 'Dropdown',     col_type: 'dropdown',  column_name: 'string_ci_03',   field_type: 'custom_dropdown' },
      { name_key: 'checkbox',    label: 'Checkbox',     col_type: 'checkbox',  column_name: 'boolean_ci_01',  field_type: 'custom_checkbox' },
      { name_key: 'decimal',     label: 'Decimal',      col_type: 'decimal',   column_name: 'decimal_ci_02',  field_type: 'custom_number' }
    ]
  end

  before do
    @account = make_account_current
    enable_feature(:cmdb)
  end

  after do
    make_account_current do
      disable_feature(:cmdb)
    end
  end

  describe 'GET /api/_/asset_types/:id/fields' do
    it 'lists all fields of a default asset type (Laptop)', testID: '61649630' do
      json = list_asset_type_fields(asset_type_id: laptop_type['id'], headers: auth_headers)

      expect(response).to have_http_status(:ok)
      expect(extract_field_headers(json)).to contain_exactly('General', 'Assignment', 'Hardware', 'Cost', 'Computer', 'Laptop')
    end

    it 'returns General, Assignment, and custom section for root-level custom type', testID: '61649631' do
      root_name = "root_at_#{SecureRandom.hex(6)}"
      create_json = create_asset_type(name: root_name, headers: auth_headers)
      root_type_id = create_json.dig('asset_type', 'id')

      json = list_asset_type_fields(asset_type_id: root_type_id, headers: auth_headers)

      expect(response).to have_http_status(:ok)
      expect(extract_field_headers(json)).to contain_exactly('General', 'Assignment', root_name)
    end

    it 'returns custom fields in the response for a custom asset type', testID: '61649632' do
      custom_name = "custom_fields_at_#{SecureRandom.hex(6)}"
      create_json = create_asset_type(name: custom_name, headers: auth_headers)
      root_type_id = create_json.dig('asset_type', 'id')
      @account.make_current
      ci_type = @account.ci_types.find(root_type_id)

      idx = 0
      while idx < custom_field_configs.size
        cfg = custom_field_configs[idx]
        create(:ci_type_field,
               account: @account,
               ci_type: ci_type,
               name: "custom_#{cfg[:name_key]}_#{root_type_id}",
               label: cfg[:label],
               col_type: cfg[:col_type],
               column_name: cfg[:column_name],
               field_type: cfg[:field_type],
               table_name: "cmdb_ci_level_#{ci_type.ancestry_depth}_fields",
               position: idx + 1,
               required: false,
               deleted: false)
        idx += 1
      end

      json = list_asset_type_fields(asset_type_id: root_type_id, headers: auth_headers)

      expect(response).to have_http_status(:ok)
      custom_section = json['asset_type_fields'].find { |x| x['field_header'] == custom_name }
      expect(custom_section).to be_present
      custom_field_names = custom_section['fields'].map { |f| f['name'] }
      custom_field_configs.each do |cfg|
        expect(custom_field_names).to include("custom_#{cfg[:name_key]}_#{root_type_id}")
      end
    end

    it 'returns inherited field sections plus custom section for leaf-level type', testID: '61649633' do
      leaf_name = "leaf_at_#{SecureRandom.hex(6)}"
      create_json = create_asset_type(name: leaf_name, parent_asset_type_id: laptop_type['id'], headers: auth_headers)
      leaf_type_id = create_json.dig('asset_type', 'id')
      @account.make_current
      leaf_ci_type = @account.ci_types.find(leaf_type_id)

      idx = 0
      while idx < custom_field_configs.size
        cfg = custom_field_configs[idx]
        create(:ci_type_field,
               account: @account,
               ci_type: leaf_ci_type,
               name: "custom_#{cfg[:name_key]}_#{leaf_type_id}",
               label: cfg[:label],
               col_type: cfg[:col_type],
               column_name: cfg[:column_name],
               field_type: cfg[:field_type],
               table_name: "cmdb_ci_level_#{leaf_ci_type.ancestry_depth}_fields",
               position: idx + 1,
               required: false,
               deleted: false)
        idx += 1
      end

      json = list_asset_type_fields(asset_type_id: leaf_type_id, headers: auth_headers)

      expect(response).to have_http_status(:ok)
      expect(extract_field_headers(json)).to contain_exactly('General', 'Assignment', 'Hardware', 'Cost', 'Computer', 'Laptop', leaf_name)

      custom_section = json['asset_type_fields'].find { |x| x['field_header'] == leaf_name }
      expect(custom_section).to be_present
      custom_field_names = custom_section['fields'].map { |f| f['name'] }
      custom_field_configs.each do |cfg|
        expect(custom_field_names).to include("custom_#{cfg[:name_key]}_#{leaf_type_id}")
      end
    end

    it 'returns 404 for a deleted asset type', testID: '61649634' do
      create_json = create_asset_type(name: "deleted_at_#{SecureRandom.hex(6)}", headers: auth_headers)
      created_id = create_json.dig('asset_type', 'id')

      delete_asset_type(id: created_id, headers: auth_headers)
      expect(response).to have_http_status(:no_content)

      list_asset_type_fields(asset_type_id: created_id, headers: auth_headers)
      expect(response).to have_http_status(:not_found)
    end

    it 'returns cost, salvage, and depreciation grouped under Cost for hardware child types', testID: '61649635' do
      json = list_asset_type_fields(asset_type_id: laptop_type['id'], headers: auth_headers)

      expect(response).to have_http_status(:ok)
      cost_section = json['asset_type_fields'].find { |x| x['field_header'] == 'Cost' }
      cost_field_names = cost_section['fields'].map { |x| x['name'] }
      expect(cost_field_names).to include("cost_#{hardware_type['id']}", 'depreciation_id', 'salvage')
    end

    context 'with unauthorized user' do
      let(:restricted_role) do
        json = create_role(
          name: "no_ci_access_#{SecureRandom.hex(4)}",
          role_type: 2,
          privileges: [:manage_tickets],
          headers: auth_headers.merge('Content-Type' => 'application/json')
        )
        json.dig('role', 'id')
      end
      let(:restricted_agent_email) { "restricted_fields_#{SecureRandom.hex(4)}@freshservice.com" }
      let(:restricted_user) do
        create_agent!(
          email: restricted_agent_email,
          first_name: 'Restricted',
          roles: [{ role_id: restricted_role, assignment_scope: 'entire_helpdesk' }],
          headers: auth_headers.merge('Content-Type' => 'application/json')
        )
        User.find_by!(email: restricted_agent_email)
      end
      let(:restricted_headers) do
        { 'HTTP_COOKIE' => generate_cookie(restricted_user) }
      end

      it 'returns 403 for user without inventory access privilege', testID: '61649636' do
        json = list_asset_type_fields(asset_type_id: laptop_type['id'], headers: restricted_headers)

        expect(response).to have_http_status(:forbidden)
        expect(json['code']).to eq('access_denied')
      end
    end
  end

  def extract_field_headers(json)
    json['asset_type_fields'].map { |section| section['field_header'] }
  end
end
