# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Billing::InitiateFeatureSync do

  context 'update_subscription_trials conditional (perform line 11-12)' do
    context 'when business_agent_addon_trial_feature is disabled' do
      before do
        allow(Account.current).to receive(:business_agent_addon_trial_feature_enabled?).and_return(false)
        @subscription = @account.subscription
        @old_subscription = @account.subscription.dup
      end

      it 'does not call UpdateSubscriptionTrials' do
        expect(Trial::ServiceObjects::UpdateSubscriptionTrials).not_to receive(:new)
        Billing::InitiateFeatureSync.new(
          params: feature_sync_object[:subscription],
          options: { subscription: @subscription, existing_addons: [], old_subscription: @old_subscription }
        ).perform
      end
    end

    context 'when trial_addons_from_cache is empty' do
      before do
        allow(Account.current).to receive(:business_agent_addon_trial_feature_enabled?).and_return(true)
        allow(Account.current).to receive(:trial_addons_from_cache).and_return(Subscription::Addon.none)
        @subscription = @account.subscription
        @old_subscription = @account.subscription.dup
      end

      it 'does not call UpdateSubscriptionTrials' do
        expect(Trial::ServiceObjects::UpdateSubscriptionTrials).not_to receive(:new)
        Billing::InitiateFeatureSync.new(
          params: feature_sync_object[:subscription],
          options: { subscription: @subscription, existing_addons: [], old_subscription: @old_subscription }
        ).perform
      end
    end
  end

  context 'state_trial_active_changed? and feature_sync (lines 31-42)' do
    context 'when subscription transitions between trial and active' do
      it 'calls change_plan when subscription transitions from trial to active' do
        @subscription = @account.subscription
        @subscription.state = Subscription::ACTIVE
        @subscription.save(validate: false)
        @old_subscription = @account.subscription.dup
        @old_subscription.state = Subscription::TRIAL
        @old_subscription.save(validate: false)
        @account.clear_subscription_from_cache
        expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, @old_subscription, []).at_least(:once)
        Billing::InitiateFeatureSync.new(
          params: feature_sync_object[:subscription],
          options: { subscription: @subscription, existing_addons: [], old_subscription: @old_subscription }
        ).perform
      end

      it 'calls change_plan when subscription transitions from active to trial' do
        @subscription = @account.subscription
        @subscription.state = Subscription::TRIAL
        @subscription.save(validate: false)
        @old_subscription = @account.subscription.dup
        @old_subscription.state = Subscription::ACTIVE
        @old_subscription.save(validate: false)
        @account.clear_subscription_from_cache
        expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, @old_subscription, []).at_least(:once)
        Billing::InitiateFeatureSync.new(
          params: feature_sync_object[:subscription],
          options: { subscription: @subscription, existing_addons: [], old_subscription: @old_subscription }
        ).perform
      end
    end

    context 'state_trial_active_changed?' do
      before do
        @subscription = @account.subscription
        @old_subscription = @account.subscription.dup
      end

      it 'returns false when old_subscription is blank' do
        obj = described_class.new(
          params: feature_sync_object[:subscription],
          options: { subscription: @subscription, existing_addons: [], old_subscription: nil }
        )
        expect(obj.send(:state_trial_active_changed?)).to be false
      end

      it 'returns false when subscription is blank' do
        obj = described_class.new(
          params: feature_sync_object[:subscription],
          options: { subscription: nil, existing_addons: [], old_subscription: @old_subscription }
        )
        expect(obj.send(:state_trial_active_changed?)).to be false
      end

      it 'returns false when both are trial' do
        @subscription.state = Subscription::TRIAL
        @subscription.save(validate: false)
        @old_subscription.state = Subscription::TRIAL
        obj = described_class.new(
          params: feature_sync_object[:subscription],
          options: { subscription: @subscription, existing_addons: [], old_subscription: @old_subscription }
        )
        expect(obj.send(:state_trial_active_changed?)).to be false
      end

      it 'returns false when both are active' do
        obj = described_class.new(
          params: feature_sync_object[:subscription],
          options: { subscription: @subscription, existing_addons: [], old_subscription: @old_subscription }
        )
        expect(obj.send(:state_trial_active_changed?)).to be false
      end
    end
  end

  context 'populate_features and feature_sync (line 29)' do
    before do
      @subscription = @account.subscription
      @subscription.addons = []
      @subscription.save(validate: false)
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      @old_subscription = @account.subscription.dup
    end

    it 'does not call change_plan when plan, addons and trial state are unchanged' do
      expect_any_instance_of(Saas::SubscriptionActions).not_to receive(:change_plan)
      Billing::InitiateFeatureSync.new(
        params: feature_sync_object[:subscription],
        options: { subscription: @subscription, existing_addons: [], old_subscription: @old_subscription }
      ).perform
    end
  end

  context 'construct_addons and subscription_plan_entity (lines 74-75, 87-88)' do
    before do
      @subscription = @account.subscription
      @old_subscription = @account.subscription.dup
    end

    it 'construct_addons returns empty hash when params[:addons] is nil' do
      obj = described_class.new(
        params: { plan_id: 'enterprise_monthly' },
        options: { subscription: @subscription, existing_addons: [], old_subscription: @old_subscription }
      )
      expect(obj.send(:construct_addons)).to eq({})
    end

    it 'construct_addons returns params addons when present' do
      obj = described_class.new(
        params: feature_sync_object({ addons: [{ id: 'api_pack_v3', quantity: 1, unit_price: 200 }] })[:subscription],
        options: { subscription: @subscription, existing_addons: [], old_subscription: @old_subscription }
      )
      expect(obj.send(:construct_addons).keys).to include('api_pack_v3')
    end

    it 'subscription_plan_entity uses subscription.subscription_plan when plan_id is nil' do
      params_without_plan_id = feature_sync_object[:subscription].except(:plan_id)
      obj = described_class.new(
        params: params_without_plan_id,
        options: { subscription: @subscription, existing_addons: [], old_subscription: @old_subscription }
      )
      expect(obj.send(:subscription_plan_entity)).to eq(@subscription.subscription_plan)
    end
  end

  context 'plan changed' do

    it 'plan got upgraded' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.save(validate: false)
      Account.current.reload
      Account.current.subscription.reload
      subscription.instance_variable_set("@added_addons", nil)
      subscription.instance_variable_set("@removed_addons", nil)
      @account.clear_subscription_from_cache
      old_subscription = @account.subscription.dup
      old_subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro]
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, old_subscription, []).at_least(:once)
      Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: subscription, existing_addons: [], old_subscription: old_subscription }).perform
      assert_equal Account.current.addons, []
    end

    it 'plan got downgraded' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro]
      subscription.save(validate: false)
      Account.current.reload
      Account.current.subscription.reload
      subscription.instance_variable_set("@added_addons", nil)
      subscription.instance_variable_set("@removed_addons", nil)
      @account.clear_subscription_from_cache
      old_subscription = @account.subscription.dup
      old_subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, old_subscription, []).at_least(:once)
      Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: subscription, existing_addons: [], old_subscription: old_subscription }).perform
      assert_equal Account.current.addons, []
    end
  end

  context 'Addons added' do
    it 'API pack 3 Added for Enterprise' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      subscription.instance_variable_set("@added_addons", nil)
      subscription.instance_variable_set("@removed_addons", nil)
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, []).at_least(:once)
      expect(Billing::Handler::Addons::ApiPackV3).to receive(:call).with(addon: {id: "api_pack_v3", quantity: 1, unit_price: 200}, subscription: Account.current.subscription, options: {operation: :addition, old_subscription: Account.current.subscription}).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({addons: [{id: "api_pack_v3", quantity: 1, unit_price: 200}]})[:subscription], options: {subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {"api_pack_v3": {id: "api_pack_v3", quantity: 1, unit_price: 200}}.stringify_keys
      assert_equal feature_obj.send(:addons_entity).first, Subscription::Addon.find_by(name: "Api Pack V3")
      assert feature_obj.send(:applicable_plan_addons).all? { |f| ["Api Pack V3"].include?(f.name) }
      assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Api Pack V3")
    ensure
      Account.current.subscription.addons = []
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it 'API pack 3 Added for pro' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, []).at_least(:once)
      expect(Billing::Handler::Addons::ApiPackV3).to receive(:call).with(addon: {id: "api_pack_v3", quantity: 1, unit_price: 200}, subscription: Account.current.subscription, options: {operation: :addition, old_subscription: Account.current.subscription}).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({plan_id: 'pro_monthly', addons: [{id: "api_pack_v3", quantity: 1, unit_price: 200}]})[:subscription], options: {subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {"api_pack_v3": {id: "api_pack_v3", quantity: 1, unit_price: 200}}.stringify_keys
      assert_equal feature_obj.send(:addons_entity).first, Subscription::Addon.find_by(name: "Api Pack V3")
      assert feature_obj.send(:applicable_plan_addons).all? { |f| ["Api Pack V3"].include?(f.name) }
      assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Api Pack V3")
      ensure
        Account.current.subscription.addons = []
        Account.current.subscription.instance_variable_set("@added_addons", nil)
        Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it 'Saas management Added for Enterprise' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, []).at_least(:once)
      expect(Billing::Handler::Addons::SaasManagement).to receive(:call).with(addon: {id: "saas_management", quantity: 10, unit_price: 200}, subscription: Account.current.subscription, options: {operation: :addition, old_subscription: Account.current.subscription}).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({addons: [{id: "saas_management", quantity: 10, unit_price: 200}]})[:subscription], options: {subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {"saas_management": {id: "saas_management", quantity: 10, unit_price: 200}}.stringify_keys
      assert_equal feature_obj.send(:addons_entity).first, Subscription::Addon.find_by(name: "SaaS Management")
      assert feature_obj.send(:applicable_plan_addons).all? { |f| ["SaaS Management"].include?(f.name) }
      assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "SaaS Management")
      ensure
        Account.current.subscription.addons = []
        Account.current.subscription.instance_variable_set("@added_addons", nil)
        Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it 'Freshvisuals, itil modules v3 Added for growth' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, []).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({plan_id: 'growth_annual', addons: [{id: "itil_modules_v3", quantity: 10, unit_price: 200}, {id: "freshvisuals_v3", quantity: 20, unit_price: 400}]})[:subscription], options: {subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {"itil_modules_v3": {id: "itil_modules_v3", quantity: 10, unit_price: 200}, 'freshvisuals_v3': {id: "freshvisuals_v3", quantity: 20, unit_price: 400}}.stringify_keys
      assert_equal feature_obj.send(:addons_entity), Subscription::Addon.where(name: ["Itil Modules V3", "Freshvisuals V3"])
      assert feature_obj.send(:applicable_plan_addons).all? { |f| ["Itil Modules V3", "Freshvisuals V3"].include?(f.name) }
      assert Account.current.addons.all? { |f| ["Itil Modules V3", "Freshvisuals V3"].include?(f.name) }
      ensure
        Account.current.subscription.addons = []
        Account.current.subscription.instance_variable_set("@added_addons", nil)
        Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it 'Freshvisuals, itil_modules_v3 added for Enterprise should not work TC-61807567' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({addons: [{id: "itil_modules_v3", quantity: 10, unit_price: 200}, {id: "freshvisuals_v3", quantity: 20, unit_price: 400}]})[:subscription], options: {subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {"itil_modules_v3": {id: "itil_modules_v3", quantity: 10, unit_price: 200}, 'freshvisuals_v3': {id: "freshvisuals_v3", quantity: 20, unit_price: 400}}.stringify_keys
      assert_equal feature_obj.send(:applicable_plan_addons), []
      assert_equal Account.current.addons, []
      ensure
        Account.current.subscription.addons = []
        Account.current.subscription.instance_variable_set("@added_addons", nil)
        Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it 'should add business agent addon for pro/enterprise TC-61804437' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.addons = []
      subscription.save(validate: false)
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      subscription.instance_variable_set("@added_addons", nil)
      subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, []).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({plan_id: 'enterprise_monthly', addons: [{id: "business_agents", quantity: 5, unit_price: 3900}]})[:subscription], options: {subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), { 'business_agents': {id: 'business_agents', quantity: 5, unit_price: 3900} }.stringify_keys
      assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: 'Business Agents')
    ensure
        Account.current.subscription.addons = []
        Account.current.subscription.instance_variable_set("@added_addons", nil)
        Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    context 'fsitim addon' do
      def setup_subscription_plan_for_fsitim(plan_key)
        subscription = @account.subscription
        subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[plan_key]
        subscription.addons = []
        subscription.save(validate: false)
        @account.clear_subscription_from_cache
        Account.current.reload
        Account.current.subscription.reload
        subscription.instance_variable_set("@added_addons", nil)
        subscription.instance_variable_set("@removed_addons", nil)
      end

      after do
        Account.current.subscription.addons = []
        Account.current.subscription.instance_variable_set("@added_addons", nil)
        Account.current.subscription.instance_variable_set("@removed_addons", nil)
      end

      shared_examples 'adds fsitim addon for plan' do |plan_key, plan_id, addon_id, quantity, addon_name|
        it "adds fsitim addon for #{plan_key}" do
          setup_subscription_plan_for_fsitim(plan_key)
          expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, []).at_least(:once)
          feature_obj = Billing::InitiateFeatureSync.new(
            params: feature_sync_object({ plan_id: plan_id, addons: [{ id: addon_id, quantity: quantity, unit_price: 3900 }] })[:subscription],
            options: { subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription }
          )
          feature_obj.perform
          expected_addons = { addon_id.to_sym => { id: addon_id.to_s, quantity: quantity, unit_price: 3900 } }.stringify_keys
          assert_equal feature_obj.send(:construct_addons), expected_addons
          assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: addon_name)
        end
      end

      include_examples 'adds fsitim addon for plan', :enterprise, 'enterprise_monthly', 'freshservice_it_infra_mgmt_enterprise', 5, 'Freshservice IT Infra Mgmt Enterprise'
      include_examples 'adds fsitim addon for plan', :pro, 'pro_monthly', 'freshservice_it_infra_mgmt_pro', 10, 'Freshservice IT Infra Mgmt Pro'
      include_examples 'adds fsitim addon for plan', :growth, 'growth_monthly', 'freshservice_it_infra_mgmt_growth', 7, 'Freshservice IT Infra Mgmt Growth'

      it 'does not add fsitim addon for starter' do
        setup_subscription_plan_for_fsitim(:starter)
        feature_obj = Billing::InitiateFeatureSync.new(
          params: feature_sync_object({ plan_id: 'starter_monthly', addons: [{ id: 'freshservice_it_infra_mgmt_pro', quantity: 5, unit_price: 3900 }] })[:subscription],
          options: { subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription }
        )
        feature_obj.perform
        expect(Account.current.reload.addons_from_cache.present?).to be_falsey
      end
    end

    it 'Copilot Added for Enterprise annual plan' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      subscription.instance_variable_set("@added_addons", nil)
      subscription.instance_variable_set("@removed_addons", nil)
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, []).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({addons: [{id: "freddy_copilot_freshservice_usd_yearly", quantity: 10, unit_price: 200}]})[:subscription], options: {subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {"freddy_copilot": {:id=>"freddy_copilot_freshservice_usd_yearly", :quantity=>10, :unit_price=>200}}.stringify_keys
      assert_equal feature_obj.send(:addons_entity).first, Subscription::Addon.find_by(name: "Freddy Copilot")
      assert feature_obj.send(:applicable_plan_addons).all? { |f| ["Freddy Copilot"].include?(f.name) }
      assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Freddy Copilot")
    ensure
      Account.current.subscription.addons = []
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it 'Copilot Added for Enterprise monthly plan' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      subscription.instance_variable_set("@added_addons", nil)
      subscription.instance_variable_set("@removed_addons", nil)
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, []).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10, unit_price: 200}]})[:subscription], options: {subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {"freddy_copilot": {:id=>"freddy_copilot_freshservice_usd_monthly", :quantity=>10, :unit_price=>200}}.stringify_keys
      assert_equal feature_obj.send(:addons_entity).first, Subscription::Addon.find_by(name: "Freddy Copilot")
      assert feature_obj.send(:applicable_plan_addons).all? { |f| ["Freddy Copilot"].include?(f.name) }
      assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Freddy Copilot")
    ensure
      Account.current.subscription.addons = []
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it '0$ Migration for Enterprise monthly plan' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      subscription.instance_variable_set("@added_addons", nil)
      subscription.instance_variable_set("@removed_addons", nil)
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, []).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({addons: [{id: "freddy_freshservice_enterprise_grandfathering_usd", quantity: 10, unit_price: 200}]})[:subscription], options: {subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {"freddy_freshservice_enterprise": {:id=>"freddy_freshservice_enterprise_grandfathering_usd", :quantity=>10, :unit_price=>200}}.stringify_keys
      assert_equal feature_obj.send(:addons_entity).first, Subscription::Addon.find_by(name: "Freddy Freshservice Enterprise")
      assert feature_obj.send(:applicable_plan_addons).all? { |f| ["Freddy Freshservice Enterprise"].include?(f.name) }
      assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Freddy Freshservice Enterprise")
    ensure
      Account.current.subscription.addons = []
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it 'Copilot Added for Pro monthly plan' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      subscription.instance_variable_set("@added_addons", nil)
      subscription.instance_variable_set("@removed_addons", nil)
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, []).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({plan_id: 'pro_monthly', addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10, unit_price: 200}]})[:subscription], options: {subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {"freddy_copilot": {:id=>"freddy_copilot_freshservice_usd_monthly", :quantity=>10, :unit_price=>200}}.stringify_keys
      assert_equal feature_obj.send(:addons_entity).first, Subscription::Addon.find_by(name: "Freddy Copilot")
      assert feature_obj.send(:applicable_plan_addons).all? { |f| ["Freddy Copilot"].include?(f.name) }
      assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Freddy Copilot")
    ensure
      Account.current.subscription.addons = []
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it '0$ Migration for Pro monthly plan' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      subscription.instance_variable_set("@added_addons", nil)
      subscription.instance_variable_set("@removed_addons", nil)
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, []).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({plan_id: 'pro_monthly', addons: [{id: "freddy_freshservice_pro_grandfathering_usd", quantity: 10, unit_price: 200}]})[:subscription], options: {subscription: Account.current.subscription, existing_addons: [], old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {"freddy_freshservice_pro": {:id=>"freddy_freshservice_pro_grandfathering_usd", :quantity=>10, :unit_price=>200}}.stringify_keys
      assert_equal feature_obj.send(:addons_entity).first, Subscription::Addon.find_by(name: "Freddy Freshservice Pro")
      assert feature_obj.send(:applicable_plan_addons).all? { |f| ["Freddy Freshservice Pro"].include?(f.name) }
      assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Freddy Freshservice Pro")
    ensure
      Account.current.subscription.addons = []
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end


    it 'Copilot for Starter monthly plan' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
      subscription.save(validate: false)
      subscription.addons = []
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      subscription.instance_variable_set("@added_addons", nil)
      subscription.instance_variable_set("@removed_addons", nil)
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({plan_id: 'starter_monthly',addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10, unit_price: 200}]})[:subscription], options: {subscription: Account.current.subscription.reload, existing_addons: [], old_subscription: Account.current.subscription.reload })
      feature_obj.perform
      assert feature_obj.send(:applicable_plan_addons).empty?
      assert Account.current.reload.addons.empty?
    ensure
      Account.current.subscription.addons = []
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end
  end

  context 'Addons Removed' do
    it 'API pack v3 removed from Enterprise' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.addons = [Subscription::Addon.find_by(name: "Api Pack V3")]
      subscription.save(validate: false)
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, Account.current.addons.to_a).at_least(:once)
      expect(Billing::Handler::Addons::ApiPackV3).to receive(:call).with(addon: nil, subscription: Account.current.subscription, options: {operation: :removal, old_subscription: Account.current.subscription}).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: Account.current.subscription, existing_addons: Account.current.addons.to_a, old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {}
      assert_equal feature_obj.send(:addons_entity), []
      assert_equal feature_obj.send(:applicable_plan_addons), []
      assert_equal Account.current.reload.addons, []
      ensure
        Account.current.subscription.addons = []
        Account.current.subscription.instance_variable_set("@added_addons", nil)
        Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it 'Saas management removed for Enterprise' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.addons = [Subscription::Addon.find_by(name: "SaaS Management")]
      subscription.save(validate: false)
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, Account.current.addons.to_a).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: Account.current.subscription, existing_addons: Account.current.addons.to_a, old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {}
      assert_equal feature_obj.send(:addons_entity), []
      assert_equal feature_obj.send(:applicable_plan_addons), []
      assert_equal Account.current.reload.addons, []
      ensure
        Account.current.subscription.addons = []
        Account.current.subscription.instance_variable_set("@added_addons", nil)
        Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it 'should remove business agent addon for enterprise' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.addons = [Subscription::Addon.find_by(name: "Business Agents")]
      subscription.save(validate: false)
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, Account.current.addons.to_a).at_least(:once)
      expect(Billing::Handler::Addons::BusinessAgent).to receive(:call).with(addon: nil, subscription: Account.current.subscription, options: {operation: :removal, old_subscription: Account.current.subscription}).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: Account.current.subscription, existing_addons: Account.current.addons.to_a, old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {}
      assert_equal feature_obj.send(:addons_entity), []
      assert_equal feature_obj.send(:applicable_plan_addons), []
      assert_equal Account.current.reload.addons, []
      ensure
        Account.current.subscription.addons = []
        Account.current.subscription.instance_variable_set("@added_addons", nil)
        Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it 'should remove copilot addon for enterprise' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.addons = [Subscription::Addon.find_by(name: "Freddy Copilot")]
      subscription.save(validate: false)
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, Account.current.addons.to_a).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: Account.current.subscription, existing_addons: Account.current.addons.to_a, old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {}
      assert_equal feature_obj.send(:addons_entity), []
      assert_equal feature_obj.send(:applicable_plan_addons), []
      assert_equal Account.current.reload.addons, []
    ensure
      Account.current.subscription.addons = []
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end

    it 'should remove 0$ migration addon for enterprise' do
      subscription = @account.subscription
      subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      subscription.addons = [Subscription::Addon.find_by(name: "Freddy Freshservice Enterprise")]
      subscription.save(validate: false)
      @account.clear_subscription_from_cache
      Account.current.reload
      Account.current.subscription.reload
      expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, Account.current.subscription, Account.current.addons.to_a).at_least(:once)
      feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: Account.current.subscription, existing_addons: Account.current.addons.to_a, old_subscription: Account.current.subscription })
      feature_obj.perform
      assert_equal feature_obj.send(:construct_addons), {}
      assert_equal feature_obj.send(:addons_entity), []
      assert_equal feature_obj.send(:applicable_plan_addons), []
      assert_equal Account.current.reload.addons, []
    ensure
      Account.current.subscription.addons = []
      Account.current.subscription.instance_variable_set("@added_addons", nil)
      Account.current.subscription.instance_variable_set("@removed_addons", nil)
    end
  end

  context 'Business Agent Addon Trial is active' do

    before_all do
      @account.features.send(:business_agent_addon_trial).create
    end

    before(:each) do
      @ba_addon_trial = create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:active])
      create_sub_addon_mapping('Business Agents')
      @account.subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      @account.subscription.save(validate: false)
      @account.subscription.instance_variable_set("@added_addons", nil)
      @account.subscription.instance_variable_set("@removed_addons", nil)
      @account.subscription.reload
      @account.clear_subscription_from_cache
      @account.clear_trial_addons_from_cache
    end

    context 'plan changed' do
      it 'Business Agent Trial Addon removed when plan is downgraded to growth/starter' do
        subscription = @account.subscription
        subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
        subscription.save(validate: false)
        @account.subscription.reload
        old_subscription = @account.subscription.dup
        old_subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
        expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, old_subscription, []).at_least(:once)
        feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: subscription, existing_addons: [], old_subscription: old_subscription })
        feature_obj.perform
        assert_equal Account.current.reload.addons, []
        @ba_addon_trial.reload
        expect(@ba_addon_trial.status).to eq(Trial::Constants::TRIAL_STATUSES[:cancelled])
      end

      it 'Business Agent Trial Addon is same when plan got upgraded' do
        old_subscription = @account.subscription.dup
        old_subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro]
        expect_any_instance_of(Saas::SubscriptionActions).to receive(:change_plan).with(Account.current, old_subscription, []).at_least(:once)
        feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: @account.subscription, existing_addons: [], old_subscription: old_subscription })
        feature_obj.perform
        assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Business Agents")
        @ba_addon_trial.reload
        expect(@ba_addon_trial.status).to eq(Trial::Constants::TRIAL_STATUSES[:active])
      end
    end

    context 'Addons Added' do
      it 'Business Agent Trial addon is same when other addons are added' do
        feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({addons: [{id: "saas_management", quantity: 10, unit_price: 200}]})[:subscription], options: {subscription: @account.subscription, existing_addons: [], old_subscription: @account.subscription })
        feature_obj.perform
        assert Account.current.addons.all? { |f| ["Business Agents", "SaaS Management"].include?(f.name) }
        @ba_addon_trial.reload
        expect(@ba_addon_trial.status).to eq(Trial::Constants::TRIAL_STATUSES[:active])
      end

      it 'Business Agent Trial Addon changed to actual when Business Agent Addon is added' do
        feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({addons: [{id: "business_agents", quantity: 10, unit_price: 200}]})[:subscription], options: {subscription:@account.subscription, existing_addons: Account.current.addons.to_a, old_subscription: @account.subscription })
        feature_obj.perform
        assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Business Agents")
        @ba_addon_trial.reload
        expect(@ba_addon_trial.status).to eq(Trial::Constants::TRIAL_STATUSES[:cancelled])
      end

      it 'Expect error to be logged on exception in subscription actions plan change' do
        begin
          allow_any_instance_of(Account).to receive(:remove_features).and_raise('Exception')
          expect(NewRelic::Agent).to receive(:notice_error).with(Exception, { description: "Subscription action: Exception in process_plan_change: account_id: #{@account.id} Exception" }).once
          subscription_actions = Saas::SubscriptionActions.new
          subscription_actions.safe_send(:process_plan_change, @account, [], [])
        rescue
          # handling rubocop: SuppressedException
        end
      end
    end
  end

  context 'On plan change downgrade' do

    context 'Copilot addon' do

      before(:each) do
        create_sub_addon_mapping('Freddy Copilot')
        @account.subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
        @account.subscription.save(validate: false)
        @account.subscription.instance_variable_set("@added_addons", nil)
        @account.subscription.instance_variable_set("@removed_addons", nil)
        @account.subscription.reload
        @account.clear_subscription_from_cache
      end

      it 'Copilot Addon removed when plan is downgraded to growth/starter' do
        stub_request(:get, 'https://www.workato.com/api/managed_users/E1/recipes').
        with(
          headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummy',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
          }).
        to_return(status: 200, body: '', headers: {})
        subscription = @account.subscription
        subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
        subscription.save(validate: false)
        @account.subscription.reload
        assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Freddy Copilot")
        old_subscription = @account.subscription.dup
        old_subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
        feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: subscription, existing_addons: [], old_subscription: old_subscription })
        feature_obj.perform
        assert_equal Account.current.reload.addons, []
      end

      it 'Copilot Addon removed when plan is downgraded to Pro' do
        subscription = @account.subscription
        subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro]
        subscription.save(validate: false)
        @account.subscription.reload
        assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Freddy Copilot")
        old_subscription = @account.subscription.dup
        old_subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
        feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object({plan_id: 'pro_monthly', addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10, unit_price: 200}]})[:subscription], options: {subscription: subscription, existing_addons: [], old_subscription: old_subscription })
        feature_obj.perform
        assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Freddy Copilot")
      end
    end

    context 'Insights addon' do

      before(:each) do
        @account.subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
        @account.subscription.save(validate: false)
        @account.subscription.instance_variable_set("@added_addons", nil)
        @account.subscription.instance_variable_set("@removed_addons", nil)
        @account.subscription.reload
        @account.clear_subscription_from_cache
      end

      it 'Insights Addon removed when plan is downgraded to growth/starter' do
        stub_request(:get, 'https://www.workato.com/api/managed_users/E1/recipes').
        with(
          headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummy',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
          }).
        to_return(status: 200, body: '', headers: {})
        subscription = @account.subscription
        subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
        subscription.save(validate: false)
        @account.subscription.reload
        old_subscription = @account.subscription.dup
        old_subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
        feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: subscription, existing_addons: [], old_subscription: old_subscription })
        feature_obj.perform
        assert_equal Account.current.reload.addons, []
      end

    end

    context '0$ Migration addon' do

      before(:each) do
        @account.subscription.instance_variable_set("@added_addons", nil)
        @account.subscription.instance_variable_set("@removed_addons", nil)
        @account.subscription.reload
        @account.clear_subscription_from_cache
      end

      it '0$ Migration Addon removed when plan is downgraded to growth/starter TC-61807589' do
        stub_request(:get, 'https://www.workato.com/api/managed_users/E1/recipes').
        with(
          headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummy',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
          }).
        to_return(status: 200, body: '', headers: {})
        create_sub_addon_mapping('Freddy Freshservice Enterprise')
        subscription = @account.subscription
        subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
        subscription.save(validate: false)
        @account.clear_subscription_from_cache
        @account.subscription.reload
        assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Freddy Freshservice Enterprise")
        old_subscription = @account.subscription.dup
        old_subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
        feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: subscription, existing_addons: [], old_subscription: old_subscription })
        feature_obj.perform
        assert_equal Account.current.reload.addons, []
      end

      it '0$ Migration Addon removed when plan is downgraded to growth/starter' do
        stub_request(:get, 'https://www.workato.com/api/managed_users/E1/recipes').
        with(
          headers: {
          'Accept' => 'application/json',
          'Authorization' => 'Bearer dummy',
          'Content-Type' => 'application/json',
          'User-Agent' => 'Freshdesk'
          }).
        to_return(status: 200, body: '', headers: {})
        create_sub_addon_mapping('Freddy Freshservice Pro')
        subscription = @account.subscription
        subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:growth]
        subscription.save(validate: false)
        @account.clear_subscription_from_cache
        @account.subscription.reload
        assert_equal Account.current.reload.addons.first, Subscription::Addon.find_by(name: "Freddy Freshservice Pro")
        old_subscription = @account.subscription.dup
        old_subscription.subscription_plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:pro]
        feature_obj = Billing::InitiateFeatureSync.new(params: feature_sync_object[:subscription], options: {subscription: subscription, existing_addons: [], old_subscription: old_subscription })
        feature_obj.perform
        assert_equal Account.current.reload.addons, []
      end
    end
  end
end
