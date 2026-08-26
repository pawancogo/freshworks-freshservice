# frozen_string_literal: true

COMPONENT_TYPE_FIELDS = {
  'Processor' => %w[manufacturer cpu_speed no_of_cores model socket cores_per_socket logical_processor hyperthread],
  'Memory' => %w[socket capacity module_tag memory_type model manufacturer speed]
}.freeze

RSpec.describe 'ESM API V2 Asset Components', type: :request do
  include Integration::Assets::AssetsApiHelper
  include Integration::Assets::AssetTypeApiHelper
  include Integration::Assets::AssetAclHelper
  include Integration::Cmdb::ProductApiHelper
  include Integration::UserManagement::AgentGroupApiHelper

  before_all do
    @account = make_account_current
    seed_cmdb_data
  end

  let(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end
  let(:read_headers) { { 'Authorization' => generate_authorization_header(admin_user) } }
  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  before { @account.make_current }
  let(:group1) do
    create_agent_group(name: "ESM_Comp_Grp1_#{SecureRandom.hex(4)}", headers: headers)
    expect(response).to have_http_status(:created)
    JSON.parse(response.body).dig('group', 'id')
  end
  let(:group2) do
    create_agent_group(name: "ESM_Comp_Grp2_#{SecureRandom.hex(4)}", headers: headers)
    expect(response).to have_http_status(:created)
    JSON.parse(response.body).dig('group', 'id')
  end

  def create_test_asset(component_count: 0, component_types: ['Processor'], grp_id: nil)
    gid = grp_id || group1
    display_id = create_laptop_asset_display_id(gid)
    attach_component_batches(display_id, component_count, component_types) unless component_count.zero?
    display_id
  end

  # ────────────────────────────────────────────────────────────────
  # GET /api/v2/assets/:display_id/components — list components
  # ────────────────────────────────────────────────────────────────
  describe 'GET /api/v2/assets/:display_id/components' do
    it 'returns empty array for asset without any component', testID: '61643874' do
      display_id = create_test_asset(component_count: 0)

      list_asset_components(display_id: display_id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.key?('components')).to be true
      expect(body['components'].size).to eq(0)
    end

    it 'returns single component datum under single component type', testID: '61643875' do
      display_id = create_test_asset(component_count: 1)

      list_asset_components(display_id: display_id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['components'].size).to eq(1)
      expect(body['components'][0]['component_data'].size).to eq(1)
    end

    it 'returns multiple component data under single component type', testID: '61643876' do
      display_id = create_test_asset(component_count: 2)

      list_asset_components(display_id: display_id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['components'].size).to eq(1)
      expect(body['components'][0]['component_data'].size).to be > 1
    end

    it 'returns single component datum under multiple component types', testID: '61643877' do
      display_id = create_test_asset(component_count: 1, component_types: %w[Processor Memory], grp_id: group2)

      list_asset_components(display_id: display_id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['components'].size).to be > 1
      body['components'].each { |c| expect(c['component_data'].size).to eq(1) }
    end

    it 'returns multiple component data under multiple component types', testID: '61643878' do
      display_id = create_test_asset(component_count: 2, component_types: %w[Processor Memory], grp_id: group2)

      list_asset_components(display_id: display_id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['components'].size).to be > 1
      body['components'].each { |c| expect(c['component_data'].size).to be > 1 }
    end

    it 'returns components of a deleted asset', testID: '61643879' do
      display_id = create_test_asset(component_count: 2, component_types: %w[Processor Memory])
      delete_asset(display_id: display_id, headers: headers)

      list_asset_components(display_id: display_id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.key?('components')).to be true
      expect(body['components'].size).to be > 1
    end

    it 'returns components of a deleted and restored asset', testID: '61643880' do
      display_id = create_test_asset(component_count: 2, component_types: %w[Processor Memory])
      delete_asset(display_id: display_id, headers: headers)
      restore_asset(display_id: display_id, headers: headers)

      list_asset_components(display_id: display_id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.key?('components')).to be true
      expect(body['components'].size).to be > 1
    end

    it 'supports pagination', testID: '61643881' do
      display_id = create_test_asset(component_count: 3, component_types: %w[Processor Memory])

      list_asset_components(display_id: display_id, page: 0, per_page: 1, headers: read_headers)
      expect(response).to have_http_status(:bad_request)

      list_asset_components(display_id: display_id, page: 1, per_page: 1, headers: read_headers)
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['components'].size).to eq(1)
    end
  end

  # ────────────────────────────────────────────────────────────────
  # ACL: global access agent
  # ────────────────────────────────────────────────────────────────
  describe 'global access agent' do
    let(:global_view_role) { create_acl_role(@account, privileges: %i[manage_tickets edit_note_own view_ci], name_prefix: 'global_view_ci') }
    let(:global_user) { create_group_scoped_agent(@account, role: global_view_role, groups: []) }
    let(:global_headers) do
      { 'Authorization' => generate_authorization_header(global_user) }
    end

    it 'can view components of assets in group 1', testID: '61643882' do
      display_id = create_test_asset(component_count: 0, grp_id: group1)

      list_asset_components(display_id: display_id, headers: global_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.key?('components')).to be true
    end

    it 'can view components of assets in group 2', testID: '61643883' do
      display_id = create_test_asset(component_count: 0, grp_id: group2)

      list_asset_components(display_id: display_id, headers: global_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.key?('components')).to be true
    end
  end

  # ────────────────────────────────────────────────────────────────
  # ACL: group-scoped agent
  # ────────────────────────────────────────────────────────────────
  describe 'group-scoped agent' do
    let(:group_view_role) { create_acl_role(@account, privileges: %i[manage_tickets edit_note_own view_ci], name_prefix: 'group_view_ci') }
    let(:agent_group1) { create_group_scoped_agent(@account, role: group_view_role, groups: [group1]) }
    let(:agent_group2) { create_group_scoped_agent(@account, role: group_view_role, groups: [group2]) }
    let(:headers_g1) do
      { 'Authorization' => generate_authorization_header(agent_group1) }
    end
    let(:headers_g2) do
      { 'Authorization' => generate_authorization_header(agent_group2) }
    end

    it 'can view components of assets in own group (group 1 agent)', testID: '61643884' do
      display_id = create_test_asset(component_count: 0, grp_id: group1)

      list_asset_components(display_id: display_id, headers: headers_g1)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.key?('components')).to be true
    end

    it 'returns 403 for assets outside own group (group 1 agent)', testID: '61643885' do
      display_id = create_test_asset(component_count: 0, grp_id: group2)

      list_asset_components(display_id: display_id, headers: headers_g1)

      expect(response).to have_http_status(:forbidden)
    end

    it 'can view components of assets in own group (group 2 agent)', testID: '61643888' do
      display_id = create_test_asset(component_count: 0, grp_id: group2)

      list_asset_components(display_id: display_id, headers: headers_g2)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body.key?('components')).to be true
    end

    it 'returns 403 for assets outside own group (group 2 agent)', testID: '61643889' do
      display_id = create_test_asset(component_count: 0, grp_id: group1)

      list_asset_components(display_id: display_id, headers: headers_g2)

      expect(response).to have_http_status(:forbidden)
    end
  end

  # ────────────────────────────────────────────────────────────────
  # ACL: agent without view_ci privilege
  # ────────────────────────────────────────────────────────────────
  describe 'agent without view_ci' do
    let(:no_view_ci_role) { create_acl_role(@account, privileges: %i[manage_tickets edit_note_own], name_prefix: 'no_view_ci') }
    let(:restricted_user) { create_group_scoped_agent(@account, role: no_view_ci_role, groups: []) }
    let(:restricted_headers) do
      { 'Authorization' => generate_authorization_header(restricted_user) }
    end

    it 'returns 403 when listing asset components', testID: '61643886' do
      display_id = create_test_asset(component_count: 0)

      list_asset_components(display_id: display_id, headers: restricted_headers)

      expect(response).to have_http_status(:forbidden)
    end
  end

  # ────────────────────────────────────────────────────────────────
  # Component type field validation
  # ────────────────────────────────────────────────────────────────
  describe 'component type fields' do
    it 'returns expected fields for Processor component type', testID: '61643887' do
      display_id = create_test_asset(component_count: 1)

      list_asset_components(display_id: display_id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      body['components'].each do |comp|
        next unless comp['component_type'] == 'Processor'

        comp['component_data'].each do |data|
          expect(data.keys).to match_array(COMPONENT_TYPE_FIELDS['Processor'])
        end
      end
    end

    it 'returns expected fields for all component types on asset with multiple types', testID: '61674181' do
      display_id = create_test_asset(component_count: 1, component_types: %w[Processor Memory])

      list_asset_components(display_id: display_id, headers: read_headers)

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['components'].size).to be > 1
      body['components'].each do |comp|
        expected = COMPONENT_TYPE_FIELDS[comp['component_type']]
        next unless expected

        comp['component_data'].each do |data|
          expect(data.keys).to match_array(expected)
        end
      end
    end
  end

  private

  def create_laptop_asset_display_id(group_id)
    all_types = list_asset_types(per_page: 200, headers: cookie_headers)
    expect(response).to have_http_status(:ok)
    hardware_type = all_types['asset_types'].find { |at| at['name'] == 'Hardware' }
    laptop_api_type = all_types['asset_types'].find { |at| at['name'] == 'Laptop' }

    product_json = create_product(
      name: "esm_comp_prod_#{SecureRandom.hex(4)}",
      asset_type_id: laptop_api_type['id'],
      headers: cookie_headers
    )
    expect(response).to have_http_status(:created)
    product_id = product_json.dig('product', 'id')

    create_asset_v2(
      name: "Asset_#{SecureRandom.hex(4)}",
      asset_type_id: laptop_api_type['id'],
      group_id: group_id,
      type_fields: {
        "product_#{hardware_type['id']}" => product_id,
        "asset_state_#{hardware_type['id']}" => 'In Use'
      },
      headers: headers
    )
    expect(response).to have_http_status(:created)
    JSON.parse(response.body).dig('asset', 'display_id')
  end

  def attach_component_batches(display_id, component_count, component_types)
    component_types.each do |comp_type|
      batch = Array.new(component_count) { |i| component_data_for(comp_type, i) }
      create_asset_component(display_id: display_id, component_type: comp_type,
                             component_data: batch, headers: headers)
      expect(response).to have_http_status(:ok)
    end
  end

  def component_data_for(comp_type, index)
    case comp_type
    when 'Processor'
      { manufacturer: "Intel_#{index}", cpu_speed: '2.1 GHz', no_of_cores: '4',
        model: "Core_i7_#{index}", socket: '8', cores_per_socket: '2',
        logical_processor: '8', hyperthread: 'Yes' }
    when 'Memory'
      { socket: '4', capacity: '1 TB', module_tag: "Tag_#{index}",
        memory_type: 'SATA', model: "M210_#{index}", manufacturer: "Intel_#{index}",
        speed: '2100 RPM' }
    end
  end

  def seed_cmdb_data
    seed_ci_types unless @account.ci_types.exists?(label: 'Hardware')
    seed_config_item_sources unless Cmdb::ConfigItemSource.exists?(account_id: @account.id)
  end

  def seed_ci_types
    filter = Itil::FeatureConstants::FS_FIXTURES.select { |f| f =~ /^850_/ }
    SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, filter)
  end

  def seed_config_item_sources
    authors = Cmdb::CmdbHelper::AUTHORS_LABEL.values
    index = 0
    while index < authors.size
      author = authors[index]
      Cmdb::ConfigItemSource.find_or_create_by!(account_id: @account.id, value: author) do |src|
        src.default = 1
        src.position = index + 1
        src.visible = 1
      end
      index += 1
    end
  end
end
