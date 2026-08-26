# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Entities::BusinessAgent do

  context 'invalid plan TC-61804420' do
    it 'should return empty addon response if plan is invalid' do
      allow_any_instance_of(described_class).to receive(:business_agent_plan?).and_return(false)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::BusinessAgent.new(params: params).perform
      response.should eql esm_addon_entity_response
    end
  end

  context 'Business agent addon addition in valid plan' do
    it 'should resync and not add addons if account is not eligible' do
      allow_any_instance_of(described_class).to receive(:eligible_for_esm_addon?).and_return(false)
      addon = { id: 'business_agents', quantity: 5, unit_price: 3900 }
      params = ubx_subscription_object({ addons: [addon] })[:subscription]
      response = Billing::Handler::Entities::BusinessAgent.new(params: params).perform
      response.should eql esm_addon_entity_response.merge(resync: true)
    end

    it 'should return cb configured addon if db business agent count < cb count' do
      allow_any_instance_of(described_class).to receive(:business_agent_plan?).and_return(true)
      allow_any_instance_of(described_class).to receive(:eligible_for_esm_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:business_agent_count).and_return(2)
      addon = { id: 'business_agents', quantity: 5, unit_price: 3900 }
      params = ubx_subscription_object({ addons: [addon] })[:subscription]
      response = Billing::Handler::Entities::BusinessAgent.new(params: params).perform
      response.should eql esm_addon_entity_response.merge({ result: [addon] })
    end
  end

  context 'Business agent addon reduction in valid plan' do
    it 'should resync and return corrected addon if db business agent count > cb count' do
      allow_any_instance_of(described_class).to receive(:business_agent_plan?).and_return(true)
      allow_any_instance_of(described_class).to receive(:eligible_for_esm_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:business_agent_count).and_return(5)
      addon = { id: 'business_agents', quantity: 2, unit_price: 3900 }
      params = ubx_subscription_object({ addons: [addon] })[:subscription]
      response = Billing::Handler::Entities::BusinessAgent.new(params: params).perform
      response.should eql esm_addon_entity_response.merge({ result: [{ id: "business_agents", quantity: 5, unit_price: 3900 }], resync: true })
    end
  end

  context 'Busines agent addon removal - no addon params present' do
    it 'should resync and return corrected addon if db business agent count > 0 and no addon in cb params' do
      allow_any_instance_of(described_class).to receive(:business_agent_plan?).and_return(true)
      allow_any_instance_of(described_class).to receive(:eligible_for_esm_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:business_agent_count).and_return(5)
      addon = { id: 'business_agents', quantity: 2 }
      params = ubx_subscription_object({ addons: [addon] })[:subscription]
      response = Billing::Handler::Entities::BusinessAgent.new(params: params).perform
      response.should eql esm_addon_entity_response.merge({ result: [{ id: "business_agents", quantity: 5 }], resync: true })
    end

    it 'should return empty addon response if moved to non business plan' do
      allow_any_instance_of(described_class).to receive(:business_agent_plan?).and_return(false)
      allow_any_instance_of(described_class).to receive(:eligible_for_esm_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:business_agent_count).and_return(5)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::BusinessAgent.new(params: params).perform
      response.should eql esm_addon_entity_response
    end
  end

  it 'should check eligible_for_esm_addon?' do
    allow_any_instance_of(Account).to receive(:msp_account?).and_return(false)
    expect(described_class.new(params: ubx_subscription_object[:subscription]).send(:eligible_for_esm_addon?)).to eq(true)
  end

  context 'eligible for trial addon' do
    it 'should return true if account is eligible for Business Agent Addon Trial' do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      allow_any_instance_of(Subscription).to receive(:subscription_plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro])
      allow_any_instance_of(Account).to receive(:msp_account?).and_return(false)
      expect(described_class.eligible_for_trial_addon?).to eq(true)
    end
  end

  context 'downgrade' do
    it 'should return false if plan is account is not in business agent plan' do
      allow_any_instance_of(Account).to receive(:allowed_to_add_esm_addon?).and_return(false)
      expect(described_class.downgrade?({}, @account.subscription)).to eq(false)
    end

    it 'should return true if newly subscribed addon count is less than existing count' do
      allow_any_instance_of(Account).to receive(:allowed_to_add_esm_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:subscribed_business_agent_licenses).and_return(5)
      described_class.downgrade?({ business_agents: 3 }, @account.subscription).should eql true
    end
  end

  context 'Business Agent Addon Trial is active' do

    before_all do
      @account.features.send(:business_agent_addon_trial).create
    end

    before(:each) do
      allow_any_instance_of(described_class).to receive(:business_agent_plan?).and_return(true)
      allow_any_instance_of(described_class).to receive(:eligible_for_esm_addon?).and_return(true)
      allow_any_instance_of(Account).to receive(:business_agent_count).and_return(5)
      create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:active])
      create_sub_addon_mapping('Business Agents')
      @account.clear_trial_addons_from_cache
      @account.subscription.reload
    end

    it 'should not resync if business agent addon is not purchased' do
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::BusinessAgent.new(params: params).perform
      response.should eql esm_addon_entity_response.merge({ result: [], resync: false })
    end

    it 'should resync if business agent addon is purchased and db business agent count not equal cb count' do
      addon = { id: 'business_agents', quantity: 2 }
      params = ubx_subscription_object({ addons: [addon] })[:subscription]
      response = Billing::Handler::Entities::BusinessAgent.new(params: params).perform
      response.should eql esm_addon_entity_response.merge({ result: [{id: "business_agents", quantity: 5}], resync: true })
    end

    it 'should not resync if business agent addon is purchased and db business agent count = cb count ' do
      addon = { id: 'business_agents', quantity: 5 }
      params = ubx_subscription_object({ addons: [addon] })[:subscription]
      response = Billing::Handler::Entities::BusinessAgent.new(params: params).perform
      response.should eql esm_addon_entity_response.merge({ result: [{id: "business_agents", quantity: 5}], resync: false })
    end
  end

  context '#cloud_change_ba_addon_count' do

    it 'should populate addon response on cloud change and invalid agent plan' do
      addon = [{id: 'business_agents', 'quantity': 5, unit_price: 3900}, {id: 'freddy_copilot_freshservice_usd_monthly', quantity: 2}, {id: 'business_agents', quantity: 2, unit_price: 3900}]
      params = ubx_subscription_object({ addons: addon })[:subscription]
      base_class = Billing::Handler::Entities::BusinessAgent.new(params: params, existing_addons: params[:addons], options: { cloud_change_helper: {esm_to_itsm: true, business_agents: 2 }})
      allow(base_class).to receive(:cb_params_present?).and_return(true)
      allow(base_class).to receive(:cb_esm_addon).and_return({id: 'business_agents', quantity: 5, unit_price: 3900})
      response = base_class.perform
      response.should eql esm_addon_entity_response.merge({result: [{id: 'business_agents', quantity: 5, unit_price: 3900}], resync: false})
    end

    it 'should populate addon response on cloud change and not to resync' do
      addon = [{id: 'business_agents', quantity: 5, unit_price: 3900}, {id: 'freddy_copilot_freshservice_usd_monthly', quantity: 2}, {id: 'business_agents', quantity: 2, unit_price: 3900}]
      params = ubx_subscription_object({ addons: addon })[:subscription]
      base_class = Billing::Handler::Entities::BusinessAgent.new(params: params, existing_addons: params[:addons], options: { cloud_change_helper: {esm_to_itsm: true, business_agents: 2 }})
      allow(base_class).to receive(:cb_params_present?).and_return(true)
      allow(base_class).to receive(:cb_esm_addon).and_return({id: 'business_agents', quantity: 5, unit_price: 3900})
      response = base_class.perform
      response.should eql esm_addon_entity_response.merge({result: [{id: 'business_agents', quantity: 5, unit_price: 3900}], resync: false})
    end

  end

  context '#valid_cloud_change?' do

    it 'returns false by default and memoizes the value' do
      base = described_class.new(params: ubx_subscription_object[:subscription])
      expect(base.send(:valid_cloud_change?)).to eq(false)
      expect(base.instance_variable_defined?(:@valid_cloud_change)).to eq(true)
      expect(base.instance_variable_get(:@valid_cloud_change)).to eq(false)
    end

    it 'returns the preset value when @valid_cloud_change is already set' do
      base = described_class.new(params: ubx_subscription_object[:subscription])
      base.instance_variable_set(:@valid_cloud_change, true)
      expect(base.send(:valid_cloud_change?)).to eq(true)
    end

  end
end
