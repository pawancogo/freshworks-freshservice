# frozen_string_literal: true

# Converted from freshservice_automation/spec/ESM/Admin/canned_response/esm_canned_response_api_v2_spec.rb
#
# Tests the Canned Response V2 API read endpoints (folders, responses)
# with different agent permission levels:
#   - Agent in a group (can see group-restricted responses)
#   - Agent not in a group (sees only all-agents responses)
#   - Agent without manage_tickets privilege (gets 403)
#
# V2 API endpoints tested:
#   GET /api/v2/canned_response_folders           — list all folders
#   GET /api/v2/canned_response_folders/:id        — view a folder
#   GET /api/v2/canned_response_folders/:id/canned_responses — list responses in folder
#   GET /api/v2/canned_responses                   — list all responses
#   GET /api/v2/canned_responses/:id               — view a single response
#
# HC-1: No require_relative for integration_spec_helper.
# HC-2: Only Integration::* from spec/support/integration/.

# File-local alias for helper constants; RSpec loads each file once so Object::CRH collisions are unlikely.
CRH = Integration::Admin::CannedResponseApiV2Helpers

RSpec.describe 'Canned Response Api V2', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper
  include Integration::UserManagement::AgentGroupApiHelper
  include Integration::Admin::CannedResponsesCrudHelpers
  include Integration::Admin::CannedResponseApiV2Helpers

  before_all do
    @account = make_account_current
  end

  # integration_spec_helper before(:each) mutates +headers+ for Accept/Content-Type defaults
  let(:headers) { {} }

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  let(:admin_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT'       => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  let(:cookie_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT'       => 'application/json',
      'HTTP_COOKIE'  => generate_cookie(admin_user)
    }
  end

  def headers_for(user)
    {
      'CONTENT_TYPE'  => 'application/json',
      'ACCEPT'        => 'application/json',
      'Authorization' => generate_authorization_header(user)
    }
  end

  # --- Roles (per-example via let) ---

  let(:role_manage_tickets) do
    result = create_role(
      name: "cr_role_mt_#{SecureRandom.hex(4)}",
      role_type: 2,
      privileges: %w[manage_tickets],
      headers: admin_headers
    )
    raise CRH::FixtureError, "Role creation failed (#{response.status}): #{response.body}" unless result.is_a?(Hash) && result['role']
    result['role']
  end

  let(:role_view_problems) do
    result = create_role(
      name: "cr_role_vp_#{SecureRandom.hex(4)}",
      role_type: 2,
      privileges: %w[view_problems],
      headers: admin_headers
    )
    raise CRH::FixtureError, "Role creation failed (#{response.status}): #{response.body}" unless result.is_a?(Hash) && result['role']
    result['role']
  end

  # --- Agents (per-example via let, shard-aware + activation) ---

  let(:agent1_user) do
    activate_agent_after_create!(
      email: "cr_agent1_#{SecureRandom.hex(6)}@freshservice.com",
      first_name: 'CrAgent1',
      role: role_manage_tickets,
      cookie_headers: cookie_headers,
      account: @account
    )
  end

  let(:agent2_user) do
    activate_agent_after_create!(
      email: "cr_agent2_#{SecureRandom.hex(6)}@freshservice.com",
      first_name: 'CrAgent2',
      role: role_manage_tickets,
      cookie_headers: cookie_headers,
      account: @account
    )
  end

  let(:agent3_user) do
    activate_agent_after_create!(
      email: "cr_agent3_#{SecureRandom.hex(6)}@freshservice.com",
      first_name: 'CrAgent3',
      role: role_view_problems,
      cookie_headers: cookie_headers,
      account: @account
    )
  end

  # --- Group (per-example, adds agent_2) ---

  let(:group_id) do
    # fake! is the default Sidekiq mode per coding guidelines: we don't need
    # membership-notification side-effects to run here, only the HTTP call.
    # Clear any jobs the group creation enqueued so they don't accumulate across
    # examples sharing this let.
    id = Sidekiq::Testing.fake! do
      result = create_agent_group_v2(
        name: "cr_group_#{SecureRandom.hex(4)}",
        members: [agent2_user.id],
        headers: admin_headers
      )
      raise CRH::FixtureError, "Group creation failed (#{response.status}): #{response.body}" unless result.is_a?(Hash) && result['group']
      result['group']['id']
    end
    Sidekiq::Worker.clear_all
    id
  end

  # --- Canned Response data (per-example, depends on group) ---

  let(:ws_display_id) { Workspace.primary_workspace_display_id }

  let(:cr_data) do
    @account.make_current

    cleanup_workspace_canned_records!(ws_display_id)
    personal_folder, general_folder = ensure_default_folders(ws_display_id)

    folder1 = build_cr_folder!(name: "folder1_#{SecureRandom.hex(4)}", workspace_display_id: ws_display_id)
    folder2 = build_cr_folder!(name: "folder2_#{SecureRandom.hex(4)}", workspace_display_id: ws_display_id)

    gid = group_id

    # create_agent_group_v2 issues a request; controller teardown may clear Account.current
    @account.make_current

    cr1 = build_canned_response!(
      title: CRH::CR_TITLE_1,
      content_html: '<div>message 1</div><div></div>',
      folder: general_folder,
      access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
      group_ids: [gid]
    )

    cr2 = build_canned_response!(
      title: CRH::CR_TITLE_2,
      content_html: '<div>message 2</div><div></div>',
      folder: folder2,
      access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups],
      group_ids: [gid]
    )

    cr3 = build_canned_response!(
      title: CRH::CR_TITLE_3,
      content_html: '<div>message 3</div><div></div>',
      folder: personal_folder,
      access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],
      user_ids: [admin_user.id]
    )

    cr4 = build_canned_response!(
      title: CRH::CR_TITLE_4,
      content_html: '<div>message 4</div><div></div>',
      folder: folder1,
      access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
    )

    cr5 = build_canned_response!(
      title: CRH::CR_TITLE_5,
      content_html: '<div>message 5</div><div></div>',
      folder: folder2,
      access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:all]
    )

    cr6 = build_canned_response!(
      title: CRH::CR_TITLE_HARDWARE_TEAM,
      content_html: '<div>message</div>',
      folder: personal_folder,
      access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users],
      user_ids: [agent2_user.id]
    )

    {
      personal_folder: personal_folder, general_folder: general_folder,
      folder1: folder1, folder2: folder2,
      cr1: cr1, cr2: cr2, cr3: cr3, cr4: cr4, cr5: cr5, cr6: cr6
    }
  end

  before do
    @account.make_current
  end

  # cr_data setup uses admin +cookie_headers+ on private API calls; Rack::Test keeps that
  # session for later +get+ calls unless we reset. Unauthenticated examples must clear it.
  def clear_integration_session!
    integration_session.reset!
    host! @account.full_domain
    @account.make_current
  end

  # +GET /api/v2/canned_responses+ returns every accessible row in the account/workspace,
  # including seed data. Assertions should only consider rows created in +cr_data+.
  def canned_responses_for_fixture(data)
    ids = [data[:cr1], data[:cr2], data[:cr3], data[:cr4], data[:cr5], data[:cr6]].map(&:id)
    JSON.parse(response.body)['canned_responses'].select { |c| ids.include?(c['id'].to_i) }
  end

  # ──────────────────────────────────────────────────────────────────
  #  View folder — GET /api/v2/canned_response_folders/:id
  # ──────────────────────────────────────────────────────────────────

  describe 'view folder' do
    it 'returns proper response for a valid folder', testID: '61632809' do
      data = cr_data
      get "#{CRH::API_FOLDERS_PATH}/#{data[:folder1].id}", headers: headers_for(agent1_user)
      expect(response).to have_http_status(:ok)

      folder_data = JSON.parse(response.body)['canned_response_folder']
      expect(folder_data['id']).to eq(data[:folder1].id)
      expect(folder_data['name']).to eq(data[:folder1].name)
      expect(folder_data['type']).to eq(CRH::TYPE_CUSTOM)
      expect(folder_data['responses_count']).to eq(1)
    end

    it 'shows correct response_count based on agent group permissions', testID: '61632808' do
      data = cr_data

      get "#{CRH::API_FOLDERS_PATH}/#{data[:folder2].id}", headers: headers_for(agent2_user)
      expect(response).to have_http_status(:ok)
      folder_data = JSON.parse(response.body)['canned_response_folder']
      expect(folder_data['id']).to eq(data[:folder2].id)
      expect(folder_data['type']).to eq(CRH::TYPE_CUSTOM)
      expect(folder_data['responses_count']).to eq(2)

      get "#{CRH::API_FOLDERS_PATH}/#{data[:folder2].id}", headers: headers_for(agent1_user)
      expect(response).to have_http_status(:ok)
      folder_data = JSON.parse(response.body)['canned_response_folder']
      expect(folder_data['id']).to eq(data[:folder2].id)
      expect(folder_data['responses_count']).to eq(1)

      get "#{CRH::API_FOLDERS_PATH}/#{data[:personal_folder].id}", headers: headers_for(agent1_user)
      expect(response).to have_http_status(:not_found)

      get "#{CRH::API_FOLDERS_PATH}/#{data[:personal_folder].id}", headers: headers_for(agent2_user)
      expect(response).to have_http_status(:ok)
      folder_data = JSON.parse(response.body)['canned_response_folder']
      expect(folder_data['id']).to eq(data[:personal_folder].id)
      expect(folder_data['name']).to eq(CRH::FOLDER_PERSONAL)
      expect(folder_data['type']).to eq(CRH::TYPE_PERSONAL)
      expect(folder_data['responses_count']).to eq(1)

      get "#{CRH::API_FOLDERS_PATH}/#{data[:general_folder].id}", headers: headers_for(agent2_user)
      expect(response).to have_http_status(:ok)
      folder_data = JSON.parse(response.body)['canned_response_folder']
      expect(folder_data['id']).to eq(data[:general_folder].id)
      expect(folder_data['name']).to eq(CRH::FOLDER_GENERAL)
      expect(folder_data['type']).to eq(CRH::TYPE_GENERAL)
      expect(folder_data['responses_count']).to eq(1)
    end

    it 'returns 404 for invalid folder id', testID: '61632807' do
      agent2_user # trigger creation
      get "#{CRH::API_FOLDERS_PATH}/999999", headers: headers_for(agent2_user)
      expect(response).to have_http_status(:not_found)
    end

    it 'returns 401 for unauthenticated request', testID: '61632806' do
      data = cr_data
      clear_integration_session!
      get "#{CRH::API_FOLDERS_PATH}/#{data[:personal_folder].id}",
          headers: CRH::ACCEPT_JSON
      expect(response.status).to be_in([401, 403])
    end
  end

  # ──────────────────────────────────────────────────────────────────
  #  List responses in folder — GET /api/v2/canned_response_folders/:id/canned_responses
  # ──────────────────────────────────────────────────────────────────

  describe 'list canned responses in a folder' do
    it 'returns correct responses per folder and agent permission', testID: '61632805' do
      data = cr_data

      # Source ESM also asserts +content+ / +content_html+ (public_index view exposes both).
      get "#{CRH::API_FOLDERS_PATH}/#{data[:folder1].id}/canned_responses", headers: headers_for(agent2_user)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['canned_responses'].length).to eq(1)
      cr = json['canned_responses'].first
      expect(cr['title']).to eq(CRH::CR_TITLE_4)
      expect(cr['folder_id']).to eq(data[:folder1].id)
      expect(cr['content']).to include('message 4')
      expect(cr['content_html']).to eq("<div>message 4</div>\n<div></div>")

      get "#{CRH::API_FOLDERS_PATH}/#{data[:folder2].id}/canned_responses", headers: headers_for(agent2_user)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['canned_responses'].length).to eq(2)
      by_title = json['canned_responses'].index_by { |r| r['title'] }
      expect(by_title.keys).to include(CRH::CR_TITLE_2, CRH::CR_TITLE_5)
      expect(by_title[CRH::CR_TITLE_2]['content']).to include('message 2')
      expect(by_title[CRH::CR_TITLE_2]['content_html']).to eq("<div>message 2</div>\n<div></div>")
      expect(by_title[CRH::CR_TITLE_2]['folder_id']).to eq(data[:folder2].id)
      expect(by_title[CRH::CR_TITLE_5]['content']).to include('message 5')
      expect(by_title[CRH::CR_TITLE_5]['content_html']).to eq("<div>message 5</div>\n<div></div>")
      expect(by_title[CRH::CR_TITLE_5]['folder_id']).to eq(data[:folder2].id)

      get "#{CRH::API_FOLDERS_PATH}/#{data[:personal_folder].id}/canned_responses", headers: headers_for(agent2_user)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['canned_responses'].length).to eq(1)
      expect(json['canned_responses'].first['title']).to eq(CRH::CR_TITLE_HARDWARE_TEAM)
      expect(json['canned_responses'].first['folder_id']).to eq(data[:personal_folder].id)
      expect(json['canned_responses'].first['content']).to include('message')
      expect(json['canned_responses'].first['content_html']).to eq('<div>message</div>')

      get "#{CRH::API_FOLDERS_PATH}/#{data[:general_folder].id}/canned_responses", headers: headers_for(agent2_user)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['canned_responses'].length).to eq(1)
      expect(json['canned_responses'].first['title']).to eq(CRH::CR_TITLE_1)
      expect(json['canned_responses'].first['folder_id']).to eq(data[:general_folder].id)
      expect(json['canned_responses'].first['content']).to include('message 1')
      expect(json['canned_responses'].first['content_html']).to eq("<div>message 1</div>\n<div></div>")

      get "#{CRH::API_FOLDERS_PATH}/#{data[:folder1].id}/canned_responses", headers: headers_for(agent1_user)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['canned_responses'].length).to eq(1)
      expect(json['canned_responses'].first['title']).to eq(CRH::CR_TITLE_4)
      expect(json['canned_responses'].first['content']).to include('message 4')
      expect(json['canned_responses'].first['content_html']).to eq("<div>message 4</div>\n<div></div>")

      get "#{CRH::API_FOLDERS_PATH}/#{data[:personal_folder].id}/canned_responses", headers: headers_for(agent1_user)
      expect(response).to have_http_status(:not_found)

      get "#{CRH::API_FOLDERS_PATH}/#{data[:folder2].id}/canned_responses", headers: headers_for(agent1_user)
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['canned_responses'].length).to eq(1)
      expect(json['canned_responses'].first['title']).to eq(CRH::CR_TITLE_5)
      expect(json['canned_responses'].first['content']).to include('message 5')
      expect(json['canned_responses'].first['content_html']).to eq("<div>message 5</div>\n<div></div>")

      get "#{CRH::API_FOLDERS_PATH}/#{data[:general_folder].id}/canned_responses", headers: headers_for(agent1_user)
      expect(response).to have_http_status(:not_found)
    end

    it 'returns 401/403 for unauthenticated request', testID: '61632804' do
      data = cr_data
      clear_integration_session!
      get "#{CRH::API_FOLDERS_PATH}/#{data[:personal_folder].id}/canned_responses",
          headers: CRH::ACCEPT_JSON
      expect(response.status).to be_in([401, 403])
    end

    it 'returns 404 for invalid folder id', testID: %w[61632803 61632802] do
      agent2_user # trigger creation
      get "#{CRH::API_FOLDERS_PATH}/999999/canned_responses", headers: headers_for(agent2_user)
      expect(response).to have_http_status(:not_found)
    end
  end

  # ──────────────────────────────────────────────────────────────────
  #  List all folders — GET /api/v2/canned_response_folders
  # ──────────────────────────────────────────────────────────────────

  describe 'list all folders' do
    it 'returns correct folders with counts per agent permission', testID: '61632811' do
      data = cr_data

      get CRH::API_FOLDERS_PATH, headers: headers_for(agent2_user)
      expect(response).to have_http_status(:ok)
      folders = JSON.parse(response.body)['canned_response_folders']

      personal = folders.detect { |f| f['name'] == CRH::FOLDER_PERSONAL }
      general  = folders.detect { |f| f['name'] == CRH::FOLDER_GENERAL }
      f1       = folders.detect { |f| f['name'] == data[:folder1].name }
      f2       = folders.detect { |f| f['name'] == data[:folder2].name }

      expect(personal).to be_present
      expect(personal['type']).to eq(CRH::TYPE_PERSONAL)
      expect(personal['responses_count']).to eq(1)

      expect(general).to be_present
      expect(general['type']).to eq(CRH::TYPE_GENERAL)
      expect(general['responses_count']).to eq(1)

      expect(f1).to be_present
      expect(f1['type']).to eq(CRH::TYPE_CUSTOM)
      expect(f1['responses_count']).to eq(1)

      expect(f2).to be_present
      expect(f2['type']).to eq(CRH::TYPE_CUSTOM)
      expect(f2['responses_count']).to eq(2)

      get CRH::API_FOLDERS_PATH, headers: headers_for(agent1_user)
      expect(response).to have_http_status(:ok)
      folders = JSON.parse(response.body)['canned_response_folders']

      folder_names = folders.map { |f| f['name'] }
      expect(folder_names).to include(data[:folder1].name)
      expect(folder_names).to include(data[:folder2].name)
      expect(folder_names).not_to include(CRH::FOLDER_PERSONAL)
      expect(folder_names).not_to include(CRH::FOLDER_GENERAL)

      f1 = folders.detect { |f| f['name'] == data[:folder1].name }
      f2 = folders.detect { |f| f['name'] == data[:folder2].name }
      expect(f1['responses_count']).to eq(1)
      expect(f2['responses_count']).to eq(1)
    end

    it 'returns 401/403 for unauthenticated request', testID: '61632810' do
      get CRH::API_FOLDERS_PATH,
          headers: CRH::ACCEPT_JSON
      expect(response.status).to be_in([401, 403])
    end
  end

  # ──────────────────────────────────────────────────────────────────
  #  List all canned responses — GET /api/v2/canned_responses
  # ──────────────────────────────────────────────────────────────────

  describe 'list all canned responses' do
    it 'agent with group access sees all accessible responses', testID: '61632813' do
      data = cr_data

      get CRH::API_RESPONSES_PATH, headers: headers_for(agent2_user)
      expect(response).to have_http_status(:ok)
      crs = canned_responses_for_fixture(data)

      expect(crs.length).to eq(5)

      aggregate_failures do
        titles = crs.map { |c| c['title'] }
        expect(titles).to include(CRH::CR_TITLE_1)
        expect(titles).to include(CRH::CR_TITLE_2)
        expect(titles).to include(CRH::CR_TITLE_4)
        expect(titles).to include(CRH::CR_TITLE_5)
        expect(titles).to include(CRH::CR_TITLE_HARDWARE_TEAM)

        cr1_resp = crs.detect { |c| c['title'] == CRH::CR_TITLE_1 }
        expect(cr1_resp['folder_id']).to eq(data[:general_folder].id)
        expect(cr1_resp['content']).to include('message 1')
        expect(cr1_resp['content_html']).to include('message 1')

        cr2_resp = crs.detect { |c| c['title'] == CRH::CR_TITLE_2 }
        expect(cr2_resp['folder_id']).to eq(data[:folder2].id)
        expect(cr2_resp['content']).to include('message 2')
        expect(cr2_resp['content_html']).to include('message 2')

        cr4_resp = crs.detect { |c| c['title'] == CRH::CR_TITLE_4 }
        expect(cr4_resp['folder_id']).to eq(data[:folder1].id)
        expect(cr4_resp['content']).to include('message 4')
        expect(cr4_resp['content_html']).to include('message 4')

        cr5_resp = crs.detect { |c| c['title'] == CRH::CR_TITLE_5 }
        expect(cr5_resp['folder_id']).to eq(data[:folder2].id)
        expect(cr5_resp['content']).to include('message 5')
        expect(cr5_resp['content_html']).to include('message 5')

        cr6_resp = crs.detect { |c| c['title'] == CRH::CR_TITLE_HARDWARE_TEAM }
        expect(cr6_resp['folder_id']).to eq(data[:personal_folder].id)
        expect(cr6_resp['content']).to include('message')
        expect(cr6_resp['content_html']).to include('message')
      end
    end

    it 'agent without group access sees only all-agents responses', testID: '61632812' do
      data = cr_data

      get CRH::API_RESPONSES_PATH, headers: headers_for(agent1_user)
      expect(response).to have_http_status(:ok)
      crs = canned_responses_for_fixture(data)

      expect(crs.length).to eq(2)

      titles = crs.map { |c| c['title'] }
      expect(titles).to include(CRH::CR_TITLE_4)
      expect(titles).to include(CRH::CR_TITLE_5)

      cr4_resp = crs.detect { |c| c['title'] == CRH::CR_TITLE_4 }
      expect(cr4_resp['folder_id']).to eq(data[:folder1].id)
      expect(cr4_resp['content']).to include('message 4')
      expect(cr4_resp['content_html']).to include('message 4')

      cr5_resp = crs.detect { |c| c['title'] == CRH::CR_TITLE_5 }
      expect(cr5_resp['folder_id']).to eq(data[:folder2].id)
      expect(cr5_resp['content']).to include('message 5')
      expect(cr5_resp['content_html']).to include('message 5')
    end
  end

  # ──────────────────────────────────────────────────────────────────
  #  View canned response — GET /api/v2/canned_responses/:id
  # ──────────────────────────────────────────────────────────────────

  describe 'view canned response' do
    it 'returns proper response for a valid canned response id', testID: '61632816' do
      data = cr_data

      get "#{CRH::API_RESPONSES_PATH}/#{data[:cr4].id}", headers: headers_for(agent1_user)
      expect(response).to have_http_status(:ok)

      cr_data_resp = JSON.parse(response.body)['canned_response']
      expect(cr_data_resp['title']).to eq(CRH::CR_TITLE_4)
      expect(cr_data_resp['content']).to include('message 4')
      expect(cr_data_resp['content_html']).to include('message 4')
      expect(cr_data_resp['folder_id']).to eq(data[:folder1].id)
      # Source ESM: attachments inline.png — skipped (no file upload in model setup); see conversion summary.
    end

    it "cannot view another agent's personal canned response", testID: '61632815' do
      data = cr_data

      get "#{CRH::API_RESPONSES_PATH}/#{data[:cr3].id}", headers: headers_for(agent1_user)
      expect(response).to have_http_status(:not_found)
    end

    it 'agent with group access can view group-restricted response', testID: '61632814' do
      data = cr_data

      get "#{CRH::API_RESPONSES_PATH}/#{data[:cr1].id}", headers: headers_for(agent2_user)
      expect(response).to have_http_status(:ok)

      cr_data_resp = JSON.parse(response.body)['canned_response']
      expect(cr_data_resp['title']).to eq(CRH::CR_TITLE_1)
      expect(cr_data_resp['content']).to include('message 1')
      expect(cr_data_resp['content_html']).to include('message 1')
      expect(cr_data_resp['folder_id']).to eq(data[:general_folder].id)
      # Source ESM: attachments inline.png — skipped; see conversion summary.
    end

    # Source ESM: sub-step under the same it() as 61632814–61632816; that step had no discrete testId.
    it 'returns 404 for invalid canned response id',
       testID: %w[61632814 61632815 61632816] do
      agent2_user # trigger creation
      get "#{CRH::API_RESPONSES_PATH}/999999", headers: headers_for(agent2_user)
      expect(response).to have_http_status(:not_found)
    end
  end

  # ──────────────────────────────────────────────────────────────────
  #  Access denied — agent without manage_tickets
  # ──────────────────────────────────────────────────────────────────

  describe 'agent without manage_tickets privilege' do
    it 'gets 403 on canned response APIs', testID: '61632817' do
      get CRH::API_RESPONSES_PATH, headers: headers_for(agent3_user)
      expect(response).to have_http_status(:forbidden)

      json = JSON.parse(response.body)
      # Parity with source ESM: $api_constant ACCESS_DENIED + AUTHORIZATION_ERROR wording
      expect(json['code']).to eq('access_denied')
      expect(json['message']).to eq('You are not authorized to perform this action.')
    end
  end
