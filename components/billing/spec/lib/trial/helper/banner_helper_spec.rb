# frozen_string_literal: true

RSpec.describe Trial::Helper::BannerHelper, type: :helper do
  include WorkspacesHelper

  before_all do
    @account.features.safe_send(:business_agent_addon_trial).create
    @agent.make_current
    @account.subscription_trials.destroy_all
  end

  def setup_workspace
    @workspace = @account.workspaces.primary_workspace
    allow(Workspace).to receive(:current).and_return(@workspace)
  end

  context 'Business Agent addon trial banner' do

    before(:each) do
      allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
      setup_workspace
    end

    context 'Pre Activation' do
      it 'should not display business agent addon trial banner when addon trial is not allowed' do
        allow_any_instance_of(Account).to receive(:business_agent_addon_trial_allowed?).and_return(false)
        expect(retrieve_banner_content(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)).to be_nil
      end

      it 'should display business agent addon trial banner in Global admin settings page' do
        allow_any_instance_of(Account).to receive(:business_agent_addon_trial_allowed?).and_return(true)
        expect(retrieve_banner_content(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)).to include(I18n.t('user_onboarding.business_agents_addon.global_banner'))
      end

      it 'should display business agent addon trial banner in business workspace admin settings page' do
        allow_any_instance_of(Account).to receive(:business_agent_addon_trial_allowed?).and_return(true)
        allow(Workspace).to receive(:fetch_business_workspaces).and_return(:true)
        allow(Workspace.current).to receive(:business_workspace?).and_return(true)
        expect(retrieve_banner_content(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)).to include(I18n.t('user_onboarding.business_agents_addon.workspace_banner'))
      end
    end

    context 'Post Activation' do
      before(:each) do
        @account.subscription_trials.new.create_trial(Subscription::Addon.find_by(name: "Business Agents").id, Trial::Constants::ENTITY_TYPE[:trial_addon])
      end

      it 'should display Activated banner content when the Business Agent Addon Trial is Active' do
        expect(retrieve_banner_content(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)).to include(I18n.t('user_onboarding.business_agents_addon.trial_cancel_banner', days_left: "#{Trial::Constants::TRIAL_PERIOD_LENGTH} days", subscription_url: @account.manage_subscription_url))
      end

      it 'should display warning banner content when less than 5 days are left for Expiry of Business Agent Addon Trial' do
        @account.subscription_trials.last.update(ends_at: Time.now.end_of_day.utc + 1.day, status: Trial::Constants::TRIAL_STATUSES[:active])
        expect(retrieve_banner_content(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)).to include(I18n.t('user_onboarding.business_agents_addon.trial_expiry_reminder1', days_left: "1 day", subscription_url: @account.manage_subscription_url))
      end

      it 'should display Expired banner content when Business Agent Addon Trial is Expired' do
        @account.subscription_trials.last.update(ends_at: Time.now.end_of_day.utc - 1.day, status: Trial::Constants::TRIAL_STATUSES[:expired])
        allow_any_instance_of(Account).to receive(:business_agent_addon_trial_feature_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:business_agent_addon_trial_allowed?).and_return(true)
        expect(addon_trial_expired?(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)).to eq(true)
        expect(retrieve_banner_content(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)).to include(I18n.t('user_onboarding.business_agents_addon.trial_expiry_reminder2', subscription_url: @account.manage_subscription_url))
      end

      it 'should not display banner when Plan downgraded to lower plan from Business Agent Addon eligible plans' do
        @account.subscription_trials.last.update(ends_at: Time.now.end_of_day.utc - 1.day, status: Trial::Constants::TRIAL_STATUSES[:expired])
        allow_any_instance_of(Account).to receive(:business_agent_addon_trial_feature_enabled?).and_return(false)
        allow_any_instance_of(Subscription).to receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth])
        expect(retrieve_banner_content(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)).to be_nil
      end

      it 'should not display any banner when Addon is Cancelled' do
        @account.subscription_trials.last.update(ends_at: Time.now.end_of_day.utc - 1.day, status: Trial::Constants::TRIAL_STATUSES[:cancelled])
        allow_any_instance_of(Account).to receive(:business_agent_addon_trial_feature_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:business_agent_addon_trial_allowed?).and_return(true)
        expect(retrieve_banner_content(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)).to be_nil
      end

      it 'should not display Expired banner content when Business Agent Addon Trial is Cancelled' do
        @account.subscription_trials.last.update(ends_at: Time.now.end_of_day.utc, status: Trial::Constants::TRIAL_STATUSES[:cancelled])
        allow_any_instance_of(Account).to receive(:business_agent_addon_trial_feature_enabled?).and_return(false)
        expect(retrieve_banner_content(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)).to be_nil
      end
    end
  end
end
