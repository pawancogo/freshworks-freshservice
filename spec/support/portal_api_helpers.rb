# frozen_string_literal: true

# Shared helpers module for Portal API integration tests
module PortalApiHelpers
  include UsersHelper

  # Portal limit validation uses +max_workspaces_limit+ on paid accounts; trial accounts
  # use a separate cap. For integration examples that assert the workspace portal limit
  # message, temporarily set subscription to active, clear subscription cache, then
  # restore the prior state (e.g. trial) so the shared account is unchanged for other specs.
  #
  # Unless the account already has an active explore-plan trial, also exercises
  # +/api/_/trial-subscription+ (POST activate after subscription is set active, then PUT cancel
  # in +ensure+ before restoring subscription state). Optional +headers+ merges into the
  # session request; session cookie defaults from +user+ when omitted.
  def with_subscription_active_for_portal_limits(headers: nil, trial_plan: nil)
    previous_state = nil
    explore_trial_started = false
    api_headers = merge_portal_private_headers(headers)
    previous_state, had_active_explore = portal_limits_activate_paid_subscription_state
    explore_trial_started = portal_limits_start_explore_trial_unless_present(
      api_headers: api_headers,
      trial_plan: trial_plan,
      had_active_explore_at_entry: had_active_explore
    )
    # Full-stack requests clear +Account.current+; portal specs use +let(:account) { Account.current }+.
    make_account_current
    yield
  ensure
    portal_limits_restore_subscription_after_portal_limits(
      explore_trial_started: explore_trial_started,
      api_headers: api_headers,
      previous_state: previous_state
    )
  end

  # Setup portal assumptions (SSL mocking, FreshID stub, etc.)
  def setup_portal_assumptions
    allow(Rails.env).to receive(:staging?).and_return(true)
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow_any_instance_of(Portal).to receive(:enqueue_ssl_status_poller).and_return(true)
    allow_any_instance_of(Account).to receive(:skip_portal_cname_chk?).and_return(true)
    # Avoid domain mapping update to main pod on portal URL change (prevents 500 when connect_main_pod fails without setting errors)
    allow(Fdadmin::ApiCalls).to receive(:non_global_pods?).and_return(false)
    # Stub FreshID portal API - same pattern as fake_freshid_v2 GrpcMock stubs used in other integration tests
    setup_freshid_portal_stub
  end

  # Stub Freshid::V2::Models::Portal create/update/destroy to avoid real gRPC calls
  def setup_freshid_portal_stub
    stub_portal_response = OpenStruct.new(id: "stub-portal-#{SecureRandom.hex(4)}")
    allow(Freshid::V2::Models::Portal).to receive(:create).and_return(stub_portal_response)
    allow_any_instance_of(Freshid::V2::Models::Portal).to receive(:update).and_return(stub_portal_response)
    allow_any_instance_of(Freshid::V2::Models::Portal).to receive(:destroy).and_return(true)
  end

  # Setup account for multiple portals feature
  def setup_multiple_portals_account
    make_account_current do |account|
      # Enable multiple portals feature
      account.features.multiple_portals_itsm.create unless account.features_included?(:multiple_portals_itsm)
      account.enable_mee_multiple_portals_erm!
      account.enable_esm_multiple_portals_itsm!
      enable_feature(:multiple_portals_itsm)
      # Ensure account is not MSP enabled (required for validate_access_permission)
      account.features.msp_plugin.destroy if account.features_included?(:msp_plugin)
      account.clear_account_features_cache
      # Ensure main portal has workspace_shared_settings entry for global workspace
      setup_main_portal_workspace_mapping(account)
    end
  end

  # Setup workspace_shared_settings for main portal to global workspace
  # This is required for portal deletion validation to work correctly
  def setup_main_portal_workspace_mapping(account)
    main_portal = account.main_portal
    return unless main_portal && account.esm_multiple_portals_itsm?

    existing_setting = WorkspaceSharedSetting.find_by(
      account_id: account.id,
      workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
      setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
      setting_id: main_portal.id
    )
    return if existing_setting

    system_user = account.system_user_from_cache
    created_by_user_id = system_user&.id || account.users.admin.first&.id || account.users.first&.id
    return unless created_by_user_id

    WorkspaceSharedSetting.create!(
      account_id: account.id,
      workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
      setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
      setting_id: main_portal.id,
      created_by: created_by_user_id
    )
  end

  # Create portal payload for all workspaces
  def portal_payload_for_all_workspaces(portal_name:, portal_url: nil, **options)
    payload = {
      portal: {
        name: portal_name,
        language: 'en',
        ssl_enabled: false,
        mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_ALL
      }.merge(options)
    }
    payload[:portal][:portal_url] = portal_url if portal_url.present?
    payload
  end

  # Create portal payload for specific workspaces
  def portal_payload_for_specific_workspaces(portal_name:, workspace_ids:, portal_url: nil, **options)
    payload = {
      portal: {
        name: portal_name,
        language: 'en',
        ssl_enabled: false,
        workspace_display_ids: workspace_ids,
        mapped_workspaces: Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
      }.merge(options)
    }
    payload[:portal][:portal_url] = portal_url if portal_url.present?
    payload
  end

  # Create portal via API
  def create_portal_via_api(headers:, payload:)
    headers['HTTP_COOKIE'] ||= generate_cookie(user)
    headers['Content-Type'] = 'application/json'
    post '/api/_/portals', params: payload, as: :json, headers: headers
  end

  # Update portal via API
  def update_portal_via_api(portal_id:, headers:, payload:)
    headers['HTTP_COOKIE'] ||= generate_cookie(user)
    headers['Content-Type'] = 'application/json'
    put "/api/_/portals/#{portal_id}", params: payload, as: :json, headers: headers
  end

  # Clone portal via API
  def clone_portal_via_api(portal_id:, headers:)
    headers['HTTP_COOKIE'] ||= generate_cookie(user)
    headers['Content-Type'] = 'application/json'
    post "/api/_/portals/#{portal_id}/clone", headers: headers
  end

  # Delete portal via API
  def delete_portal_via_api(portal_id:, headers:)
    headers['HTTP_COOKIE'] ||= generate_cookie(user)
    headers['Content-Type'] = 'application/json'
    delete "/api/_/portals/#{portal_id}", headers: headers
  end

  # Get portal via API
  def get_portal_via_api(portal_id:, headers:)
    headers['HTTP_COOKIE'] ||= generate_cookie(user)
    get "/api/_/portals/#{portal_id}", headers: headers
  end

  # List portals via API
  def list_portals_via_api(headers:, params: {})
    headers['HTTP_COOKIE'] ||= generate_cookie(user)
    get '/api/_/portals', params: params, headers: headers
  end

  # Activate explore-plan trial (POST /api/_/trial-subscription). Requires session headers
  # (+HTTP_COOKIE+); see +merge_portal_private_headers+.
  def activate_trial_subscription_via_api(headers:, trial_plan:)
    h = merge_portal_private_headers(headers)
    h['Content-Type'] = 'application/json'
    post '/api/_/trial-subscription', params: { trial_subscription: { trial_plan: trial_plan } }, as: :json, headers: h
  end

  # Cancel active explore-plan trial (PUT /api/_/trial-subscription/cancel).
  def cancel_trial_subscription_via_api(headers:)
    h = merge_portal_private_headers(headers)
    h['Content-Type'] = 'application/json'
    put '/api/_/trial-subscription/cancel', headers: h
  end

  # Verify portal created for all workspaces via API
  def verify_portal_for_all_workspaces(portal_id, headers:)
    get_portal_via_api(portal_id: portal_id, headers: headers)
    expect(response).to have_http_status(:ok)
    json = JSON.parse(response.body)
    workspace_ids = json.dig('portal', 'workspaces')&.map { |w| w['display_id'] || w['id'] } || []
    expect(workspace_ids).to include(Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  # Verify portal response structure
  def verify_portal_response(json_response, expected_name: nil, expected_url: nil)
    expect(json_response).to have_key('portal')
    portal_data = json_response['portal']
    expect(portal_data).to have_key('id')
    expect(portal_data['name']).to eq(expected_name) if expected_name
    if expected_url
      # Remove "http://" or "https://" prefix from portal_url for comparison
      portal_url_from_response = portal_data['portal_url'].to_s.gsub(%r{^https?://}, '')
      expect(portal_url_from_response).to eq(expected_url)
    end
    portal_data
  end

  # Setup admin user with play god permission
  def setup_admin_with_play_god
    User.find_by(email: 'sample@freshservice.com')
  end

  # Setup admin user without play god permission
  # Creates a non-admin IT Agent user for testing access restrictions
  def setup_admin_without_play_god
    add_test_agent(Account.current, {
      test_email: 'nonadmin@test.com',
      test_name: 'Non-Admin Agent',
      role: Account.current.roles.find_by(name: 'IT Agent').id
    })
  end

  # Check if account has no-code portal using application code
  # Based on Portal#portal_designer? which checks:
  # - account.portal_designer? (checks Redis key)
  # - portal_designer_key_set? (checks BaseRedis.get_key for portal-specific key)
  # - account.features_included?(:layout_customization)
  def account_has_no_code_portal?(account)
    # Check if any portal has portal_designer enabled
    # portal_designer? checks: account.portal_designer? && portal_designer_key_set? && layout_customization feature
    account.portals.any?(&:portal_designer?)
  end

  # Setup account as V1/V2 without no-code portal
  def setup_v1_v2_without_no_code_account
    make_account_current do |account|
      setup_base_portal_features(account)
      account.features.layout_customization.destroy if account.features_included?(:layout_customization)
      account.clear_account_features_cache
    end
  end

  # Setup account as V2 with no-code portal
  def setup_v2_with_no_code_account
    make_account_current do |account|
      setup_base_portal_features(account)
      account.enable_support_v2 unless account.support_v2_enabled?
      account.features.layout_customization.create unless account.features_included?(:layout_customization)
      account.clear_account_features_cache
      enable_portal_designer_for_account(account)
    end
  end

  private

  def merge_portal_private_headers(headers)
    h = (headers || {}).stringify_keys
    h['HTTP_COOKIE'] ||= generate_cookie(user)
    h['Content-Type'] ||= 'application/json'
    h['Accept'] ||= 'application/json'
    h
  end

  # Valid explore-trial targets are +SubscriptionPlan::SUBSCRIPTION_PLAN_IDS.keys[10..-1]+;
  # pick a plan id strictly higher than the account's current subscription plan (delegator rule).
  def default_higher_explore_trial_plan_id
    make_account_current do |account|
      plan_id = account.subscription.subscription_plan_id
      allowed = SubscriptionPlan::SUBSCRIPTION_PLAN_IDS.keys[10..-1]
      allowed.select { |id| id > plan_id }.max
    end
  end

  def stub_workato_recipes_for_trial_subscription
    return unless defined?(WebMock)

    WebMock.stub_request(:get, %r{\Ahttps://www\.workato\.com/api/managed_users/[^/]+/recipes\z}).
      to_return(status: 200, body: '', headers: { 'Content-Type' => 'application/json' })
  end

  def portal_limits_activate_paid_subscription_state
    previous_state = nil
    had_active_explore_at_entry = false
    make_account_current do |current_account|
      had_active_explore_at_entry = current_account.active_trial_subscription.present?
      previous_state = current_account.subscription.reload.state
      current_account.subscription.update_column(:state, Subscription::ACTIVE)
      current_account.clear_subscription_from_cache
    end
    [previous_state, had_active_explore_at_entry]
  end

  def portal_limits_start_explore_trial_unless_present(api_headers:, trial_plan:, had_active_explore_at_entry:)
    return false if had_active_explore_at_entry

    plan_id = trial_plan || default_higher_explore_trial_plan_id
    return false unless plan_id

    stub_workato_recipes_for_trial_subscription
    status204 = false
    RSpec::Mocks.with_temporary_scope do
      allow_any_instance_of(Account).to receive(:try_higher_plan_enabled?).and_return(true)
      activate_trial_subscription_via_api(headers: api_headers, trial_plan: plan_id)
      status204 = (response.status == 204)
    end
    status204
  end

  def portal_limits_restore_subscription_after_portal_limits(explore_trial_started:, api_headers:, previous_state:)
    if explore_trial_started
      stub_workato_recipes_for_trial_subscription
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(Account).to receive(:try_higher_plan_enabled?).and_return(true)
        cancel_trial_subscription_via_api(headers: api_headers)
      end
      make_account_current
    end
    return unless previous_state

    make_account_current do |current_account|
      current_account.subscription.update_column(:state, previous_state)
      current_account.clear_subscription_from_cache
    end
  end

  def setup_base_portal_features(account)
    account.features.multiple_portals_itsm.create unless account.features_included?(:multiple_portals_itsm)
    account.enable_esm_multiple_portals_itsm!
    enable_feature(:multiple_portals_itsm)
    account.features.msp_plugin.destroy if account.features_included?(:msp_plugin)
    account.clear_account_features_cache
  end

  def enable_portal_designer_for_account(account)
    portal = account.portals.first || account.main_portal
    return unless portal&.respond_to?(:enable_portal_designer!)

    portal.enable_portal_designer!
  end
end

RSpec.configure do |config|
  config.include PortalApiHelpers, type: :request
end
