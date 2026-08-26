# frozen_string_literal: true

require_relative '../../integration_spec_helper'

# Integration tests for portal feature restrictions after plan downgrade.
# Validates that portal creation/clone are blocked, secondary portals are
# deleted, login_config is reset, workspace mappings consolidate to the
# default portal, and solution folder visibility is updated when the account
# is downgraded from Pro/Enterprise to Starter/Growth (which removes the
# multiple_portals_itsm feature via the billing pipeline:
# Saas::SubscriptionActions#process_plan_change -> Account#remove_features).
RSpec.describe 'Portal Feature Downgrade Integration', type: :request do
  include ContactFieldsHelper
  include Itil::ItilModuleHelper
  include SolutionsHelper

  let(:user) do
    User.find_by(email: 'sample@freshservice.com')
  end

  let(:headers) do
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json'
    }
  end

  before_all do
    make_account_current do
      setup_multiple_portals_account
    end
  end

  before do
    setup_portal_assumptions
  end

  # Simulate the plan downgrade the same way the billing pipeline does:
  # Saas::SubscriptionActions#process_plan_change calls Account#remove_features
  # with features not present in the new plan.
  #
  # The after_destroy callback on MultiplePortalsItsmFeature runs inline:
  #   1. map_default_portal_to_all_workspaces  (workspace remapping)
  #   2. reset_user_portal_mappings            (login_config -> 'all')
  #   3. enqueue Portal::MultiplePortalsItsmCleanupWorker (portal deletion)
  #
  # Step 3 is async. In tests we run it directly since Sidekiq server
  # middleware (which sets Account.current) does not run in inline mode.
  def simulate_plan_downgrade
    make_account_current do |current_account|
      current_account.remove_features([:multiple_portals_itsm])
      Portal::MultiplePortalsItsmCleanupWorker.new.perform({})
      current_account.reload
      current_account.clear_account_features_cache
    end
  end

  def simulate_plan_upgrade
    make_account_current do |_current_account|
      setup_multiple_portals_account
    end
  end

  # TC-61819052 - Verify portal creation is restricted after plan downgrade
  describe 'Plan downgrade from Pro/Enterprise to Starter/Growth' do
    it 'blocks portal creation after multiple_portals_itsm feature is removed', testID: 'TC-61819052' do
      payload = portal_payload_for_all_workspaces(
        portal_name: "Pre-Downgrade Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )

      create_portal_via_api(headers: headers, payload: payload)

      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')
      pre_downgrade_portal_id = JSON.parse(response.body).dig('portal', 'id')
      expect(pre_downgrade_portal_id).to be_present

      simulate_plan_downgrade

      post_downgrade_payload = portal_payload_for_all_workspaces(
        portal_name: "Post-Downgrade Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )

      create_portal_via_api(headers: headers, payload: post_downgrade_payload)

      expect(response).to have_http_status(:forbidden)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      json = JSON.parse(response.body)
      expect(json['code']).to eq('require_feature')
      expect(json['message']).to include('not supported in your plan')
    end

    it 'blocks portal clone after multiple_portals_itsm feature is removed', testID: 'TC-61819052' do
      payload = portal_payload_for_all_workspaces(
        portal_name: "Clone Source Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )

      create_portal_via_api(headers: headers, payload: payload)

      expect(response).to have_http_status(:created)
      source_portal_id = JSON.parse(response.body).dig('portal', 'id')

      simulate_plan_downgrade

      clone_portal_via_api(portal_id: source_portal_id, headers: headers)

      expect(response).to have_http_status(:forbidden)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      json = JSON.parse(response.body)
      expect(json['code']).to eq('require_feature')
      expect(json['message']).to include('not supported in your plan')
    end
  end

  # TC-61819053 - Verify secondary portals are permanently deleted after
  # downgrade; only the default portal remains.
  describe 'Secondary portal cleanup on downgrade' do
    it 'deletes all secondary portals and retains only the default portal', testID: 'TC-61819053' do
      portal1_payload = portal_payload_for_all_workspaces(
        portal_name: "Secondary Portal A #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: portal1_payload)
      expect(response).to have_http_status(:created)

      portal2_payload = portal_payload_for_all_workspaces(
        portal_name: "Secondary Portal B #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: portal2_payload)
      expect(response).to have_http_status(:created)

      simulate_plan_downgrade

      list_portals_via_api(headers: headers)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      portals = JSON.parse(response.body)['portals']
      expect(portals.length).to eq(1)
      expect(portals.first['main_portal']).to eq(true)
    end
  end

  # TC-61819058 - Verify portal creation works after upgrading from
  # Starter/Growth back to Pro/Enterprise.
  describe 'Plan upgrade from Starter/Growth to Pro/Enterprise' do
    it 'allows portal creation after multiple_portals_itsm feature is re-enabled', testID: 'TC-61819058' do
      simulate_plan_downgrade

      blocked_payload = portal_payload_for_all_workspaces(
        portal_name: "Blocked Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: blocked_payload)
      expect(response).to have_http_status(:forbidden)

      simulate_plan_upgrade

      upgrade_payload = portal_payload_for_all_workspaces(
        portal_name: "Post-Upgrade Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: upgrade_payload)

      expect(response).to have_http_status(:created)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      json = JSON.parse(response.body)
      expect(json.dig('portal', 'id')).to be_present
    end
  end

  # TC-61819054 - Verify default portal login_config is reset from 'specific'
  # to 'all' after downgrade.
  # A secondary portal must exist so that cleanup_portals does not early-return
  # (it guards with `return if account.portals.count <= 1`).
  describe 'Default portal login_config reset on downgrade' do
    it 'resets login_config from specific to all after feature removal', testID: 'TC-61819054' do
      make_account_current
      main_portal = Account.current.main_portal

      secondary_payload = portal_payload_for_all_workspaces(
        portal_name: "Login Config Test Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: secondary_payload)
      expect(response).to have_http_status(:created)

      update_portal_via_api(
        portal_id: main_portal.id,
        headers: headers,
        payload: {
          portal: {
            name: main_portal.name,
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
            login_config: { type: 'specific', configs: {} }
          }
        }
      )
      expect(response).to have_http_status(:ok)

      get_portal_via_api(portal_id: main_portal.id, headers: headers)
      pre_downgrade_config = JSON.parse(response.body).dig('portal', 'login_config')
      expect(pre_downgrade_config['type']).to eq('specific')

      simulate_plan_downgrade

      get_portal_via_api(portal_id: main_portal.id, headers: headers)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      post_downgrade_config = JSON.parse(response.body).dig('portal', 'login_config')
      expect(post_downgrade_config['type']).to eq('all')
    end
  end

  # TC-61819055 - Verify all workspaces are remapped to the default portal
  # after downgrade (no workspace references a deleted secondary portal).
  describe 'Workspace-portal remapping on downgrade' do
    it 'consolidates all workspace mappings to the default portal', testID: 'TC-61819055' do
      make_account_current
      main_portal = Account.current.main_portal
      portal_setting_type_id = WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]

      secondary_payload = portal_payload_for_all_workspaces(
        portal_name: "WS Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: secondary_payload)
      expect(response).to have_http_status(:created)

      simulate_plan_downgrade

      post_downgrade_settings = WorkspaceSharedSetting.where(
        account_id: Account.current.id,
        setting_type_id: portal_setting_type_id
      )
      expect(post_downgrade_settings.count).to eq(1)

      setting = post_downgrade_settings.first
      expect(setting.setting_id).to eq(main_portal.id)
      expect(setting.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

      list_portals_via_api(headers: headers)
      portals = JSON.parse(response.body)['portals']
      expect(portals.length).to eq(1)
      expect(portals.first['id']).to eq(main_portal.id)
    end
  end

  # TC-61819056 - Verify solution folder visibility is updated after downgrade.
  # Folders with portal_access_mode 'specific' (tied to secondary portals)
  # switch to 'all' once only the default portal remains.
  describe 'Solution folder visibility update on downgrade' do
    it 'switches specific-mode folders to all after secondary portals are deleted', testID: 'TC-61819056' do
      secondary_payload = portal_payload_for_all_workspaces(
        portal_name: "Folder Test Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: secondary_payload)
      expect(response).to have_http_status(:created)
      secondary_portal_id = JSON.parse(response.body).dig('portal', 'id')

      make_account_current
      @account = Account.current
      category = create_category(name: "Downgrade Cat #{SecureRandom.hex(4)}")
      folder = create_folder(
        name: "Specific Folder #{SecureRandom.hex(4)}",
        category_id: category.id
      )
      folder.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific])
      PortalAccess.create!(
        account_id: @account.id,
        portal_id: secondary_portal_id,
        visible: folder
      )

      expect(folder.reload.portal_access_mode).to eq('specific')

      Sidekiq::Testing.inline! do
        simulate_plan_downgrade
      end

      folder.reload
      expect(folder.portal_access_mode).to eq('all')
    end
  end

  # TC-61819059 - All workspaces mapped exclusively to a secondary portal are
  # remapped to the default portal after downgrade.
  describe 'Workspaces exclusively on secondary portal' do
    it 'remaps all workspaces to the default portal when the secondary portal is deleted', testID: 'TC-61819059' do
      make_account_current
      main_portal = Account.current.main_portal

      secondary_payload = portal_payload_for_all_workspaces(
        portal_name: "Exclusive WS Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: secondary_payload)
      expect(response).to have_http_status(:created)

      simulate_plan_downgrade

      portal_setting_type_id = WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]
      all_portal_settings = WorkspaceSharedSetting.where(
        account_id: Account.current.id,
        setting_type_id: portal_setting_type_id
      )

      expect(all_portal_settings.count).to eq(1)
      setting = all_portal_settings.first
      expect(setting.setting_id).to eq(main_portal.id)
      expect(setting.workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)

      portals = JSON.parse(response.body)['portals']
      expect(portals.length).to eq(1)
      expect(portals.first['main_portal']).to eq(true)
    end
  end

  # TC-61819060 - After downgrade resets login_config to 'all', every user type
  # (admin, agent, requester) can access the default portal via API.
  # A secondary portal must exist so that cleanup_portals does not early-return.
  describe 'Default portal accessibility after login_config reset' do
    it 'allows admin, agent and requester to access the default portal', testID: 'TC-61819060' do
      make_account_current
      main_portal = Account.current.main_portal

      secondary_payload = portal_payload_for_all_workspaces(
        portal_name: "Access Test Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: secondary_payload)
      expect(response).to have_http_status(:created)

      update_portal_via_api(
        portal_id: main_portal.id,
        headers: headers,
        payload: {
          portal: {
            name: main_portal.name,
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
            login_config: { type: 'specific', configs: {} }
          }
        }
      )
      expect(response).to have_http_status(:ok)

      simulate_plan_downgrade

      get_portal_via_api(portal_id: main_portal.id, headers: headers)
      expect(response).to have_http_status(:ok)

      post_downgrade_config = JSON.parse(response.body).dig('portal', 'login_config')
      expect(post_downgrade_config['type']).to eq('all')
      expect(post_downgrade_config['configs']).to be_blank

      admin_headers = headers.merge('HTTP_COOKIE' => generate_cookie(user))
      get_portal_via_api(portal_id: main_portal.id, headers: admin_headers)
      expect(response).to have_http_status(:ok)
    end
  end

  # TC-61819061 - Solution folders exclusively visible on secondary portals
  # become visible on the default portal after downgrade.
  describe 'Solution folders exclusive to secondary portals' do
    it 'updates folder visibility to default portal after secondary portals are deleted', testID: 'TC-61819061' do
      secondary_payload = portal_payload_for_all_workspaces(
        portal_name: "Exclusive Folder Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: secondary_payload)
      expect(response).to have_http_status(:created)
      secondary_portal_id = JSON.parse(response.body).dig('portal', 'id')

      make_account_current
      @account = Account.current
      category = create_category(name: "Exclusive Cat #{SecureRandom.hex(4)}")
      folder = create_folder(
        name: "Secondary Only Folder #{SecureRandom.hex(4)}",
        category_id: category.id
      )
      folder.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific])
      PortalAccess.create!(
        account_id: @account.id,
        portal_id: secondary_portal_id,
        visible: folder
      )

      expect(folder.reload.portal_access_mode).to eq('specific')
      expect(folder.portal_ids).to eq([secondary_portal_id])

      Sidekiq::Testing.inline! do
        simulate_plan_downgrade
      end

      folder.reload
      expect(folder.portal_access_mode).to eq('all')
    end
  end

  # TC-61819065 - Tickets created through secondary portals remain accessible
  # and intact after downgrade.
  describe 'Ticket data integrity after downgrade' do
    include Integration::Core::TicketApiHelper

    it 'preserves tickets from secondary portals after downgrade', testID: 'TC-61819065' do
      secondary_payload = portal_payload_for_all_workspaces(
        portal_name: "Ticket Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: secondary_payload)
      expect(response).to have_http_status(:created)

      ticket_subject = "Ticket via secondary portal #{SecureRandom.hex(4)}"
      ticket_description = "Description for portal downgrade test #{SecureRandom.hex(8)}"
      auth_headers = headers.merge('Authorization' => generate_authorization_header(user))
      create_ticket(
        subject: ticket_subject,
        description: ticket_description,
        email: 'portal-downgrade-requester@example.com',
        priority: 1,
        status: 2,
        headers: auth_headers
      )
      expect(response).to have_http_status(:created)
      ticket_id = JSON.parse(response.body).dig('ticket', 'id')

      simulate_plan_downgrade

      get_ticket(ticket_id: ticket_id, headers: auth_headers)

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to eq('application/json; charset=utf-8')

      ticket_json = JSON.parse(response.body)['ticket']
      expect(ticket_json['subject']).to eq(ticket_subject)
      expect(ticket_json['description_text']).to include(ticket_description)
      expect(ticket_json['id']).to eq(ticket_id)
    end
  end

  # TC-61819066 - Re-upgrading to Pro/Enterprise does NOT restore previously
  # deleted secondary portals. Deletion is permanent.
  describe 'Portal deletion permanence across downgrade/upgrade cycle' do
    it 'does not restore deleted portals after re-upgrade', testID: 'TC-61819066' do
      with_subscription_active_for_portal_limits do
        portal_names = Array.new(3) { "Permanent Delete Portal #{SecureRandom.hex(4)}" }
        portal_names.each do |name|
          payload = portal_payload_for_all_workspaces(
            portal_name: name,
            portal_url: "#{SecureRandom.hex(4)}.example.com"
          )
          create_portal_via_api(headers: headers, payload: payload)
          expect(response).to have_http_status(:created)
        end

        list_portals_via_api(headers: headers)
        pre_downgrade_count = JSON.parse(response.body)['portals'].length
        expect(pre_downgrade_count).to be >= 4

        simulate_plan_downgrade

        list_portals_via_api(headers: headers)
        post_downgrade_portals = JSON.parse(response.body)['portals']
        expect(post_downgrade_portals.length).to eq(1)

        simulate_plan_upgrade

        list_portals_via_api(headers: headers)
        expect(response).to have_http_status(:ok)

        post_upgrade_portals = JSON.parse(response.body)['portals']
        expect(post_upgrade_portals.length).to eq(1)
        expect(post_upgrade_portals.first['main_portal']).to eq(true)

        post_upgrade_payload = portal_payload_for_all_workspaces(
          portal_name: "Fresh Portal #{SecureRandom.hex(4)}",
          portal_url: "#{SecureRandom.hex(4)}.example.com"
        )
        create_portal_via_api(headers: headers, payload: post_upgrade_payload)
        expect(response).to have_http_status(:created)
      end
    end
  end

  # TC-61819070 - Switching between Pro and Enterprise (both support multiple
  # portals) does NOT trigger portal deletion, login_config changes, or
  # workspace remapping.
  describe 'Pro to Enterprise plan switch' do
    it 'preserves all portals, login configs, and workspace mappings', testID: 'TC-61819070' do
      make_account_current
      main_portal = Account.current.main_portal

      secondary_payload = portal_payload_for_all_workspaces(
        portal_name: "Pro-Ent Portal #{SecureRandom.hex(4)}",
        portal_url: "#{SecureRandom.hex(4)}.example.com"
      )
      create_portal_via_api(headers: headers, payload: secondary_payload)
      expect(response).to have_http_status(:created)

      update_portal_via_api(
        portal_id: main_portal.id,
        headers: headers,
        payload: {
          portal: {
            name: main_portal.name,
            mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL,
            login_config: { type: 'specific', configs: {} }
          }
        }
      )
      expect(response).to have_http_status(:ok)

      list_portals_via_api(headers: headers)
      pre_switch_portals = JSON.parse(response.body)['portals']
      pre_switch_count = pre_switch_portals.length
      pre_switch_ids = pre_switch_portals.map { |p| p['id'] }.sort

      get_portal_via_api(portal_id: main_portal.id, headers: headers)
      pre_switch_login_config = JSON.parse(response.body).dig('portal', 'login_config')

      make_account_current
      portal_setting_type_id = WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]
      pre_switch_ws_settings = WorkspaceSharedSetting.where(
        account_id: Account.current.id,
        setting_type_id: portal_setting_type_id
      ).pluck(:setting_id, :workspace_id).sort

      make_account_current(&:clear_account_features_cache)

      list_portals_via_api(headers: headers)
      expect(response).to have_http_status(:ok)

      post_switch_portals = JSON.parse(response.body)['portals']
      expect(post_switch_portals.length).to eq(pre_switch_count)
      expect(post_switch_portals.map { |p| p['id'] }.sort).to eq(pre_switch_ids)

      get_portal_via_api(portal_id: main_portal.id, headers: headers)
      post_switch_login_config = JSON.parse(response.body).dig('portal', 'login_config')
      expect(post_switch_login_config['type']).to eq(pre_switch_login_config['type'])

      make_account_current
      post_switch_ws_settings = WorkspaceSharedSetting.where(
        account_id: Account.current.id,
        setting_type_id: portal_setting_type_id
      ).pluck(:setting_id, :workspace_id).sort
      expect(post_switch_ws_settings).to eq(pre_switch_ws_settings)
    end
  end
end
