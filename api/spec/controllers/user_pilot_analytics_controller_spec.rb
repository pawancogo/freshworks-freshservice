# frozen_string_literal: true

require 'spec_helper'

FREDDY_ANALYTICS_CONFIG_DEFAULTS = {
  va_summary_enabled?: false,
  virtual_agent_portal_enabled?: false,
  email_bot_enabled?: false,
  sa_generator_enabled?: false,
  kbase_insights?: false,
  response_suggester_enabled?: false,
  ticket_summary_enabled?: false,
  writing_assistant_enabled?: false,
  ticket_resolution_notes_enabled?: false,
  survey_assist_enabled?: false,
  translations?: false,
  similar_incident_suggester_enabled?: false,
  agent_skill_routing_enabled?: false,
  ticket_field_suggester_enabled?: false,
  test_case_generator_enabled?: false,
  canned_response_config?: false,
  solution_article_config?: false,
  freddy_post_incident_report_enabled?: false,
  initiating_change_suggester_enabled?: false,
  freddy_insights?: false
}.freeze

FREDDY_ANALYTICS_CONFIG_KEYS = %w[
  freddy_ai_agent_virtual_agent_summary_enabled
  freddy_ai_agent_for_support_portal_enabled
  freddy_ai_agent_email_bot_enabled
  freddy_ai_copilot_solution_article_generator_enabled
  freddy_ai_copilot_knowledge_content_recommendations_enabled
  freddy_ai_copilot_reply_suggester_enabled
  freddy_ai_copilot_ticket_summary_enabled
  freddy_ai_copilot_writing_assistant_enabled
  freddy_ai_copilot_ticket_resolution_notes_enabled
  freddy_ai_copilot_survey_assist_enabled
  freddy_ai_copilot_translations_enabled
  freddy_ai_copilot_similar_incident_suggester_enabled
  freddy_ai_copilot_agent_skills_routing_enabled
  freddy_ai_copilot_ticket_field_suggester_enabled
  freddy_ai_copilot_test_case_generator_enabled
  freddy_ai_copilot_canned_response_suggestion_enabled
  freddy_ai_copilot_solution_article_suggestion_enabled
  freddy_ai_copilot_post_incident_report_enabled
  freddy_ai_copilot_initiating_change_suggester_enabled
  freddy_ai_insights_proactive_insights_enabled
].freeze