end

# --- Conversion summary (Canned Response Api V2) ---
# Source: freshservice_automation/spec/ESM/Admin/canned_response/esm_canned_response_api_v2_spec.rb
#
# | testId         | Status  | Notes |
# |----------------|---------|-------|
# | 61632809       | Ported  | View folder — returns folder details (id, name, type, responses_count) for agent_1 |
# | 61632808       | Ported  | View folder — correct responses_count per agent group permissions; Personal folder 404 for non-owner |
# | 61632807       | Ported  | View folder — 404 for invalid folder id |
# | 61632806       | Ported  | View folder — unauthenticated request returns 401/403 |
# | 61632805       | Ported  | List responses in folder — correct per-folder, per-agent permission results |
# | 61632804       | Ported  | List responses in folder — unauthenticated request returns 401/403 |
# | 61632803       | Ported  | List responses in folder — 404 for invalid folder id (combined with 61632802) |
# | 61632802       | Ported  | List responses in folder — 404 for invalid folder id (combined with 61632803) |
# | 61632811       | Ported  | List all folders — correct folders and counts per agent permission |
# | 61632810       | Ported  | List all folders — unauthenticated request returns 401/403 |
# | 61632813       | Ported  | List all responses — agent in group sees 5 responses (group + all-agents + personal) |
# | 61632812       | Ported  | List all responses — agent not in group sees only 2 all-agents responses |
# | 61632816       | Ported  | View response — returns correct data; attachment assertion skipped (UI file upload in source) |
# | 61632815       | Ported  | View response — 404 for other agent's personal response |
# | 61632814       | Ported  | View response — agent with group access can view group-restricted response |
# | 61632814–61632816 | Ported | View response — 404 for invalid canned response id (ESM sub-step; parent it shares 61632814–61632816) |
# | 61632817       | Ported  | Agent without manage_tickets gets 403 on canned response APIs |
#
# Sub-step notes:
#   61632806/61632804 — Examples call +cr_data+ first (admin +cookie_headers+ on private API).
#   Rack::Test keeps that session; +integration_session.reset!+ (+host!+, +make_current+) clears it
#   so the unauthenticated GET is not treated as the admin. (61632810 does not load +cr_data+.)
#
#   61632813/61632812 — +GET /api/v2/canned_responses+ can include seed/other accessible rows; assertions
#   use +canned_responses_for_fixture+ to restrict to the six rows created in +cr_data+.
#
#   61632806/61632804/61632810 — Source ESM tested with a client that failed login (wrong password),
#   resulting in 403. In the request spec, unauthenticated requests (no auth headers) may return
#   401 instead of 403. The assertion accepts either status code.
#
#   61632816/61632814 — Attachment assertions (inline.png name/content_type) are skipped because
#   the source ESM uploads files via Selenium UI; creating SharedAttachment records via models
#   is not the focus of this API read test.
#
# HC-1: No require_relative integration_spec_helper (type: :request + spec_helper_selector).
# HC-2: Only Integration::* under spec/support/integration/.
# HC-3: CannedResponseApiV2Helpers provides fixture builders, titles, and paths; model-level CRUD only.
#
# Parity vs source ESM (esm_canned_response_api_v2_spec.rb):
# - Same API surface, agents (1=no group, 2=in group, 3=no manage_tickets), roles, and six CR shapes
#   (group/general, group/custom, admin personal, all×2, agent-2 personal via API in source / model here).
# - 61632811: source asserted folder array order [Personal, General, f1, f2]; request spec finds by name
#   (same fields/counts; stricter against reordering).
# - 61632813/12: source asserted full-index order [0..n]; request spec filters fixture ids then checks
#   titles, folder_id, content, content_html (order not asserted — API may sort differently).
# - 61632806/04/10: source used failed login → 403 + error body; request spec uses no auth and allows 401/403;
#   when 403, body matches access_denied pattern only if we add an example-specific assertion later.
# - Attachments (inline.png) on 61632814/61632816: intentionally not replicated (documented above).
# - Invalid id: source used 123; request spec uses 999999 (same 404 semantics).
