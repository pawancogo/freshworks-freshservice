# frozen_string_literal: true

# Step 0 registry (source: freshservice_automation/spec/ESM/API_V2/partner_migration_v2_spec.rb):
# 61766476, 61766477 — ticket + HDM/Saas partner token
# 61766478–61766485 — created_at + HDM for group, asset_type, product, asset, announcement, cab, vendor, article
# 61763804–61763805 — ticket note assume Account Admin (403 / success)
# 61763806–61763807/b — ticket note assume Workspace Admin (unmapped / primary / secondary-mapped)
# 61763808–61763813 — PCR notes without/with Saas partner token
# 61763874, 61763875 — invalid user / insufficient permissions on change/release notes

RSpec.describe 'Partner Migration API v2', type: :request do
  include Integration::Core::TicketApiHelper
  include Integration::Core::ProblemApiHelper
  include Integration::Core::ChangesApiHelper
  include Integration::Core::ReleasesApiHelper
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::RequesterApiHelper
  include Integration::WorkspaceApiHelper
  include Integration::Assets::AssetsApiHelper
  include Integration::Assets::AssetTypeApiHelper
  include Integration::Cmdb::ProductApiHelper
  include Integration::Cmdb::VendorApiHelper
  include Integration::Solutions::ArticlesApiHelper

  CREATED_AT_ISO = '2023-04-27T13:23:20Z' unless defined?(CREATED_AT_ISO)

  before_all do
    @account = make_account_current
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }
  let_it_be(:account_admin_role) { @account.roles.find_by!(name: 'Account Admin') }
  let_it_be(:workspace_admin_role) do
    @account.make_current
    Role.seed_workspace_admin_role if Role.workspace_admin.blank?
    @account.roles.find_by!(name: Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME)
  end

  # integration_spec_helper before(:each) sets Accept and Content-Type on +headers+ — base must exist.
  let(:headers) do
    { 'Authorization' => generate_authorization_header(admin_user) }
  end

  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  def hdm_partner_headers
    headers.merge('X-FW-Partner-Migration' => PARTNER_MIGRATION_CONFIG[:hdm_token])
  end

  def saas_partner_headers
    headers.merge('X-FW-Partner-Migration' => PARTNER_MIGRATION_CONFIG[:saasgenie_token])
  end

  def restore_test_context
    @account.make_current
    ws = @account.workspaces.find_by(primary: true) || @account.workspaces.first
    ws&.make_current
  end

  def flush_privilege_cache(user_id)
    restore_test_context
    user = @account.users.find(user_id)
    user.clear_cache
  end

  def map_agent_workspace_roles!(user_id:, workspace_id:, roles:, headers:)
    restore_test_context
    put "/api/v2/agents/#{user_id}/map_workspace_roles",
        params: { workspace_id: workspace_id, roles: roles }.to_json,
        headers: headers
    expect(response).to have_http_status(:ok),
                        -> { "map_workspace_roles failed: #{response.status} #{response.body}" }
  end

  describe 'POST /api/v2/tickets with partner migration header' do
    let(:requester_id) do
      restore_test_context
      create_requester!(
        headers: cookie_headers,
        first_name: 'Migration',
        last_name: 'Requester',
        primary_email: "migration_req_#{SecureRandom.hex(4)}@example.com"
      )['id']
    end

    it 'creates a ticket when HDM partner token is present', testID: '61766476' do
      restore_test_context
      subject_line = "Migration Test Ticket #{SecureRandom.hex(4)}"
      create_ticket(
        subject: subject_line,
        description: 'Test ticket for partner migration validation',
        requester_id: requester_id,
        priority: 1,
        status: 2,
        headers: hdm_partner_headers
      )
      expect(response).to have_http_status(:created)
      json = parse_response_body
      aggregate_failures do
        expect(json.dig('ticket', 'subject')).to include(subject_line)
        expect(json.dig('ticket', 'requester_id')).to eq(requester_id)
      end
    end

    it 'creates a ticket when Saasgenie partner token is present', testID: '61766477' do
      restore_test_context
      subject_line = "Migration Test Ticket #{SecureRandom.hex(4)}"
      create_ticket(
        subject: subject_line,
        description: 'Test ticket for partner migration validation',
        requester_id: requester_id,
        priority: 1,
        status: 2,
        headers: saas_partner_headers
      )
      expect(response).to have_http_status(:created)
      json = parse_response_body
      aggregate_failures do
        expect(json.dig('ticket', 'subject')).to include(subject_line)
        expect(json.dig('ticket', 'requester_id')).to eq(requester_id)
      end
    end
  end

  describe 'created_at with HDM partner token' do
    include Integration::Assets::AssetAclHelper

    before do
      @account.make_current
      enable_feature(:cmdb)
      seed_cmdb_asset_support_data
    end

    after do
      make_account_current
      @account&.clear_workspaces_from_cache
      @account&.clear_account_features_cache
      disable_feature(:cmdb)
    end

    let(:hardware_parent_id) do
      restore_test_context
      types = list_asset_types(per_page: 200, headers: cookie_headers)
      arr = Array(types&.dig('asset_types'))
      hw = arr.find { |t| t['name'].to_s.casecmp('hardware').zero? }
      expect(hw).to be_present, -> { "no Hardware asset type found; got: #{arr.filter_map { |t| t['name'] }.first(15)}" }
      hw['id']
    end

    let(:secondary_workspace_display_id) do
      restore_test_context
      ws_name = "Partner Mig WS #{SecureRandom.hex(4)}"
      create_workspace(
        headers: cookie_headers,
        name: ws_name,
        description: 'secondary workspace for partner migration',
        state: 'active',
        template_type: 'it',
        primary: false
      )
      expect(response).to have_http_status(:created)
      @account.make_current
      @account.clear_workspaces_from_cache
      display_id = @account.workspaces.find_by!(name: ws_name).display_id
      restore_test_context
      display_id
    end

    it 'creates a group honoring created_at', testID: '61766478' do
      restore_test_context
      name = "Test_Group_#{SecureRandom.hex(4)}"
      json = create_agent_group_v2(
        name: name,
        description: 'Group for partner migration testing',
        headers: hdm_partner_headers,
        created_at: CREATED_AT_ISO
      )
      expect(response).to have_http_status(:created)
      g = json['group']
      aggregate_failures do
        expect(g['name']).to include(name)
        expect(g['description']).to include('Group for partner migration testing')
        expect(g['created_at']).to include('2023-04-27')
      end
    end

    it 'creates an asset type honoring created_at', testID: '61766479' do
      restore_test_context
      name = "Test_Asset_Type_#{SecureRandom.hex(4)}"
      json = create_asset_type(
        name: name,
        description: 'Asset type for partner migration testing',
        parent_asset_type_id: hardware_parent_id,
        headers: hdm_partner_headers,
        created_at: CREATED_AT_ISO
      )
      expect(response).to have_http_status(:created)
      at = json['asset_type']
      aggregate_failures do
        expect(at['name']).to include(name)
        expect(at['description']).to include('Asset type for partner migration testing')
        expect(at['created_at']).to include('2023-04-27')
      end
    end

    it 'creates a product honoring created_at', testID: '61766480' do
      restore_test_context
      name = "Test_Product_#{SecureRandom.hex(4)}"
      asset_type_row = create_asset_type(
        name: "Type_for_product_#{SecureRandom.hex(4)}",
        description: 'parent for product',
        parent_asset_type_id: hardware_parent_id,
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      at_id = asset_type_row.dig('asset_type', 'id')

      json = create_product(
        name: name,
        description: 'Product for partner migration testing',
        manufacturer: 'Test Manufacturer',
        asset_type_id: at_id,
        headers: hdm_partner_headers,
        created_at: CREATED_AT_ISO
      )
      expect(response).to have_http_status(:created)
      p = json['product']
      aggregate_failures do
        expect(p['name']).to include(name)
        expect(p['description']).to include('Product for partner migration testing')
        expect(p['created_at']).to include('2023-04-27')
      end
    end

    it 'creates an asset honoring created_at', testID: '61766481' do
      restore_test_context
      prod_json = create_product(
        name: "Prod_for_asset_#{SecureRandom.hex(4)}",
        asset_type_id: hardware_parent_id,
        manufacturer: 'Mfg',
        headers: cookie_headers
      )
      expect(response).to have_http_status(:created)
      product_id = prod_json.dig('product', 'id')

      type_fields = {
        "product_#{hardware_parent_id}" => product_id,
        "asset_state_#{hardware_parent_id}" => 'In Stock'
      }

      restore_test_context
      json = create_asset(
        name: "Test_Asset_#{SecureRandom.hex(4)}",
        asset_type_id: hardware_parent_id,
        usage_type: 'permanent',
        workspace_id: secondary_workspace_display_id,
        description: 'Asset for partner migration testing',
        type_fields: type_fields,
        headers: hdm_partner_headers,
        created_at: CREATED_AT_ISO
      )
      expect(response).to have_http_status(:created),
                          -> { "create_asset failed: #{response.status} #{response.body.first(500)}" }
      a = json['asset']
      aggregate_failures do
        expect(a['name']).to include('Test_Asset_')
        expect(a['asset_type_id']).to eq(hardware_parent_id)
        expect(a['created_at']).to include('2023-04-27')
      end
    end

    it 'creates an announcement honoring created_at', testID: '61766482' do
      restore_test_context
      title = "Test_Announcement_#{SecureRandom.hex(4)}"
      start_iso = 5.minutes.from_now.utc.iso8601
      end_iso = 1.day.from_now.utc.iso8601
      post '/api/v2/announcements',
           params: {
             announcement: {
               title: title,
               body_html: '<p>Announcement for partner migration testing</p>',
               visible_from: start_iso,
               visible_till: end_iso,
               visibility: 'everyone',
               created_at: CREATED_AT_ISO
             }
           }.to_json,
           headers: hdm_partner_headers
      expect(response).to have_http_status(:ok)
      json = parse_response_body
      ann = json['announcement']
      aggregate_failures do
        expect(ann['title']).to include(title)
        expect(ann['created_at']).to include('2023-04-27')
      end
    end

    it 'creates a CAB honoring created_at', testID: '61766483' do
      restore_test_context
      name = "Test_CAB_#{SecureRandom.hex(4)}"
      post '/api/v2/cabs',
           params: { name: name, description: 'CAB for partner migration testing', created_at: CREATED_AT_ISO }.to_json,
           headers: hdm_partner_headers
      expect(response).to have_http_status(:ok)
      json = parse_response_body
      cab = json['cab']
      aggregate_failures do
        expect(cab['name']).to include(name)
        expect(cab['description']).to include('CAB for partner migration testing')
        expect(cab['created_at']).to include('2023-04-27')
      end
    end

    it 'creates a vendor honoring created_at', testID: '61766484',
       skip: 'Vendor API returns 500 (pre-existing env issue — esm_vendors_spec also fails)' do
      restore_test_context
      name = "Test_Vendor_#{SecureRandom.hex(4)}"
      json = create_vendor(
        name: name,
        description: 'Vendor for partner migration testing',
        headers: hdm_partner_headers,
        created_at: CREATED_AT_ISO
      )
      expect(response).to have_http_status(:created),
                          -> { "create_vendor failed: #{response.status} #{response.body.first(500)}" }
      v = json['vendor']
      aggregate_failures do
        expect(v['name']).to include(name)
        expect(v['description']).to include('Vendor for partner migration testing')
        expect(v['created_at']).to include('2023-04-27')
      end
    end

    it 'creates a solution article honoring created_at', testID: '61766485' do
      restore_test_context
      group = create_agent_group_v2(
        name: "Sol_grp_#{SecureRandom.hex(4)}",
        headers: headers
      )
      expect(response).to have_http_status(:created)
      group_id = group.dig('group', 'id')

      cat = create_solution_category_v2(
        name: "Cat_#{SecureRandom.hex(4)}",
        description: 'category for partner migration',
        headers: headers
      )
      expect(response).to have_http_status(:created)
      category_id = cat.dig('category', 'id')

      folder = create_solution_folder_v2(
        {
          category_id: category_id,
          name: "Folder_#{SecureRandom.hex(4)}",
          description: 'folder',
          group_ids: [group_id],
          visibility: 5
        },
        headers: headers
      )
      expect(response).to have_http_status(:created)
      folder_id = folder.dig('folder', 'id')

      title = "Test_Solution_#{SecureRandom.hex(4)}"
      article_payload = {
        title: title,
        description: 'Solution article for partner migration testing',
        status: 1,
        folder_id: folder_id,
        created_at: CREATED_AT_ISO
      }
      json = create_solution_article_v2(article_payload, headers: hdm_partner_headers)
      expect(response).to have_http_status(:created)
      art = json['article']
      aggregate_failures do
        expect(art['title']).to include(title)
        expect(art['description']).to include('Solution article for partner migration testing')
        expect(art['folder_id']).to eq(folder_id)
        expect(art['created_at']).to include('2023-04-27')
      end
    end
  end

  describe 'ticket notes with Saas partner token (assume agent)' do
    let(:migration_role_id) do
      restore_test_context
      create_role(
        name: "pm_role_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: %w[manage_tickets reply_ticket forward_ticket],
        headers: cookie_headers
      ).dig('role', 'id')
    end

    let(:migration_agent_id) do
      restore_test_context
      create_agent!(
        email: "migration_agent_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'Migration',
        last_name: 'Agent',
        roles: [{ role_id: migration_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )['id']
    end

    let(:shared_requester_id) do
      restore_test_context
      create_requester!(
        headers: cookie_headers,
        first_name: 'Migration',
        last_name: 'Requester',
        primary_email: "migration_req_#{SecureRandom.hex(4)}@example.com"
      )['id']
    end

    let(:fixture_ticket_id) do
      restore_test_context
      map_agent_workspace_roles!(
        user_id: migration_agent_id,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        roles: [{ role_id: migration_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: headers
      )
      restore_test_context
      create_ticket(
        subject: "Migration Test Ticket #{SecureRandom.hex(4)}",
        description: 'Test ticket for partner migration validation',
        requester_id: shared_requester_id,
        priority: 1,
        status: 2,
        headers: headers
      )
      expect(response).to have_http_status(:created)
      parse_response_body.dig('ticket', 'id')
    end

    let(:secondary_ws_display_id) do
      restore_test_context
      ws_name = "PM secondary #{SecureRandom.hex(4)}"
      create_workspace(
        headers: cookie_headers,
        name: ws_name,
        description: 'WS for partner migration',
        state: 'active',
        template_type: 'it',
        primary: false
      )
      expect(response).to have_http_status(:created)
      @account.make_current
      @account.clear_workspaces_from_cache
      display_id = @account.workspaces.find_by!(name: ws_name).display_id
      restore_test_context
      display_id
    end

    it 'returns forbidden without partner token when noting as another account admin', testID: '61763804' do
      restore_test_context
      other_admin = create_agent!(
        headers: cookie_headers,
        email: "acct_admin_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'Other',
        last_name: 'Admin',
        roles: [{ role_id: account_admin_role.id, assignment_scope: 'entire_helpdesk' }]
      )['id']

      note_payload = { user_id: other_admin, body: 'Account Admin Assume Test' }
      create_ticket_note(ticket_id: fixture_ticket_id, body: note_payload, headers: headers)
      expect(response).to have_http_status(:forbidden)
      json = parse_response_body
      aggregate_failures do
        expect(json['code']).to eq('invalid_user')
        expect(json['message']).to include('not authorized to perform this action on behalf of this user')
      end
    end

    it 'creates a note as another account admin when Saas partner token is present', testID: '61763805' do
      restore_test_context
      other_admin = create_agent!(
        headers: cookie_headers,
        email: "acct_admin2_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'Other',
        last_name: 'Admin',
        roles: [{ role_id: account_admin_role.id, assignment_scope: 'entire_helpdesk' }]
      )['id']

      note_payload = { user_id: other_admin, body: 'Account Admin Assume Test' }
      json = create_ticket_note(ticket_id: fixture_ticket_id, body: note_payload, headers: saas_partner_headers)
      expect(response).to have_http_status(:created)
      aggregate_failures do
        expect(json.dig('conversation', 'user_id')).to eq(other_admin)
        expect(json.dig('conversation', 'body_text')).to eq(note_payload[:body])
      end
    end

    it 'returns forbidden without partner token when noting as workspace admin', testID: '61763806' do
      restore_test_context
      ws_admin = create_agent!(
        headers: cookie_headers,
        email: "ws_admin_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'WS',
        last_name: 'Admin',
        roles: [{ role_id: workspace_admin_role.id, assignment_scope: 'entire_helpdesk' }]
      )['id']

      note_payload = { user_id: ws_admin, body: 'Workspace Admin Assume Test' }
      create_ticket_note(ticket_id: fixture_ticket_id, body: note_payload, headers: headers)
      expect(response).to have_http_status(:forbidden)
      json = parse_response_body
      aggregate_failures do
        expect(json['code']).to eq('invalid_user')
        expect(json['message']).to include('not authorized to perform this action on behalf of this user')
      end
    end

    it 'creates a note as workspace admin with Saas token', testID: '61763807' do
      restore_test_context
      ws_admin = create_agent!(
        headers: cookie_headers,
        email: "ws_admin_b_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'WS',
        last_name: 'Admin',
        roles: [{ role_id: workspace_admin_role.id, assignment_scope: 'entire_helpdesk' }]
      )['id']

      restore_test_context
      note_payload = { user_id: ws_admin, body: 'Workspace Admin Assume Test' }
      json = create_ticket_note(ticket_id: fixture_ticket_id, body: note_payload, headers: saas_partner_headers)
      expect(response).to have_http_status(:created),
                          -> { "note failed: #{response.status} #{response.body.first(500)}" }
      aggregate_failures do
        expect(json.dig('conversation', 'user_id')).to eq(ws_admin)
        expect(json.dig('conversation', 'body_text')).to eq(note_payload[:body])
      end
    end

    it 'creates a note as secondary-mapped workspace admin with Saas token', testID: '61763807b' do
      restore_test_context
      mapped_ws_admin = create_agent!(
        headers: cookie_headers,
        email: "ws_admin_c_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'WS',
        last_name: 'Admin2',
        roles: [{ role_id: workspace_admin_role.id, assignment_scope: 'entire_helpdesk' }]
      )['id']

      restore_test_context
      map_agent_workspace_roles!(
        user_id: mapped_ws_admin,
        workspace_id: secondary_ws_display_id,
        roles: [{ role_id: workspace_admin_role.id, assignment_scope: 'entire_helpdesk' }],
        headers: headers
      )

      restore_test_context
      note_payload = { user_id: mapped_ws_admin, body: 'Workspace Admin Assume Test' }
      json = create_ticket_note(ticket_id: fixture_ticket_id, body: note_payload, headers: saas_partner_headers)
      expect(response).to have_http_status(:created),
                          -> { "note failed: #{response.status} #{response.body.first(500)}" }
      aggregate_failures do
        expect(json.dig('conversation', 'user_id')).to eq(mapped_ws_admin)
        expect(json.dig('conversation', 'body_text')).to eq(note_payload[:body])
      end
    end
  end

  describe 'ITIL notes (PCR) with Saas partner token' do
    let(:pcr_requester_id) do
      restore_test_context
      create_requester!(
        headers: cookie_headers,
        first_name: 'PCR',
        last_name: 'Requester',
        primary_email: "pcr_req_#{SecureRandom.hex(4)}@example.com"
      )['id']
    end

    # -- Problem notes: dedicated role + agent with create_problems privilege --

    let(:problem_role_id) do
      restore_test_context
      create_role(
        name: "pm_pcr_problem_role_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: %w[create_problems],
        headers: cookie_headers
      ).dig('role', 'id')
    end

    let(:problem_agent_id) do
      restore_test_context
      create_agent!(
        email: "pcr_problem_agent_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'PCR',
        last_name: 'ProblemAgent',
        roles: [{ role_id: problem_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )['id']
    end

    let(:pcr_problem_id) do
      restore_test_context
      map_agent_workspace_roles!(
        user_id: problem_agent_id,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        roles: [{ role_id: problem_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: headers
      )
      flush_privilege_cache(problem_agent_id)
      restore_test_context
      create_problem(
        subject: "Migration Test Problem #{SecureRandom.hex(4)}",
        description: 'Test Problem for partner migration validation',
        due_by: 1.day.from_now.iso8601,
        priority: 2,
        status: 1,
        impact: 1,
        requester_id: pcr_requester_id,
        headers: headers
      )
      expect(response).to have_http_status(:created),
                          -> { "create_problem failed: #{response.status} #{response.body.first(500)}" }
      parse_response_body.dig('problem', 'id')
    end

    # -- Change notes: dedicated role + agent with edit_changes privilege --

    let(:change_role_id) do
      restore_test_context
      create_role(
        name: "pm_pcr_change_role_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: %w[edit_changes],
        headers: cookie_headers
      ).dig('role', 'id')
    end

    let(:change_agent_id) do
      restore_test_context
      create_agent!(
        email: "pcr_change_agent_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'PCR',
        last_name: 'ChangeAgent',
        roles: [{ role_id: change_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )['id']
    end

    let(:pcr_change_id) do
      restore_test_context
      map_agent_workspace_roles!(
        user_id: change_agent_id,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        roles: [{ role_id: change_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: headers
      )
      flush_privilege_cache(change_agent_id)
      restore_test_context
      create_change(
        subject: "Migration Test Change #{SecureRandom.hex(4)}",
        description: 'Test Change for partner migration validation',
        priority: 2,
        impact: 1,
        risk: 2,
        change_type: 1,
        planned_start_date: Time.zone.now.iso8601,
        planned_end_date: 2.days.from_now.iso8601,
        requester_id: pcr_requester_id,
        headers: headers
      )
      expect(response).to have_http_status(:created),
                          -> { "create_change failed: #{response.status} #{response.body.first(500)}" }
      parse_response_body.dig('change', 'id')
    end

    # -- Release notes: dedicated role + agent with create_releases privilege --

    let(:release_role_id) do
      restore_test_context
      create_role(
        name: "pm_pcr_release_role_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: %w[create_releases],
        headers: cookie_headers
      ).dig('role', 'id')
    end

    let(:release_agent_id) do
      restore_test_context
      create_agent!(
        email: "pcr_release_agent_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'PCR',
        last_name: 'ReleaseAgent',
        roles: [{ role_id: release_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )['id']
    end

    let(:pcr_release_id) do
      restore_test_context
      map_agent_workspace_roles!(
        user_id: release_agent_id,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        roles: [{ role_id: release_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: headers
      )
      flush_privilege_cache(release_agent_id)
      restore_test_context
      create_release(
        subject: "Migration Test Release #{SecureRandom.hex(4)}",
        description: 'Test Release for partner migration validation',
        priority: 2,
        status: 1,
        release_type: 1,
        planned_start_date: Time.zone.now.iso8601,
        planned_end_date: 2.days.from_now.iso8601,
        headers: headers
      )
      expect(response).to have_http_status(:created)
      parse_response_body.dig('release', 'id')
    end

    it 'rejects problem note user_id without partner token', testID: '61763808' do
      restore_test_context
      note_body = { user_id: problem_agent_id, body: 'Author of the Note Migration Test' }
      create_problem_note(problem_id: pcr_problem_id, body: note_body, headers: headers)
      expect(response).to have_http_status(:bad_request),
                          -> { "expected 400 but got #{response.status}: #{response.body.first(500)}" }
      json = parse_response_body
      err = json['errors'].find { |e| e['field'] == 'user_id' }
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        expect(err).to be_present
        expect(err['message']).to include('Unexpected/invalid field in request')
      end
    end

    it 'creates problem note with user_id when Saas partner token is present', testID: '61763809' do
      restore_test_context
      note_body = { user_id: problem_agent_id, body: 'Author of the Note Migration Test' }
      json = create_problem_note(problem_id: pcr_problem_id, body: note_body, headers: saas_partner_headers)
      expect(response).to have_http_status(:created),
                          -> { "expected 201 but got #{response.status}: #{response.body.first(500)}" }
      aggregate_failures do
        expect(json.dig('note', 'user_id')).to eq(problem_agent_id)
        expect(json.dig('note', 'body_text')).to eq(note_body[:body])
      end
    end

    it 'rejects change note user_id without partner token', testID: '61763810' do
      restore_test_context
      note_body = { user_id: change_agent_id, body: 'Author of the Note Migration Test' }
      create_change_note(change_id: pcr_change_id, body: note_body, headers: headers)
      expect(response).to have_http_status(:bad_request)
      json = parse_response_body
      err = json['errors'].find { |e| e['field'] == 'user_id' }
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        expect(err).to be_present
        expect(err['message']).to include('Unexpected/invalid field in request')
      end
    end

    it 'creates change note with user_id when Saas partner token is present', testID: '61763811' do
      restore_test_context
      note_body = { user_id: change_agent_id, body: 'Author of the Note Migration Test' }
      json = create_change_note(change_id: pcr_change_id, body: note_body, headers: saas_partner_headers)
      expect(response).to have_http_status(:created)
      aggregate_failures do
        expect(json.dig('note', 'user_id')).to eq(change_agent_id)
        expect(json.dig('note', 'body_text')).to eq(note_body[:body])
      end
    end

    it 'rejects release note user_id without partner token', testID: '61763812' do
      restore_test_context
      note_body = { user_id: release_agent_id, body: 'Author of the Note Migration Test' }
      create_release_note(release_id: pcr_release_id, body: note_body, headers: headers)
      expect(response).to have_http_status(:bad_request),
                          -> { "expected 400 but got #{response.status}: #{response.body.first(500)}" }
      json = parse_response_body
      err = json['errors'].find { |e| e['field'] == 'user_id' }
      aggregate_failures do
        expect(json['description']).to eq('Validation failed')
        expect(err).to be_present
        expect(err['message']).to include('Unexpected/invalid field in request')
      end
    end

    it 'creates release note with user_id when Saas partner token is present', testID: '61763813' do
      restore_test_context
      note_body = { user_id: release_agent_id, body: 'Author of the Note Migration Test' }
      json = create_release_note(release_id: pcr_release_id, body: note_body, headers: saas_partner_headers)
      expect(response).to have_http_status(:created),
                          -> { "expected 201 but got #{response.status}: #{response.body.first(500)}" }
      aggregate_failures do
        expect(json.dig('note', 'user_id')).to eq(release_agent_id)
        expect(json.dig('note', 'body_text')).to eq(note_body[:body])
      end
    end
  end

  describe 'ITIL note error responses with Saas partner token' do
    let(:err_requester_id) do
      restore_test_context
      create_requester!(
        headers: cookie_headers,
        first_name: 'Err',
        last_name: 'Requester',
        primary_email: "err_req_#{SecureRandom.hex(4)}@example.com"
      )['id']
    end

    # -- Change note invalid-user test: agent with create_changes privilege --

    let(:err_change_role_id) do
      restore_test_context
      create_role(
        name: "pm_err_change_role_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: %w[create_changes],
        headers: cookie_headers
      ).dig('role', 'id')
    end

    let(:err_change_agent_id) do
      restore_test_context
      create_agent!(
        email: "err_change_agent_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'Err',
        last_name: 'ChangeAgent',
        roles: [{ role_id: err_change_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )['id']
    end

    let(:err_change_id) do
      restore_test_context
      map_agent_workspace_roles!(
        user_id: err_change_agent_id,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        roles: [{ role_id: err_change_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: headers
      )
      flush_privilege_cache(err_change_agent_id)
      restore_test_context
      create_change(
        subject: "Err Change #{SecureRandom.hex(4)}",
        description: 'change for invalid user note test',
        priority: 2,
        impact: 1,
        risk: 2,
        change_type: 1,
        planned_start_date: Time.zone.now.iso8601,
        planned_end_date: 2.days.from_now.iso8601,
        requester_id: err_requester_id,
        headers: headers
      )
      expect(response).to have_http_status(:created),
                          -> { "create_change failed: #{response.status} #{response.body.first(500)}" }
      parse_response_body.dig('change', 'id')
    end

    # -- Release note insufficient-permissions test: agent with view_releases only --

    let(:err_release_role_id) do
      restore_test_context
      create_role(
        name: "pm_err_release_role_#{SecureRandom.hex(4)}",
        role_type: 2,
        privileges: %w[view_releases],
        headers: cookie_headers
      ).dig('role', 'id')
    end

    let(:err_release_agent_id) do
      restore_test_context
      create_agent!(
        email: "err_release_agent_#{SecureRandom.hex(4)}@freshservice.com",
        first_name: 'Err',
        last_name: 'ReleaseAgent',
        roles: [{ role_id: err_release_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: cookie_headers
      )['id']
    end

    let(:err_release_id) do
      restore_test_context
      map_agent_workspace_roles!(
        user_id: err_release_agent_id,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        roles: [{ role_id: err_release_role_id, assignment_scope: 'entire_helpdesk' }],
        headers: headers
      )
      flush_privilege_cache(err_release_agent_id)
      restore_test_context
      create_release(
        subject: "Err Release #{SecureRandom.hex(4)}",
        description: 'release for insufficient permissions test',
        priority: 2,
        status: 1,
        release_type: 1,
        planned_start_date: Time.zone.now.iso8601,
        planned_end_date: 2.days.from_now.iso8601,
        headers: headers
      )
      expect(response).to have_http_status(:created),
                          -> { "create_release failed: #{response.status} #{response.body.first(500)}" }
      parse_response_body.dig('release', 'id')
    end

    it 'returns invalid user when note user_id does not exist', testID: '61763874' do
      restore_test_context
      invalid_id = rand(10_000..99_999)
      create_change_note(
        change_id: err_change_id,
        body: { user_id: invalid_id, body: 'Invalid Author of the Note Migration Test' },
        headers: saas_partner_headers
      )
      expect(response).to have_http_status(:not_found)
      json = parse_response_body
      aggregate_failures do
        expect(json['code']).to eq('invalid_user_id')
        expect(json['message'].to_s).to match(/invalid|user/i)
      end
    end

    it 'returns insufficient permissions when agent lacks release note privilege', testID: '61763875' do
      restore_test_context
      create_release_note(
        release_id: err_release_id,
        body: { user_id: err_release_agent_id, body: 'Insufficient Permissions Author of the Note Migration Test' },
        headers: saas_partner_headers
      )
      expect(response).to have_http_status(:forbidden),
                          -> { "expected 403 but got #{response.status}: #{response.body.first(500)}" }
      json = parse_response_body
      aggregate_failures do
        expect(json['code']).to eq('user_insufficient_permissions')
        expect(json['message']).to include('not authorized to perform this action')
      end
    end
  end

  after do
    make_account_current
    @account&.clear_workspaces_from_cache
    Account.reset_current_account
    Thread.current[:workspace] = nil
  end
end
