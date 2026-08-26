# frozen_string_literal: true

ASSETS_V2_PATH = '/api/v2/assets'

RSpec.describe 'Asset ACL - Group Scoped Access', type: :request do
  include Integration::Assets::AssetAclHelper

  before_all do
    @account = make_account_current
    @account.clear_workspaces_from_cache
    Workspace.primary_workspace&.make_current

    @group1 = create_acl_group(@account, name: "Hardware Team #{SecureRandom.hex(4)}")
    @group2 = create_acl_group(@account, name: "Problem Mgmt Team #{SecureRandom.hex(4)}")

    @department = create_acl_department(@account)

    @view_edit_role = create_acl_role(@account,
      privileges: %i[view_ci manage_ci delete_ci manage_tickets edit_ticket_properties view_changes view_releases]
    )

    @agent_group1_only = create_group_scoped_agent(@account, role: @view_edit_role, groups: [@group1])
    @agent_both_groups = create_group_scoped_agent(@account, role: @view_edit_role, groups: [@group1, @group2])

    @asset1 = create_acl_asset(@account, name: "Asset1_#{SecureRandom.hex(4)}", group: @group1, department: @department)
    @asset2 = create_acl_asset(@account, name: "Asset2_#{SecureRandom.hex(4)}", group: @group1, department: @department)
    @asset3 = create_acl_asset(@account, name: "Asset3_#{SecureRandom.hex(4)}", group: @group1)
    @asset4 = create_acl_asset(@account, name: "Asset4_#{SecureRandom.hex(4)}", group: @group2, department: @department)
    @asset5 = create_acl_asset(@account, name: "Asset5_#{SecureRandom.hex(4)}", group: @group2, department: @department)
    @asset6 = create_acl_asset(@account, name: "Asset6_#{SecureRandom.hex(4)}", group: @group2)
  end

  let(:headers) { {} }

  # GET requests must not send Content-Type: application/json or Rails wrap_parameters
  # adds params["asset"], which the index action does not permit (400 invalid field).
  let(:agent_group1_headers) do
    headers.merge('Authorization' => generate_authorization_header(@agent_group1_only)).except('Content-Type')
  end

  let(:agent_both_groups_headers) do
    headers.merge('Authorization' => generate_authorization_header(@agent_both_groups)).except('Content-Type')
  end

  before do
    @account.make_current
    Workspace.primary_workspace&.make_current
  end

  describe 'GET /api/v2/assets (group-scoped ACL)' do
    it 'lists only assets from the agent member groups', testID: '61661233' do
      get ASSETS_V2_PATH, headers: agent_group1_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      asset_names = json['assets'].map { |a| a['name'] }

      expect(asset_names).to include(@asset1.name)
      expect(asset_names).to include(@asset2.name)
      expect(asset_names).not_to include(@asset4.name)
    end

    it 'lists assets from all member groups and verifies department scoping', testID: '61661234' do
      get ASSETS_V2_PATH, headers: agent_both_groups_headers

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)

      dept_assets = json['assets'].select { |a| a['department_id'] == @department.id }
      dept_names = dept_assets.map { |a| a['name'] }

      expect(dept_names).to include(@asset1.name)
      expect(dept_names).to include(@asset4.name)
      expect(dept_names).not_to include(@asset6.name)
    end
  end
end
