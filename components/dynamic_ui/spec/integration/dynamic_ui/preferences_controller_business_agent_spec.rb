# frozen_string_literal: true

require 'integration_spec_helper'

RSpec.describe 'API DynamicUi::PreferencesController — business agents', type: :request do
  include Integration::DynamicUi::PreferencesApiHelper
  include UsersHelper

  def lnb_payload(widgets_array)
    { preference: { widgets: widgets_array } }.to_json
  end

  def widgets_from_get
    JSON.parse(response.body).fetch('widgets')
  end

  def full_lnb_widgets_payload(pinned: true)
    DynamicUi::LnbConstants::LNB_IDS.map do |id|
      { 'identifier' => id, 'pinned' => pinned }
    end
  end

  describe 'business agent LNB preferences' do
    before do
      make_account_current do |account|
        enable_flag(:emb_lnb_customisation)
        stub_business_agent_addon
        allow(account).to receive(:esm_cloud_type?).and_return(false)
      end
    end

    after do
      make_account_current do
        clear_flag(:emb_lnb_customisation)
      end
    end

    let!(:business_agent_user) do
      add_test_agent(
        Account.current,
        license_type: Agent.license_types['business_agent'],
        test_email: "ba_dynamic_ui_prefs_#{SecureRandom.hex(6)}@example.test"
      )
    end

    let(:business_agent_headers) do
      {
        'CONTENT_TYPE' => 'application/json',
        'ACCEPT' => 'application/json',
        'Authorization' => generate_authorization_header(business_agent_user),
        'HTTP_COOKIE' => generate_cookie(business_agent_user)
      }
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Verify business agent user has correct privilege flags for LNB customization
    # Impact: Ensures test setup correctly reflects business agent authorization model
    it 'exercises business_team_addon_agent privilege filtering (non-ESM business agent)' do
      expect(business_agent_user.reload.business_agent?).to be(true)
      expect(business_agent_user.business_team_addon_agent?).to be(true)
    end

    describe 'GET /api/_/dynamic_ui/preferences/:module_type' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Business agent retrieves LNB preferences with widgets array
      # Impact: Validates that business agents can successfully fetch their LNB customization state
      it 'returns 200 and widgets for lnb' do
        get dynamic_ui_preferences_path('lnb'), headers: business_agent_headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['widgets']).to be_a(Array).and(be_present)
      end
    end

    describe 'PUT /api/_/dynamic_ui/preferences/:module_type' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Business agent updates LNB preferences with widgets array
      # Impact: Validates that business agents can successfully update their LNB customization state
      it 'returns 200 when updating lnb preferences' do
        put dynamic_ui_preferences_path('lnb'),
            params: lnb_payload(full_lnb_widgets_payload(pinned: true)),
            headers: business_agent_headers
        expect(response).to have_http_status(:ok)
      end
    end

    describe 'DELETE /api/_/dynamic_ui/preferences/:module_type' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Business agent resets LNB preferences to default
      # Impact: Validates that business agents can successfully reset their LNB customization state
      it 'returns 200 when resetting lnb preferences' do
        delete dynamic_ui_preferences_path('lnb'), headers: business_agent_headers
        expect(response).to have_http_status(:ok)
        expect(widgets_from_get).to be_a(Array).and(be_present)
      end
    end
  end
end
