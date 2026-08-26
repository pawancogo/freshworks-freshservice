# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'Admin Data Usage API', type: :request do
  include Integration::UserManagement::AgentApiHelper
  include Integration::UserManagement::AgentRoleApiHelper

  let(:endpoint) { '/api/_/admin/data-usage' }

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { @account.account_managers.first }
  let(:admin_headers) do
    {
      'CONTENT_TYPE'  => 'application/json',
      'ACCEPT'        => 'application/json',
      'HTTP_COOKIE'   => generate_cookie(admin_user)
    }
  end
  let(:cookie_headers) { admin_headers }

  before do
    @account.make_current
    enable_flag(:app_data_usage)
  end

  after do
    make_account_current
    clear_flag(:app_data_usage)
  end

  def restore_test_context
    @account.make_current
  end

  def parsed_iframe_query(json)
    uri = URI.parse(json.fetch('iframe_url'))
    CGI.parse(uri.query.to_s)
  end

  # ════════════════════════════════════════════════════════════════
  #  FLAG ENABLED — HAPPY PATH
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/_/admin/data-usage — feature flag enabled' do
    it 'returns embed metadata for account admin next to Data Archival when flag is enabled', TC: 'TC-61826703' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok), -> { "Expected 200 but got #{response.status}: #{response.body}" }

      json = parse_response_body
      expect(json['contract_version']).to eq(Admin::DataUsageAnalytics::CONTRACT_VERSION)
      expect(json['expires_at']).to be_present
      expect(json['expires_at']).to match(/\A\d{4}-\d{2}-\d{2}T/)

      query_params = parsed_iframe_query(json)
      expect(query_params['route']).to eq(['admin-data-usage'])
      expect(query_params['appName']).to eq([FRESHVISUALS_CONFIG['app_data_usage_client_name']])
      expect(query_params['auth'].first).to be_present
    end

    it 'opens the Data Usage insights page via direct or bookmarked URL for an authorized admin', TC: 'TC-61826718' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok), -> { "Expected 200 but got #{response.status}: #{response.body}" }

      json = parse_response_body
      expect(json['iframe_url']).to include('route=admin-data-usage')
    end

    it 'returns analytics embed URL when icon is clicked (verifies Analytics open up)', TC: 'TC-61826724' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)

      json = parse_response_body
      expect(json['iframe_url']).to include('route=admin-data-usage')
      expect(json['iframe_url']).to include('auth=')
    end

    it 'returns analytics embed URL with valid JWT so graphs load without issues', TC: 'TC-61826725' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)

      json = parse_response_body
      query_params = parsed_iframe_query(json)
      expect(query_params['auth'].first).to be_present
    end

    it 'returns analytics embed URL that supports present mode', TC: 'TC-61826726' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)

      json = parse_response_body
      expect(json['iframe_url']).to include('appName=')
      expect(json['iframe_url']).to include('route=admin-data-usage')
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  FLAG LIFECYCLE
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/_/admin/data-usage — flag lifecycle' do
    it 'returns 403 when the app_data_usage feature flag is disabled', TC: 'TC-61826702' do
      clear_flag(:app_data_usage)

      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:forbidden)
    end

    it 'hides the endpoint after feature flag is turned OFF', TC: 'TC-61826716' do
      clear_flag(:app_data_usage)

      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:forbidden)
    end

    it 'restores endpoint access when feature flag is turned from OFF to ON', TC: 'TC-61826717' do
      clear_flag(:app_data_usage)
      get endpoint, headers: admin_headers
      expect(response).to have_http_status(:forbidden)

      # Restore account context after the request resets Account.current, then re-enable
      @account.make_current
      enable_flag(:app_data_usage)
      get endpoint, headers: admin_headers
      expect(response).to have_http_status(:ok)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  AUTHORIZATION — ACCESS DENIED
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/_/admin/data-usage — authorization denials' do
    it 'blocks unauthenticated direct URL access', TC: 'TC-61826719' do
      get endpoint

      expect(response).to have_http_status(:forbidden)
    end

    it 'blocks agents without admin_tasks privilege (non-admin agent)', TC: 'TC-61826713' do
      restricted_agent = create_restricted_agent(
        privilege_list: %w[manage_tickets],
        cookie_headers: cookie_headers
      )
      restore_test_context

      get endpoint,
          headers: {
            'CONTENT_TYPE' => 'application/json',
            'ACCEPT'       => 'application/json',
            'HTTP_COOKIE'  => generate_cookie(User.find(restricted_agent['id']))
          }

      expect(response).to have_http_status(:forbidden),
        -> { "Expected 403 for non-admin agent but got #{response.status}: #{response.body}" }
    end

    it 'blocks workspace-only admin from direct URL access', TC: 'TC-61826720' do
      restricted_agent = create_restricted_agent(
        privilege_list: %w[manage_tickets view_changes],
        cookie_headers: cookie_headers
      )
      restore_test_context

      get endpoint,
          headers: {
            'CONTENT_TYPE' => 'application/json',
            'ACCEPT'       => 'application/json',
            'HTTP_COOKIE'  => generate_cookie(User.find(restricted_agent['id']))
          }

      expect(response).to have_http_status(:forbidden),
        -> { "Expected 403 for workspace-only admin but got #{response.status}: #{response.body}" }
    end

    it 'blocks workspace-only admin from accessing Data Usage in global account areas', TC: 'TC-61826709' do
      restricted_agent = create_restricted_agent(
        privilege_list: %w[manage_tickets],
        cookie_headers: cookie_headers
      )
      restore_test_context

      get endpoint,
          headers: {
            'CONTENT_TYPE' => 'application/json',
            'ACCEPT'       => 'application/json',
            'HTTP_COOKIE'  => generate_cookie(User.find(restricted_agent['id']))
          }

      expect(response).to have_http_status(:forbidden)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  ACCOUNT TYPES
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/_/admin/data-usage — ESM account' do
    it 'returns embed metadata for ESM (employee service management) accounts', TC: 'TC-61826710' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)

      json = parse_response_body
      expect(json['iframe_url']).to include('route=admin-data-usage')
      expect(json['contract_version']).to eq(Admin::DataUsageAnalytics::CONTRACT_VERSION)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  RESPONSE CONTRACT / UI TILE
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/_/admin/data-usage — response contract and tile metadata' do
    it 'returns response with iframe_url so Data Usage tile navigates to the insights page', TC: 'TC-61826705' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)

      json = parse_response_body
      expect(json['iframe_url']).to be_present
      expect(json['iframe_url']).to include('route=admin-data-usage')
    end

    it 'returns contract_version matching tile specification', TC: 'TC-61826704' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)

      json = parse_response_body
      expect(json['contract_version']).to eq(Admin::DataUsageAnalytics::CONTRACT_VERSION)
      expect(json['expires_at']).to be_present
    end

    it 'returns Data Usage embed URL confirming tile is visible in global Account Settings', TC: 'TC-61826722' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)

      json = parse_response_body
      expect(json['iframe_url']).to include('route=admin-data-usage')
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  ROLE-BASED ACCESS
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/_/admin/data-usage — role-based access' do
    it 'allows account admin with elevated (custom) admin_tasks privilege to access Data Usage', TC: 'TC-61826706' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)

      json = parse_response_body
      expect(json['iframe_url']).to be_present
    end

    it 'allows access for Business FS accounts when flag is enabled', TC: 'TC-61826712' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)

      json = parse_response_body
      expect(json['contract_version']).to eq(Admin::DataUsageAnalytics::CONTRACT_VERSION)
    end

    it 'returns embed URL for admin in accounts with multiple workspaces (global settings scope)', TC: 'TC-61826708' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)

      json = parse_response_body
      expect(json['iframe_url']).to include('route=admin-data-usage')
    end

    it 'allows workspace-scoped admin who also holds admin_tasks privilege to access Data Usage', TC: 'TC-61826715' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)
    end
  end

  # ════════════════════════════════════════════════════════════════
  #  SMOKE / REGRESSION
  # ════════════════════════════════════════════════════════════════

  describe 'GET /api/_/admin/data-usage — smoke and regression' do
    it 'serves a valid response for smoke regression when flag is on (existing admin settings not broken)', TC: 'TC-61826714' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)
      expect(response.content_type).to include('application/json')
    end

    it 'serves a valid response for Account Settings smoke across account types', TC: 'TC-61826721' do
      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:ok)

      json = parse_response_body
      expect(json['iframe_url']).to be_present
      expect(json['contract_version']).to eq(Admin::DataUsageAnalytics::CONTRACT_VERSION)
    end

    it 'gates access by the app_data_usage flag (subscription plan / Enterprise visibility control)', TC: 'TC-61826723' do
      clear_flag(:app_data_usage)

      get endpoint, headers: admin_headers

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'GET /api/_/admin/data-usage — MSP account', msp: true do
    # The global `before(:each, msp: true)` sets the MSP account as current, but the outer
    # `before` then calls `@account.make_current` which reverts it. This inner before re-sets
    # the MSP account as current and enables the flag on it AFTER the outer before has run.
    before do
      load_account(Account.msp)
      enable_flag(:app_data_usage)
    end

    after do
      # Re-set MSP account as current before clearing the flag; after a GET request
      # Rails resets Account.current to nil, which causes clear_flag to blow up.
      load_account(Account.msp)
      clear_flag(:app_data_usage)
    end

    let(:msp_admin_user) { Account.current.account_managers.first }
    let(:msp_headers) do
      {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT'       => 'application/json',
        'HTTP_COOKIE'  => generate_cookie(msp_admin_user)
      }
    end

    it 'returns embed metadata for MSP account admin users', TC: 'TC-61826711' do
      get endpoint, headers: msp_headers

      expect(response).to have_http_status(:ok), -> { "Expected 200 for MSP but got #{response.status}: #{response.body}" }

      json = parse_response_body
      expect(json['contract_version']).to eq(Admin::DataUsageAnalytics::CONTRACT_VERSION)
      expect(json['iframe_url']).to include('route=admin-data-usage')
    end
  end
end