RSpec.describe UserPilotAnalyticsController, type: :controller do
  setup :activate_authlogic

  def stub_freddy_configs(overrides = {})
    FREDDY_ANALYTICS_CONFIG_DEFAULTS.merge(overrides).each do |method, value|
      allow(FreddyConfigs).to receive(method).and_return(value)
    end
  end

  before(:each) do
    log_in(@agent)
    allow(@account).to receive(:is_analytics_enabled?).and_return(true)
    stub_freddy_configs
  end

  describe 'GET #attributes' do
    # -------------------------------------------------------------------
    # Happy path
    # -------------------------------------------------------------------
    context 'when analytics is enabled' do
      it 'returns 200 OK' do
        get :attributes, format: :json
        expect(response).to have_http_status(:ok)
      end

      it 'renders a JSON body with a company_attributes key' do
        get :attributes, format: :json
        json = JSON.parse(response.body)
        expect(json).to have_key('company_attributes')
      end

      it 'includes all expected account-level keys in company_attributes' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']

        %w[account_id account_domain account_plan account_state account_mode
           account_created_at account_updated_at try_higher_plan_enabled
           freddy_copilot_addon_present].each do |key|
          expect(company).to have_key(key), "expected company_attributes to have key '#{key}'"
        end
      end

      it 'includes all entity-count keys in company_attributes' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']

        %w[agent_size tickets_count tickets_resolved_count changes_count changes_resolved_count
           releases_count problems_count workspaces_count extra_workspaces_created
           business_hours_configured sla_policy_configured solution_articles_configured
           portals_configured custom_roles_configured major_incidents_created
           workflows_configured service_catalog_items_count].each do |key|
          expect(company).to have_key(key), "expected company_attributes to have key '#{key}'"
        end
      end

      it 'serialises account_id as a string' do
        expected_id = @account.id.to_s
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']
        expect(company['account_id']).to eq(expected_id)
      end
    end

    # -------------------------------------------------------------------
    # before_action :check_analytics_enabled
    # -------------------------------------------------------------------
    context 'when analytics is disabled for the account' do
      before do
        allow_any_instance_of(Account).to receive(:is_analytics_enabled?).and_return(false)
      end

      it 'returns 403 Forbidden' do
        get :attributes, format: :json
        expect(response).to have_http_status(:forbidden)
      end

      it 'short-circuits and does not call compute_full_company_attributes' do
        expect(@controller).not_to receive(:compute_full_company_attributes)
        get :attributes, format: :json
      end
    end

    # -------------------------------------------------------------------
    # Freddy Copilot addon
    # -------------------------------------------------------------------
    context 'when the Freddy Copilot addon is present' do
      before do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        stub_freddy_configs(
          va_summary_enabled?: true,
          ticket_summary_enabled?: true,
          writing_assistant_enabled?: false
        )
      end

      it 'sets freddy_copilot_addon_present to true' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']
        expect(company['freddy_copilot_addon_present']).to be(true)
      end

      it 'merges all Freddy AI config keys into company_attributes' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']

        FREDDY_ANALYTICS_CONFIG_KEYS.each do |key|
          expect(company).to have_key(key), "expected Freddy config key '#{key}' to be present"
        end
      end

      it 'reflects the individual FreddyConfigs flag values' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']

        aggregate_failures do
          expect(company['freddy_ai_agent_virtual_agent_summary_enabled']).to be(true)
          expect(company['freddy_ai_copilot_ticket_summary_enabled']).to be(true)
          expect(company['freddy_ai_copilot_writing_assistant_enabled']).to be(false)
        end
      end
    end

    context 'when the Freddy Copilot addon is absent' do
      before do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
      end

      it 'sets freddy_copilot_addon_present to false' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']
        expect(company['freddy_copilot_addon_present']).to be(false)
      end

      it 'does not merge any Freddy AI config keys into company_attributes' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']

        FREDDY_ANALYTICS_CONFIG_KEYS.each do |key|
          expect(company).not_to have_key(key), "expected Freddy config key '#{key}' to be absent without the addon"
        end
      end
    end

    # -------------------------------------------------------------------
    # Subscription trial state
    # -------------------------------------------------------------------
    context 'when the subscription is in trial' do
      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial_days).and_return(5)
        allow_any_instance_of(Subscription).to receive(:state).and_return('trial')
      end

      it 'includes trial_days_left in company_attributes' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']
        expect(company).to have_key('trial_days_left')
        expect(company['trial_days_left']).to eq(5)
      end
    end

    context 'when the subscription is not in trial' do
      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      end

      it 'omits trial_days_left from company_attributes' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']
        expect(company).not_to have_key('trial_days_left')
      end
    end

    # -------------------------------------------------------------------
    # Try-higher-plan trial subscription
    # -------------------------------------------------------------------
    context 'when an active try-higher-plan trial subscription exists' do
      let(:trial_ends_at) { 4.days.from_now.utc }

      before do
        ExplorePlan::TrialSubscription.create!(
          account_id: @account.id,
          actor: @agent,
          from_plan: @account.subscription.subscription_plan_id,
          trial_plan: SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID.keys.first,
          ends_at: trial_ends_at,
          status: ExplorePlan::TrialSubscription::TRIAL_STATUSES[:active]
        )
      end

      after do
        ExplorePlan::TrialSubscription.where(account_id: @account.id).delete_all
      end

      it 'includes try_higher_plan_trial_days_left in company_attributes' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']
        expect(company).to have_key('try_higher_plan_trial_days_left')
        expect(company['try_higher_plan_trial_days_left']).to be_between(3, 4)
      end

      it 'includes try_higher_plan_trial_plan and try_higher_plan_trial_existing_plan' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']
        expect(company).to have_key('try_higher_plan_trial_plan')
        expect(company).to have_key('try_higher_plan_trial_existing_plan')
      end
    end

    context 'when no active try-higher-plan trial subscription exists' do
      it 'omits all try_higher_plan trial keys from company_attributes' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']

        aggregate_failures do
          expect(company).not_to have_key('try_higher_plan_trial_days_left')
          expect(company).not_to have_key('try_higher_plan_trial_plan')
          expect(company).not_to have_key('try_higher_plan_trial_existing_plan')
        end
      end
    end

    # -------------------------------------------------------------------
    # Error rescue inside compute_full_company_attributes
    # -------------------------------------------------------------------
    context 'when a runtime error occurs during entity count computation' do
      before do
        allow_any_instance_of(Account).to receive(:tickets).and_raise(StandardError, 'simulated DB timeout')
        allow(Rails.logger).to receive(:error)
      end

      it 'still returns 200 with a partial response' do
        get :attributes, format: :json
        expect(response).to have_http_status(:ok)
      end

      it 'includes base account attributes collected before the error' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']

        %w[account_id account_domain account_plan account_state try_higher_plan_enabled].each do |key|
          expect(company).to have_key(key), "expected '#{key}' to survive the rescue block"
        end
      end

      it 'omits entity-count keys that are only set inside the begin block' do
        get :attributes, format: :json
        company = JSON.parse(response.body)['company_attributes']

        %w[tickets_count tickets_resolved_count changes_count agent_size
           business_hours_configured workflows_configured major_incidents_created].each do |key|
          expect(company).not_to have_key(key), "expected '#{key}' to be absent after rescue"
        end
      end

      it 'logs the exception message' do
        get :attributes, format: :json
        expect(Rails.logger).to have_received(:error).with(
          /Error computing full company attributes: simulated DB timeout/
        )
      end
    end
  end
end
