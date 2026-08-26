# frozen_string_literal: true

require 'benchmark'
require_relative '../../integration_spec_helper'

FREDDY_CONFIG_KEYS = %w[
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

RSpec.describe 'UserPilot Analytics Attributes', type: :request do

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }

  def get_user_pilot_attributes(headers: {})
    get '/api/_/user_pilot_analytics/attributes', headers: headers
    JSON.parse(response.body)
  end

  # All FreddyConfigs methods default to false to keep tests focused on
  # the attributes structure rather than the specific Freddy flag values.
  def stub_freddy_configs(overrides = {})
    defaults = {
      va_summary_enabled?: false,
      virtual_agent_portal_enabled?: false,
      email_bot_enabled?: false,
      sa_generator_enabled?: false,
      kbase_insights?: false,
      response_suggester_enabled?: false,
      ticket_summary_enabled?: false,
      writing_assistant_enabled?: false,
      ticket_resolution_notes_enabled?: false,
      survey_assist_enabled?: true,
      translations?: false,
      similar_incident_suggester_enabled?: false,
      agent_skill_routing_enabled?: false,
      ticket_field_suggester_enabled?: false,
      test_case_generator_enabled?: false,
      canned_response_config?: false,
      solution_article_config?: false,
      sts_onboarded?: false,
      freddy_post_incident_report_enabled?: false,
      initiating_change_suggester_enabled?: false,
      freddy_insights?: false,
      geo_limitation_consent?: false
    }.merge(overrides)

    defaults.each { |m, v| allow(FreddyConfigs).to receive(m).and_return(v) }
  end

  before do
    make_account_current
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    allow_any_instance_of(Account).to receive(:is_analytics_enabled?).and_return(true)
    stub_freddy_configs
  end

  describe 'GET /api/_/user_pilot_analytics/attributes' do
    # -------------------------------------------------------------------
    # Happy path – response structure
    # -------------------------------------------------------------------
    context 'when authenticated as an admin agent and analytics is enabled' do
      it 'returns 200 with company_attributes' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to include('application/json')

        json = JSON.parse(response.body)
        expect(json).to have_key('company_attributes')
      end

      it 'includes all expected company_attribute keys' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        %w[
          account_id account_domain account_created_at account_mode account_updated_at
          try_higher_plan_enabled agent_size business_hours_configured sla_policy_configured
          solution_articles_configured portals_configured tickets_count tickets_resolved_count changes_count changes_resolved_count
          releases_count problems_count workspaces_count extra_workspaces_created
          account_state account_plan custom_roles_configured major_incidents_created
          workflows_configured
        ].each do |key|
          expect(company).to have_key(key), "expected company_attributes to have key '#{key}'"
        end
      end

      it 'returns the correct account_id company_attributes' do
        # Capture before the request clears Account.current
        expected_account_id = Account.current.id.to_s

        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        json = JSON.parse(response.body)

        expect(json['company_attributes']['account_id']).to eq(expected_account_id)
      end
    end

    # -------------------------------------------------------------------
    # Subscription: trial state
    # -------------------------------------------------------------------
    context 'when the subscription is in trial' do
      before do
        # Stub only the state-specific methods on the real Subscription AR
        # object so that every other method (cloud_type, suspended?, etc.)
        # still delegates to the actual record.
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        allow_any_instance_of(Subscription).to receive(:trial_days).and_return(7)
        allow_any_instance_of(Subscription).to receive(:state).and_return('trial')
      end

      it 'includes trial_days_left in company_attributes' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        expect(company).to have_key('trial_days_left')
        expect(company['trial_days_left']).to eq(7)
      end
    end

    context 'when the subscription is not in trial (active/paid)' do
      before do
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
      end

      it 'does not include trial_days_left in company_attributes' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        expect(company).not_to have_key('trial_days_left')
      end
    end

    # -------------------------------------------------------------------
    # Try-higher-plan trial subscription
    # -------------------------------------------------------------------
    context 'when an active try-higher-plan trial subscription exists' do
      let(:trial_ends_at) { 3.days.from_now.utc }

      before do
        account = Account.current
        # Create a real ExplorePlan::TrialSubscription row so that
        # account.trial_subscriptions.last returns an actual AR object.
        ExplorePlan::TrialSubscription.create!(
          account_id: account.id,
          actor:      admin_user,
          from_plan:  account.subscription.subscription_plan_id,
          trial_plan: SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID.keys.first,
          ends_at:    trial_ends_at,
          status:     ExplorePlan::TrialSubscription::TRIAL_STATUSES[:active]
        )
      end

      it 'includes try_higher_plan trial keys in company_attributes' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        expect(company).to have_key('try_higher_plan_trial_days_left')
        expect(company).to have_key('try_higher_plan_trial_plan')
        expect(company).to have_key('try_higher_plan_trial_existing_plan')
        # Allow ±1 day tolerance for CI latency
        expect(company['try_higher_plan_trial_days_left']).to be_between(2, 3)
      end
    end

    context 'when no active try-higher-plan trial subscription exists' do
      it 'does not include try_higher_plan trial keys' do
        # No ExplorePlan::TrialSubscription rows exist for the seeded account
        # by default, so account.trial_subscriptions.last returns nil naturally.
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        expect(company).not_to have_key('try_higher_plan_trial_days_left')
        expect(company).not_to have_key('try_higher_plan_trial_plan')
        expect(company).not_to have_key('try_higher_plan_trial_existing_plan')
      end
    end

    # -------------------------------------------------------------------
    # rescue block in compute_full_company_attributes (lines 103-106)
    # -------------------------------------------------------------------
    context 'when a runtime error occurs inside the count/merge begin block' do
      before do
        # Raise inside the begin block by crashing the first count query.
        # The rescue catches it, logs it, and returns the partial attributes
        # built before begin (base account info + Freddy flags).
        allow_any_instance_of(Account).to receive(:tickets).and_raise(
          StandardError, 'simulated DB timeout'
        )
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        # Silence logger output during the test but allow assertions on it.
        allow(Rails.logger).to receive(:error)
      end

      it 'still returns 200 with the partial company_attributes', testID: '-' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
      end

      it 'includes base account and Freddy attributes collected before the error', testID: '-' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        # These keys are built before the begin block and must survive the rescue
        %w[account_id account_domain account_mode account_state account_plan
           try_higher_plan_enabled
           freddy_ai_agent_virtual_agent_summary_enabled
           freddy_ai_copilot_ticket_summary_enabled].each do |key|
          expect(company).to have_key(key), "expected '#{key}' to be present after rescue"
        end
      end

      it 'omits count-related keys that are only set inside the begin block', testID: '-' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        # These are only added via attributes.merge!({...}) inside begin – must be absent
        %w[tickets_count tickets_resolved_count changes_count changes_resolved_count releases_count problems_count
           agent_size business_hours_configured sla_policy_configured
           workflows_configured major_incidents_created].each do |key|
          expect(company).not_to have_key(key), "expected '#{key}' to be absent after rescue"
        end
      end

      it 'logs the error with the exception message', testID: '-' do
        get_user_pilot_attributes(headers: headers)

        expect(Rails.logger).to have_received(:error).with(
          /Error computing full company attributes: simulated DB timeout/
        )
      end
    end

    # -------------------------------------------------------------------
    # Count queries with actual data in the tables
    # -------------------------------------------------------------------
    context 'when the account has a large volume of records (exercises COUNT queries)' do
      let(:agent_user_id) { Account.current.agents.first.user_id }

      before do
        account = Account.current

        # 20 tickets, 10 changes, 8 problems, 6 releases – enough data to
        # exercise the full COUNT path and surface any N+1 issues.
        20.times { create(:ticket, account: account, requester_id: agent_user_id) }
        10.times { create(:itil_change, account: account, requester_id: agent_user_id) }
        8.times  { create(:itil_problem, account: account, requester_id: agent_user_id) }
        6.times  { create(:itil_release, account: account, requester_id: agent_user_id) }
      end

      it 'returns accurate counts for all entity types' do
        # Snapshot DB counts before the request (Account.current is nil after)
        account = Account.current
        expected_tickets  = account.tickets.count
        expected_changes  = account.itil_changes.count
        expected_problems = account.problems.count
        expected_releases = account.releases.count

        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        expect(company['tickets_count']).to eq(expected_tickets)
        expect(company['changes_count']).to eq(expected_changes)
        expect(company['problems_count']).to eq(expected_problems)
        expect(company['releases_count']).to eq(expected_releases)
      end

      it 'completes within an acceptable time even with actual data in the tables' do
        elapsed = Benchmark.realtime { get_user_pilot_attributes(headers: headers) }

        expect(response).to have_http_status(:ok)
        # 5 s is generous; in CI the full count computation should finish well under this
        expect(elapsed).to be < 5.0
      end
    end

    # -------------------------------------------------------------------
    # Freddy Copilot addon – conditional merge of freddy_configs_attributes
    # -------------------------------------------------------------------
    context 'when the Freddy Copilot addon is present' do
      before do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        stub_freddy_configs(
          va_summary_enabled?: true,
          ticket_summary_enabled?: true,
          writing_assistant_enabled?: true
        )
      end

      it 'sets freddy_copilot_addon_present to true in company_attributes' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        expect(company['freddy_copilot_addon_present']).to be(true)
      end

      it 'merges all freddy config keys into company_attributes' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        FREDDY_CONFIG_KEYS.each do |key|
          expect(company).to have_key(key), "expected freddy config key '#{key}' to be present"
        end
      end

      it 'reflects the actual FreddyConfigs flag values' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        aggregate_failures do
          expect(company['freddy_ai_agent_virtual_agent_summary_enabled']).to be(true)
          expect(company['freddy_ai_copilot_ticket_summary_enabled']).to be(true)
          expect(company['freddy_ai_copilot_writing_assistant_enabled']).to be(true)
          expect(company['freddy_ai_agent_email_bot_enabled']).to be(false)
        end
      end
    end

    context 'when the Freddy Copilot addon is absent' do
      before do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
      end

      it 'sets freddy_copilot_addon_present to false in company_attributes' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        expect(company['freddy_copilot_addon_present']).to be(false)
      end

      it 'does not merge any freddy config keys into company_attributes' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        FREDDY_CONFIG_KEYS.each do |key|
          expect(company).not_to have_key(key), "expected freddy config key '#{key}' to be absent without addon"
        end
      end

      it 'still returns all other company_attributes keys' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:ok)
        company = JSON.parse(response.body)['company_attributes']

        %w[account_id account_domain account_plan account_state
           try_higher_plan_enabled agent_size tickets_count].each do |key|
          expect(company).to have_key(key), "expected '#{key}' to be present even without Freddy addon"
        end
      end
    end

    # -------------------------------------------------------------------
    # Authorization: analytics disabled
    # -------------------------------------------------------------------
    context 'when analytics is disabled at the account level' do
      before do
        allow_any_instance_of(Account).to receive(:is_analytics_enabled?).and_return(false)
      end

      it 'returns 403 Forbidden' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:forbidden)
      end

      it 'returns a descriptive error body' do
        get_user_pilot_attributes(headers: headers)

        expect(JSON.parse(response.body)).to have_key('message')
      end
    end

    context 'when analytics is disabled at the user level' do
      before do
        # Account-level flag is fine but the individual user has opted out.
        # Re-enable the real is_analytics_enabled? so it delegates to the user flag.
        allow_any_instance_of(Account).to receive(:analytics_disabled?).and_return(false)
        allow_any_instance_of(User).to receive(:analytics_disabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:is_analytics_enabled?).and_call_original
      end

      it 'returns 403 Forbidden' do
        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:forbidden)
      end
    end

    # -------------------------------------------------------------------
    # Authorization: unauthenticated
    # -------------------------------------------------------------------
    context 'when the request has no authentication cookie' do
      it 'returns 403 Forbidden' do
        headers.delete('HTTP_COOKIE')

        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:forbidden)
      end
    end

    # -------------------------------------------------------------------
    # Authorization: requester / non-agent user
    # -------------------------------------------------------------------
    context 'when authenticated as a requester (non-agent)' do
      it 'returns 403 Forbidden' do
        requester = User.find_by(email: 'jack@freshservice.com')
        headers['HTTP_COOKIE'] = generate_cookie(requester)

        get_user_pilot_attributes(headers: headers)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
