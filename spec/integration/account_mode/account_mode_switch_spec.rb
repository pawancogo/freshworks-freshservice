# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'Account mode switch (ESM ↔ MSP, ITSM multi-portal)', type: :request do
  include Integration::Admin::MspModeHelper
  include PortalApiHelpers

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { { 'Content-Type' => 'application/json', 'Accept' => 'application/json' } }
  let(:auth_headers) { headers.merge('HTTP_COOKIE' => generate_cookie(user)) }
  let(:account) { Account.current }

  def refresh_account_feature_and_msp_cache!(acct)
    acct.reset_feature_from_cache_variable
    acct.remove_instance_variable(:@msp_enabled) if acct.instance_variable_defined?(:@msp_enabled)
  end

  def update_portal_login_config_via_api!(portal, headers:, login_type:, configs: {})
    p = portal.reload
    portal_url = p.portal_url.to_s.sub(%r{\Ahttps?://}i, '')
    portal_hash = { name: p.name, language: p.language, ssl_enabled: p.ssl_enabled, portal_url: portal_url, mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL, workspace_display_ids: [Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID], login_config: { type: login_type.to_s, configs: configs } }
    portal_hash[:department_id] = p.department_id if p.department_id.present?
    Sidekiq::Testing.inline! do
      update_portal_via_api(portal_id: p.id, headers: headers, payload: { portal: portal_hash })
    end
    expect(response).to have_http_status(:ok)
  end

  def build_itsm_portal_department_login_config(_account, department_id)
    ids = Array(department_id).map(&:to_i)
    { 'any' => [{ 'any' => [{ 'name' => 'helpdesk_agent', 'value' => 'true', 'operator' => 'is', 'evaluate_on' => 'user' }],
                  'group_meta' => { 'restrict_edit' => true, 'disable_remove_group' => true } },
                { 'all' => [{ 'name' => 'department_ids', 'operator' => 'includes', 'value' => ids, 'evaluate_on' => 'user' }] }] }
  end

  def create_account_mode_switch_itsm_department_for_portal_and_login!(account)
    ws_id = Workspace.primary_workspace_display_id
    dept = nil
    make_account_current do
      account.make_current
      Workspace.primary_workspace&.make_current
      suffix = SecureRandom.hex(4)
      dept = Itil::Department.create!(name: "AcctModeSwitch ITSM #{suffix}", description: 'account_mode_switch_spec', account_id: account.id, workspace_id: ws_id)
    end
    dept
  end

  before do
    setup_portal_assumptions
    allow_any_instance_of(Subscription).to receive(:sync_extensions_fid).and_return(nil)
    make_account_current do
      setup_multiple_portals_account
      enable_feature(:msp_enable)
    end
  end

  describe 'MSP → ESM: disable MSP on Pro multi-portal (no regressions)' do
    before do
      allow_any_instance_of(PortalAccess).to receive(:push_to_central_v2).and_return(true)
      make_account_current do |acct|
        setup_multiple_portals_account
        enable_feature(:msp_enable)
        acct.subscription.update!(subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN.fetch(:pro))
      end
    end

    it 'returns 200 for disable_msp and keeps the same portals (ids and names) after a prior enable', testID: 'TC-61819628, TC-61819627' do
      account = Account.current.reload
      expect(account.multiple_portals_feature_enabled?).to be true
      expect(account.msp_enabled?).to be false
      itsm_dept = create_account_mode_switch_itsm_department_for_portal_and_login!(account)
      department_for_portal = department_for_login_rule = itsm_dept
      secondary_name = "TC-61819628 secondary #{SecureRandom.hex(4)}"
      secondary_url = "sec-tc-61819628-#{SecureRandom.hex(6)}.example.com"
      payload = portal_payload_for_all_workspaces(portal_name: secondary_name, portal_url: secondary_url, department_id: department_for_portal.id)
      create_portal_via_api(headers: auth_headers, payload: payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      verify_portal_response(json, expected_name: secondary_name, expected_url: secondary_url)
      secondary_portal = account.reload.portals.find(json.dig('portal', 'id'))
      update_portal_login_config_via_api!(secondary_portal, headers: auth_headers, login_type: :specific, configs: build_itsm_portal_department_login_config(account.reload, department_for_login_rule.id))
      expect(account.reload.portals.count).to be > 1
      enable_msp_mode(headers: auth_headers)
      expect(response).to have_http_status(:ok)
      account.reload
      refresh_account_feature_and_msp_cache!(account)
      expect(account.msp_enabled?).to be true
      portal_snapshot_in_msp = account.portals.order(:id).pluck(:id, :name).to_h
      disable_msp_mode(headers: auth_headers)
      expect(response).to have_http_status(:ok)
      account.reload
      refresh_account_feature_and_msp_cache!(account)
      expect(account.msp_enabled?).to be false
      expect(account.features_included?(:msp_plugin)).to be false
      expect(account.portals.order(:id).pluck(:id, :name).to_h).to eq(portal_snapshot_in_msp)
    end
  end

  describe 'ESM → MSP: precheck and enable on ITSM multi-portal Pro' do
    include SolutionsHelper

    before do
      allow_any_instance_of(PortalAccess).to receive(:push_to_central_v2).and_return(true)
      make_account_current do |acct|
        setup_multiple_portals_account
        enable_feature(:msp_enable)
        enable_flag('esm_multiple_portals_itsm')
        acct.subscription.update!(subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN.fetch(:pro))
      end
      @account = Account.current.reload
      expect(@account.multiple_portals_feature_enabled?).to be true
      expect(@account.esm_multiple_portals_itsm?).to be true
      @it_workspace = @account.workspaces.visible.find_by(template_type: Workspace::Constants::TEMPLATE_TYPE[:it])
      expect(@it_workspace).to be_present
      @it_category = @account.solution_categories.find_by(workspace_id: @it_workspace.display_id)
      expect(@it_category).to be_present
      itsm_dept = create_account_mode_switch_itsm_department_for_portal_and_login!(@account)
      @department_for_portal = @department_for_login_rule = itsm_dept
      @account.make_current
      Workspace.primary_workspace&.make_current
      # Folder#update! runs set_workspace_id; with a leaked User.current who lacks the IT workspace in
      # accessible_workspace_ids, validation fails ("Not allowed for this category"). Integration helper
      # does not reset User between examples (unlike spec_helper for unit tests).
      User.reset_current
    end

    it 'returns valid mode_switch_details, then enable maps department login to portal company, IT category to all portals, and leaves main trusted IPs unchanged', testID: 'TC-61819629, TC-61819641, TC-61819637, TC-61819639' do
      account = @account
      it_workspace = @it_workspace
      it_category = @it_category
      expect(account.msp_enabled?).to be false
      allow_any_instance_of(WhitelistedIp).to receive(:create_notification_to_admins)
      allow_any_instance_of(WhitelistedIp).to receive(:update_notification_to_admins)
      make_account_current { enable_feature(:whitelisted_ips) }
      account.reload
      main_portal = account.main_portal_from_cache
      main_wip = main_portal.whitelisted_ip || WhitelistedIp.new(account_id: account.id, portal: main_portal)
      main_wip.assign_attributes(enabled: true, applies_only_to_agents: true, ip_ranges: [{ 'start_ip' => '10.12.1.1', 'end_ip' => '10.12.1.5' }])
      main_wip.load_ip_info('10.12.1.1')
      main_wip.save!
      main_wip_expected = { enabled: main_wip.enabled, applies_only_to_agents: main_wip.applies_only_to_agents, ip_ranges: main_wip.ip_ranges.deep_dup }
      it_category.folders.roots.find_each { |f| f.update!(portal_access_mode: :all) }
      2.times do |i|
        break if it_category.reload.folders.roots.count >= 2
        create_folder(category_id: it_category.id, name: "TC-61819629 IT root #{i}-#{SecureRandom.hex(4)}", workspace_id: it_workspace.display_id).update!(portal_access_mode: :all)
      end
      expect(it_category.reload.folders.roots.count).to be >= 2
      expect(it_category.folders.roots.all?(&:portal_access_mode_all?)).to be true
      department_for_portal = department_for_login_rule = @department_for_portal
      secondary_name = "TC-61819629 secondary #{SecureRandom.hex(4)}"
      secondary_url = "sec-tc-61819629-#{SecureRandom.hex(6)}.example.com"
      portal_payload = portal_payload_for_all_workspaces(portal_name: secondary_name, portal_url: secondary_url, department_id: department_for_portal.id)
      create_portal_via_api(headers: auth_headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      create_json = JSON.parse(response.body)
      verify_portal_response(create_json, expected_name: secondary_name, expected_url: secondary_url)
      secondary_portal = account.reload.portals.find(create_json.dig('portal', 'id'))
      update_portal_login_config_via_api!(secondary_portal, headers: auth_headers, login_type: :specific, configs: build_itsm_portal_department_login_config(account.reload, department_for_login_rule.id))
      expect(account.reload.portals.count).to be > 1
      get '/itil/account_settings/mode_switch_details?esm=true', headers: auth_headers
      expect(response).to have_http_status(:ok)
      details = parsed_response
      expect(details['success']).to be true
      expect(details['applicable']).to be true
      expect(details['valid']).to be true
      expect(details['portals_to_review']).to eq([])
      expect(details['solution_categories_to_review']).to eq([])
      enable_msp_mode(headers: auth_headers)
      expect(response).to have_http_status(:ok)
      account.reload
      refresh_account_feature_and_msp_cache!(account)
      expect(account.msp_enabled?).to be true
      expect(secondary_portal.reload.login_config).to be_nil
      expect(secondary_portal.department_id).to eq(department_for_login_rule.id)
      all_portal_ids = account.portals.ids.sort
      expect(it_category.reload.portal_ids.sort).to eq(all_portal_ids)
      main_portal.reload
      wip_after = main_portal.whitelisted_ip
      expect(wip_after).to be_present
      expect(wip_after.enabled).to eq(main_wip_expected[:enabled])
      expect(wip_after.applies_only_to_agents).to eq(main_wip_expected[:applies_only_to_agents])
      expect(wip_after.ip_ranges).to eq(main_wip_expected[:ip_ranges])
    end

    it 'returns 200 from mode_switch_details with success but not valid, listing every portal and the IT category when logins conflict and folder portal visibility is mixed', testID: 'TC-61819630, TC-61819631, TC-61819632, TC-61819659, TC-61819660, TC-61819663, TC-61819661' do
      account = @account
      it_workspace = @it_workspace
      it_category = @it_category
      main_portal = account.main_portal_from_cache
      roots = it_category.reload.folders.roots.order(:id).to_a
      while roots.size < 2
        roots << create_folder(category_id: it_category.id, name: "TC-61819630 f#{roots.size}-#{SecureRandom.hex(4)}", workspace_id: it_workspace.display_id)
      end
      f1 = roots[0]
      f2 = roots[1]
      f1.update!(portal_access_mode: :specific)
      f1.portal_ids = [main_portal.id]
      f1.save!(validate: false)
      f2.update!(portal_access_mode: :all)
      roots.drop(2).each { |f| f.update!(portal_access_mode: :all) }
      department_for_portal = department_for_login_rule = @department_for_portal
      secondary_name = "TC-61819630 s1 #{SecureRandom.hex(4)}"
      secondary_url = "sec-tc-61819630-s1-#{SecureRandom.hex(6)}.example.com"
      portal_payload = portal_payload_for_all_workspaces(portal_name: secondary_name, portal_url: secondary_url, department_id: department_for_portal.id)
      create_portal_via_api(headers: auth_headers, payload: portal_payload)
      expect(response).to have_http_status(:created)
      create_json = JSON.parse(response.body)
      secondary_portal = account.reload.portals.find(create_json.dig('portal', 'id'))
      secondary_s2_name = "TC-61819630 s2 #{SecureRandom.hex(4)}"
      secondary_s2_url = "sec-tc-61819630-s2-#{SecureRandom.hex(6)}.example.com"
      s2_payload = portal_payload_for_all_workspaces(portal_name: secondary_s2_name, portal_url: secondary_s2_url, department_id: department_for_portal.id)
      create_portal_via_api(headers: auth_headers, payload: s2_payload)
      expect(response).to have_http_status(:created)
      s2_json = JSON.parse(response.body)
      secondary_s2_portal = account.reload.portals.find(s2_json.dig('portal', 'id'))
      main_title_only_login = { 'any' => [{ 'any' => [{ 'name' => 'title', 'value' => 'true', 'operator' => 'is', 'evaluate_on' => 'user' }] }] }
      update_portal_login_config_via_api!(main_portal, headers: auth_headers, login_type: :specific, configs: main_title_only_login)
      dept_plus_title_login = build_itsm_portal_department_login_config(account.reload, department_for_login_rule.id)
      dept_plus_title_login['any'][1]['all'] << { 'name' => 'title', 'value' => 'true', 'operator' => 'is', 'evaluate_on' => 'user' }
      update_portal_login_config_via_api!(secondary_portal, headers: auth_headers, login_type: :specific, configs: dept_plus_title_login)
      update_portal_login_config_via_api!(secondary_s2_portal, headers: auth_headers, login_type: :all, configs: {})
      get '/itil/account_settings/mode_switch_details?esm=true', headers: auth_headers
      expect(response).to have_http_status(:ok)
      details = parsed_response
      expect(details['success']).to be true
      expect(details['valid']).to be false
      portal_rows = details['portals_to_review']
      expect(portal_rows.size).to eq(3)
      expect(portal_rows.map { |p| p['id'].to_i }).to contain_exactly(main_portal.id, secondary_portal.id, secondary_s2_portal.id)
      expect(portal_rows.map { |p| p['name'] }).to contain_exactly(main_portal.name, secondary_portal.name, secondary_s2_portal.name)
      expect(details['solution_categories_to_review'].size).to eq(1)
      cat_row = details['solution_categories_to_review'].first
      expect(cat_row['id'].to_i).to eq(it_category.id)
      expect(cat_row['name']).to eq(it_category.name)
    end
  end

  describe 'MSP → ESM: disable MSP with trusted IPs, category mapping, and login restore' do
    include SolutionsHelper

    before do
      allow_any_instance_of(PortalAccess).to receive(:push_to_central_v2).and_return(true)
      make_account_current do |acct|
        setup_multiple_portals_account
        enable_feature(:msp_enable)
        enable_flag('esm_multiple_portals_itsm')
        acct.subscription.update!(subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN.fetch(:pro))
      end
      @account = Account.current.reload
      expect(@account.multiple_portals_feature_enabled?).to be true
      expect(@account.esm_multiple_portals_itsm?).to be true
      @it_workspace = @account.workspaces.visible.find_by(template_type: Workspace::Constants::TEMPLATE_TYPE[:it])
      expect(@it_workspace).to be_present
      @it_category = @account.solution_categories.find_by(workspace_id: @it_workspace.display_id)
      expect(@it_category).to be_present
      itsm_dept = create_account_mode_switch_itsm_department_for_portal_and_login!(@account)
      @department_for_portal = @department_for_login_rule = itsm_dept
      @account.make_current
      Workspace.primary_workspace&.make_current
      # Folder#update! runs set_workspace_id; with a leaked User.current who lacks the IT workspace in
      # accessible_workspace_ids, validation fails ("Not allowed for this category"). Integration helper
      # does not reset User between examples (unlike spec_helper for unit tests).
      User.reset_current
    end

    it 'returns 200 for disable_msp, mirrors main trusted IPs to the secondary, maps IT folders via category portals, and restores department login using the MSP company id', testID: 'TC-61819640, TC-61819638, TC-61819636' do
      account = @account
      it_workspace = @it_workspace
      it_category = @it_category
      department_for_portal = department_for_login_rule = @department_for_portal
      it_category.folders.roots.find_each { |f| f.update!(portal_access_mode: :all) }
      while it_category.reload.folders.roots.count < 2
        create_folder(category_id: it_category.id, name: "TC-61819640 IT root #{it_category.folders.roots.count}-#{SecureRandom.hex(4)}", workspace_id: it_workspace.display_id).update!(portal_access_mode: :all)
      end
      allow_any_instance_of(WhitelistedIp).to receive(:create_notification_to_admins)
      allow_any_instance_of(WhitelistedIp).to receive(:update_notification_to_admins)
      make_account_current { enable_feature(:whitelisted_ips) }
      account.reload
      main_portal = account.main_portal_from_cache
      main_wip = main_portal.whitelisted_ip || WhitelistedIp.new(account_id: account.id, portal: main_portal)
      main_wip.assign_attributes(enabled: true, applies_only_to_agents: true, ip_ranges: [{ 'start_ip' => '10.44.1.1', 'end_ip' => '10.44.1.9' }])
      main_wip.load_ip_info('10.44.1.1')
      main_wip.save!
      expected_wip = { enabled: main_wip.enabled, applies_only_to_agents: main_wip.applies_only_to_agents, ip_ranges: main_wip.ip_ranges.deep_dup }
      s1_name = "TC-61819640 s1 #{SecureRandom.hex(4)}"
      s1_url = "sec-tc-61819640-s1-#{SecureRandom.hex(6)}.example.com"
      create_portal_via_api(headers: auth_headers, payload: portal_payload_for_all_workspaces(portal_name: s1_name, portal_url: s1_url, department_id: department_for_portal.id))
      expect(response).to have_http_status(:created)
      s1_json = JSON.parse(response.body)
      s1_portal = account.reload.portals.find(s1_json.dig('portal', 'id'))
      update_portal_login_config_via_api!(s1_portal, headers: auth_headers, login_type: :specific, configs: build_itsm_portal_department_login_config(account.reload, department_for_login_rule.id))
      enable_msp_mode(headers: auth_headers)
      expect(response).to have_http_status(:ok)
      account.reload
      refresh_account_feature_and_msp_cache!(account)
      expect(account.msp_enabled?).to be true
      s1_portal.reload
      company_id_in_msp = s1_portal.department_id
      expect(company_id_in_msp).to eq(department_for_login_rule.id)
      it_category.reload
      make_account_current { it_category.portal_ids = [s1_portal.id]; it_category.save!(validate: false) }
      Sidekiq::Testing.inline! { disable_msp_mode(headers: auth_headers) }
      expect(response).to have_http_status(:ok)
      account.reload
      refresh_account_feature_and_msp_cache!(account)
      expect(account.msp_enabled?).to be false
      expect(account.features_included?(:msp_plugin)).to be false
      main_portal.reload
      s1_portal.reload
      expect(main_portal.whitelisted_ip).to be_present
      expect(s1_portal.whitelisted_ip).to be_present
      expect(main_portal.whitelisted_ip.enabled).to eq(expected_wip[:enabled])
      expect(s1_portal.whitelisted_ip.enabled).to eq(expected_wip[:enabled])
      expect(main_portal.whitelisted_ip.applies_only_to_agents).to eq(expected_wip[:applies_only_to_agents])
      expect(s1_portal.whitelisted_ip.applies_only_to_agents).to eq(expected_wip[:applies_only_to_agents])
      expect(main_portal.whitelisted_ip.ip_ranges).to eq(expected_wip[:ip_ranges])
      expect(s1_portal.whitelisted_ip.ip_ranges).to eq(expected_wip[:ip_ranges])
      it_category.reload.folders.roots.each { |folder| expect(folder.portal_access_mode_specific?).to be true; expect(folder.portal_ids).to match_array([s1_portal.id]) }
      lc = s1_portal.login_config
      expect(lc).to be_present
      expect(lc.login_type).to eq('specific')
      config = lc.login_configs
      expect(config).to be_a(Hash)
      dept_rule_value = config.dig('any', 1, 'all', 0, 'value') || config.dig('any', 1, 'any', 0, 'value')
      expect(dept_rule_value).to be_present
      expect(dept_rule_value.first.to_i).to eq(company_id_in_msp)
    end
  end

  describe 'MSP → ESM: Starter plan drops multi-portal then deletes secondary portals on disable' do
    before do
      allow_any_instance_of(PortalAccess).to receive(:push_to_central_v2).and_return(true)
      make_account_current do |acct|
        setup_multiple_portals_account
        enable_feature(:msp_enable)
        acct.subscription.update!(subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN.fetch(:pro))
      end
    end

    it 'returns 200 for disable_msp on Starter without ITSM multi-portal, removes secondary portals, and keeps the original main portal', testID: 'TC-61819643' do
      account = Account.current.reload
      expect(account.multiple_portals_feature_enabled?).to be true
      expect(account.msp_enabled?).to be false
      main_portal_id = account.main_portal_from_cache.id
      itsm_dept = create_account_mode_switch_itsm_department_for_portal_and_login!(account)
      department_for_portal = department_for_login_rule = itsm_dept
      secondary_name = "TC-61819643 secondary #{SecureRandom.hex(4)}"
      secondary_url = "sec-tc-61819643-#{SecureRandom.hex(6)}.example.com"
      payload = portal_payload_for_all_workspaces(portal_name: secondary_name, portal_url: secondary_url, department_id: department_for_portal.id)
      create_portal_via_api(headers: auth_headers, payload: payload)
      expect(response).to have_http_status(:created)
      json = JSON.parse(response.body)
      verify_portal_response(json, expected_name: secondary_name, expected_url: secondary_url)
      secondary_portal = account.reload.portals.find(json.dig('portal', 'id'))
      update_portal_login_config_via_api!(secondary_portal, headers: auth_headers, login_type: :specific, configs: build_itsm_portal_department_login_config(account.reload, department_for_login_rule.id))
      expect(account.reload.portals.count).to be > 1
      enable_msp_mode(headers: auth_headers)
      expect(response).to have_http_status(:ok)
      account.reload
      refresh_account_feature_and_msp_cache!(account)
      expect(account.msp_enabled?).to be true
      make_account_current { Account.current.subscription.update!(subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN.fetch(:starter)); Account.current.features.multiple_portals_itsm.destroy if Account.current.features_included?(:multiple_portals_itsm); Account.current.clear_account_features_cache }
      make_account_current { clear_flag('esm_multiple_portals_itsm') }
      account.reload
      refresh_account_feature_and_msp_cache!(account)
      expect(account.subscription.subscription_plan_id).to eq(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN.fetch(:starter))
      expect(account.multiple_portals_feature_enabled?).to be false
      expect(account.msp_enabled?).to be true
      expect(account.portals.count).to be > 1
      disable_msp_mode(headers: auth_headers)
      expect(response).to have_http_status(:ok)
      account.reload
      refresh_account_feature_and_msp_cache!(account)
      expect(account.msp_enabled?).to be false
      expect(account.features_included?(:msp_plugin)).to be false
      expect(account.portals.count).to eq(1)
      sole = account.portals.first
      expect(sole.id).to eq(main_portal_id)
      expect(sole.main_portal?).to be true
    end
  end
end
