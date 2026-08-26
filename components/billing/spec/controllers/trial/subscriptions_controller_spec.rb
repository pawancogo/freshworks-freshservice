# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Trial::SubscriptionsController, controller: true, v2_controller: true do
  include Trial::Helper::BannerHelper
  routes { Billing::Engine.routes }

  context 'Trial Addons Added' do
    let(:addons_params) { { addons: [{ id: 'business_agents', quantity: 10 }] } }

    before(:each) do
      setup
      @account.add_feature(:business_agent_addon_trial) unless @account.features_included?(:business_agent_addon_trial)
      @account.subscription_trials.delete_all
      @account.clear_addons_from_cache
      @account.reload
    end

    it 'should activate Business Agent Addon Trial' do
      allow(Billing::Handler::Entities::BusinessAgent).to receive(:eligible_for_trial_addon?).and_return(true)
      post :create, params: addons_params, format: :json
      expect(@account.subscription_trials.first.entity_id).to eq(Subscription::Addon.where(name: ['Business Agents']).first.id)
      expect(response).to have_http_status(:no_content)
    end

    it 'should not add Business Agent Addon for unsupported plan Growth/Starter' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter])
      post :create, params: addons_params, format: :json
      expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
      addon_id = addons_params[:addons][0][:id]
      expect(JSON.parse(response.body)['errors']).to match_json_expression([bad_request_error_pattern("addon_not_supported_#{addon_id}", :addon_not_supported, addon: addon_id, code: :invalid_value)])
    end

    it 'should renders a request error with 500 when activation fails' do
      allow(Billing::Handler::Entities::BusinessAgent).to receive(:eligible_for_trial_addon?).and_return(true)
      allow(Trial::Service::SubscriptionsService).to receive(:call).and_return({ status: :error })
      post :create, params: addons_params, format: :json
      expect(response).to have_http_status(500)
    end

    it 'should add Business Agent addon trial for account admins' do
      allow(Billing::Handler::Entities::BusinessAgent).to receive(:eligible_for_trial_addon?).and_return(true)
      post :create, params: addons_params, format: :json
      expect(response).to have_http_status(204)
    end

    it 'should raise 403 for non-admins for Business Agent Addon Trial ' do
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_account, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false)
      allow_any_instance_of(Subscription).to receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro])
      post :create, params: addons_params, format: :json
      expect(response).to have_http_status(403)
    end

    it 'should not add Business Agent Addon for invalid params' do
      allow_any_instance_of(Trial::AddonsValidation).to receive(:valid?).and_return(false)
      post :create, params: addons_params, format: :json
      expect(response).to have_http_status(500)
      expect(base_error_pattern('internal_error')[:message]).to(eq(JSON.parse(response.body)['message']))
    end

    it 'should remove the Business Agent Addon Trial feature' do
      put :remove_feature, params: { feature_name: 'business_agent_addon_trial' }, format: :json
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(@account.features_included?(:business_agent_addon_trial)).to be_falsey
    end

    it 'should return failed response when there is an error during feature removal' do
      allow_any_instance_of(BusinessAgentAddonTrialFeature).to receive(:destroy).and_return(false)
      put :remove_feature, params: { feature_name: 'business_agent_addon_trial' }, format: :json
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(JSON.parse(response.body)['status']).to eq('Unable to remove feature')
    end

    it 'should return 403 when the trial feature is not supported' do
      @account.features.send(:business_agent_addon_trial).destroy if @account.features_included?(:business_agent_addon_trial)
      allow_any_instance_of(Trial::SubscriptionsController).to receive(:allowed_to_access?).and_return(true)
    end

    it 'should render trial feature not supported error when feature is not enabled' do
      @account.features.send(:business_agent_addon_trial).destroy if @account.features_included?(:business_agent_addon_trial)
      post :create, params: addons_params, format: :json
      expect(response).to have_http_status(403)
      expect(base_error_pattern('trial_feature_not_supported')[:message]).to(eq(JSON.parse(response.body)['message']))
    end

    it 'should send mail to support team - when contact support is clicked' do
      post :contact_support, format: :json
      expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      expect(response.body).to include('{"success":true}')
    end

    it 'should remove the dismiss_banner when trial expiries' do
      post :dismiss_banner, params: { banner_name: 'business_agents' }, format: :json
      ba_addon_banner_enabled = subscription_trial_banner_enabled?(SubscriptionPlan::BUSINESS_AGENT_ADDON_ID)
      expect(response).to have_http_status(:ok)
      expect(ba_addon_banner_enabled).to be(false)
      expect(BaseRedis.sismember?(Redis::RedisKeys::DISMISS_SUBSCRIPTION_TRIALS_BANNER % { account_id: @account.id }, 'business_agents')).to be_truthy
    end

    it 'should not dismiss_banner when invalid banner name is passed' do
      post :dismiss_banner, params: { banner_name: 'saas_management' }, format: :json
      expect(response).to have_http_status(204)
      expect(BaseRedis.sismember?(Redis::RedisKeys::DISMISS_SUBSCRIPTION_TRIALS_BANNER % { account_id: @account.id }, 'saas_management')).to eq(false)
    end
  end

  context 'Trial Addons cancelled' do
    let(:cancel_addons_params) { { addons: [{ id: 'business_agents'}] } }
    let(:subscription_billing_id) { Subscription::Addon.find_by(name: 'Business Agents').id }

    before(:each) do
      setup
      @account.subscription_trials.delete_all
      @account.features.send(:business_agent_addon_trial).create
      create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:active])
      create_sub_addon_mapping('Business Agents')
      @account.clear_trial_addons_from_cache
      @account.clear_addons_from_cache
      @account.reload
    end

    it 'should cancel Business Agent Addon Trial' do
      put :cancel, params: cancel_addons_params, format: :json
      expect(response).to have_http_status(:no_content)
      expect(@account.subscription_trials.first.entity_id).to eq(subscription_billing_id)
      expect(@account.subscription_trials.first.cancelled?).to eq(true)
    end

    it 'should renders a request error with 500 when cancel fails' do
      allow(Trial::Service::SubscriptionsService).to receive(:call).and_return({ status: :error })
      put :cancel, params: cancel_addons_params, format: :json
      expect(response).to have_http_status(500)
    end

    it 'should cancel Business Agent addon trial for account admins' do
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_account, nil, options: { workspace_id: nil, account_level_access: false }).and_return(true)
      put :cancel, params: cancel_addons_params, format: :json
      expect(response).to have_http_status(204)
    end

    it 'should raise 403 for non-admins for Business Agent Addon Trial ' do
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_account, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false)
      allow_any_instance_of(Subscription).to receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro])
      put :cancel, params: cancel_addons_params, format: :json
      expect(response).to have_http_status(403)
    end
  end
end
