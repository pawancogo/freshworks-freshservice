# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Billing::ServiceObjects::UpdateAddons do

  context 'Addon get Added' do
    it 'Business agent got added' do
       Subscription::AddonMapping.where(account_id: @account.id).delete_all
       @account.clear_addons_from_cache
       @account.subscription.reload
       subscription = @account.subscription
       plan_entity = SubscriptionPlan.find_by(name:  'Enterprise')
       addons_entity = Subscription::Addon.where(name: 'Business Agents')
       applicable_plan_addons = subscription.applicable_addons(addons_entity, plan_entity)
       cb_addon_params = {"business_agents": {"amount": 3900, "id": "business_agents", "object": "addon", "quantity": 1, "unit_price": 3900}}
       update_obj = Billing::ServiceObjects::UpdateAddons.new(params: {cb_addon_params: cb_addon_params, applicable_plan_addons: applicable_plan_addons}).process
       assert_equal update_obj[:addons_added], addons_entity
       assert_equal update_obj[:addons_removed], []
       assert_equal update_obj[:addons_updated], []
       assert_equal @account.addons_from_cache, {business_agents: {quantity: 1, addon_object: addons_entity.first}}
        ensure
          Subscription::AddonMapping.where(account_id: @account.id).delete_all
          @account.clear_addons_from_cache
          @account.subscription.reload
     end

    it 'business agent along with other addons got added' do
       Subscription::AddonMapping.where(account_id: @account.id).delete_all
       @account.clear_addons_from_cache
       @account.subscription.reload
       subscription = @account.subscription
       plan_entity = SubscriptionPlan.find_by(name:  'Enterprise')
       addons_entity = Subscription::Addon.where(name: ['Business Agents', 'SaaS Management'])
       applicable_plan_addons = subscription.applicable_addons(addons_entity, plan_entity)
       cb_addon_params = {"business_agents": {"amount": 3900, "id": "business_agents", "object": "addon", "quantity": 3, "unit_price": 3900}, 'saas_management': {"amount": 3900, "id": "saas_management", "object": "addon", "quantity": 5, "unit_price": 4500}}
       update_obj = Billing::ServiceObjects::UpdateAddons.new(params: {cb_addon_params: cb_addon_params, applicable_plan_addons: applicable_plan_addons}).process
       assert_equal update_obj[:addons_added], addons_entity
       assert_equal update_obj[:addons_removed], []
       assert_equal update_obj[:addons_updated], []
       assert_equal @account.addons_from_cache, {business_agents: {quantity: 3, addon_object: addons_entity[1]}, saas_management: {quantity: 5, addon_object: addons_entity[0]} }
       ensure
         Subscription::AddonMapping.where(account_id: @account.id).delete_all
         @account.clear_addons_from_cache
         @account.subscription.reload
     end

    it 'business agent along with other addons got added with an existing addon' do
       Subscription::AddonMapping.where(account_id: @account.id).delete_all
       @account.clear_addons_from_cache
       subscription = @account.subscription
       @account.subscription.reload
       addons_entity = Subscription::Addon.where(name: ['Api Pack V3'])
       sub_addon_mapping = Subscription::AddonMapping.new
       sub_addon_mapping.subscription_id = subscription.id
       sub_addon_mapping.subscription_addon_id = addons_entity.first.id
       sub_addon_mapping.quantity = 2
       sub_addon_mapping.account_id = @account.id
       sub_addon_mapping.save
       @account.clear_addons_from_cache
       @account.subscription.reload
       plan_entity = SubscriptionPlan.find_by(name:  'Enterprise')
       addons_entity = Subscription::Addon.where(name: ['Business Agents', 'SaaS Management', 'Api Pack V3'])
       applicable_plan_addons = subscription.applicable_addons(addons_entity, plan_entity)
       cb_addon_params = {"business_agents": {"amount": 3900, "id": "business_agents", "object": "addon", "quantity": 3, "unit_price": 3900}, 'saas_management': {"amount": 3900, "id": "saas_management", "object": "addon", "quantity": 5, "unit_price": 4500}, 'api_pack_v3': {"amount": 3900, "id": "api_pack_v3", "object": "addon", "quantity": 2, "unit_price": 4500} }
       update_obj = Billing::ServiceObjects::UpdateAddons.new(params: {cb_addon_params: cb_addon_params, applicable_plan_addons: applicable_plan_addons}).process
       assert_equal update_obj[:addons_added], addons_entity.reject { |f| f.name == 'Api Pack V3' }
       assert_equal update_obj[:addons_removed], []
       assert_equal update_obj[:addons_updated], addons_entity.select { |f| f.name == 'Api Pack V3' }
       assert_equal @account.addons_from_cache, {business_agents: {quantity: 3, addon_object: addons_entity[2]}, saas_management: {quantity: 5, addon_object: addons_entity[1]}, api_pack_v3: {quantity: 2, addon_object: addons_entity[0]}  }
       ensure
         Subscription::AddonMapping.where(account_id: @account.id).delete_all
         @account.clear_addons_from_cache
         @account.subscription.reload
     end

  end

  context 'Addon got removed' do
    it 'API pack got removed' do
       Subscription::AddonMapping.where(account_id: @account.id).delete_all
       @account.clear_addons_from_cache
       subscription = @account.subscription
       @account.subscription.reload
       addons_entity = Subscription::Addon.where(name: ['Api Pack V3'])
       sub_addon_mapping = Subscription::AddonMapping.new
       sub_addon_mapping.subscription_id = subscription.id
       sub_addon_mapping.subscription_addon_id = addons_entity.first.id
       sub_addon_mapping.quantity = 2
       sub_addon_mapping.account_id = @account.id
       sub_addon_mapping.save
       @account.clear_addons_from_cache
       @account.subscription.reload
       update_obj = Billing::ServiceObjects::UpdateAddons.new(params: {cb_addon_params: {}, applicable_plan_addons: []}).process
       assert_equal update_obj[:addons_added], []
       assert_equal update_obj[:addons_removed], addons_entity
       assert_equal update_obj[:addons_updated], []
       assert_equal @account.addons_from_cache, {}
       ensure
         Subscription::AddonMapping.where(account_id: @account.id).delete_all
         @account.clear_addons_from_cache
         @account.subscription.reload
     end
  end

  context 'Addon got updated' do
    it 'API pack got updated' do
       Subscription::AddonMapping.where(account_id: @account.id).delete_all
       @account.clear_addons_from_cache
       subscription = @account.subscription
       @account.subscription.reload
       addons_entity = Subscription::Addon.where(name: ['Api Pack V3'])
       sub_addon_mapping = Subscription::AddonMapping.new
       sub_addon_mapping.subscription_id = subscription.id
       sub_addon_mapping.subscription_addon_id = addons_entity.first.id
       sub_addon_mapping.quantity = 2
       sub_addon_mapping.account_id = @account.id
       sub_addon_mapping.save
       @account.clear_addons_from_cache
       @account.subscription.reload
       cb_addon_params = {"api_pack_v3": {"amount": 3900, "id": "api_pack_v3", "object": "addon", "quantity": 10, "unit_price": 3900}}
       update_obj = Billing::ServiceObjects::UpdateAddons.new(params: {cb_addon_params: cb_addon_params, applicable_plan_addons: addons_entity}).process
       assert_equal update_obj[:addons_added], []
       assert_equal update_obj[:addons_removed], []
       assert_equal update_obj[:addons_updated], addons_entity
       assert_equal @account.addons_from_cache, {api_pack_v3: {quantity: 10, addon_object: addons_entity[0]}}
       ensure
         Subscription::AddonMapping.where(account_id: @account.id).delete_all
         @account.clear_addons_from_cache
         @account.subscription.reload
     end
  end

  context 'Trial Addons' do

    let(:plan_entity) { SubscriptionPlan.find_by(name:  'Enterprise') }

    before_all do
      @account.features.send(:business_agent_addon_trial).create
      Subscription::AddonMapping.where(account_id: @account.id).delete_all
    end

    before(:each) do
      @account.clear_addons_from_cache
      create_sub_addon_mapping('Business Agents')
      @account.subscription.reload
    end

    it 'should not remove business agent addon when other addons are added' do
      create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:active])
      @account.clear_trial_addons_from_cache
      applicable_addons_entity = Subscription::Addon.where(name: ['Api Pack V3'])
      addons_entity = Subscription::Addon.where(name: ['Business Agents', 'Api Pack V3'])
      applicable_plan_addons = @account.subscription.applicable_addons(applicable_addons_entity, plan_entity)
      cb_addon_params = {'api_pack_v3': {"amount": 3900, "id": "api_pack_v3", "object": "addon", "quantity": 2, "unit_price": 4500} }
      update_obj = Billing::ServiceObjects::UpdateAddons.new(params: {cb_addon_params: cb_addon_params, applicable_plan_addons: applicable_plan_addons}).process
      assert_equal update_obj[:addons_added], applicable_addons_entity
      assert_equal update_obj[:addons_removed], []
      assert_equal update_obj[:addons_updated], []
      assert_equal @account.addons_from_cache, {business_agents: {quantity: 10, addon_object: addons_entity[1]}, api_pack_v3: {quantity: 2, addon_object: addons_entity[0]}  }
    end

    it 'should remove business agent addon when other addons are added and business agent trial is already inactive/cancelled' do
      create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:cancelled])
      @account.clear_trial_addons_from_cache
      addons_entity = Subscription::Addon.where(name: ['Api Pack V3'])
      ba_addon_entity = Subscription::Addon.where(name: ['Business Agents'])
      applicable_plan_addons = @account.subscription.applicable_addons(addons_entity, plan_entity)
      cb_addon_params = {'api_pack_v3': {"amount": 3900, "id": "api_pack_v3", "object": "addon", "quantity": 2, "unit_price": 4500} }
      update_obj = Billing::ServiceObjects::UpdateAddons.new(params: {cb_addon_params: cb_addon_params, applicable_plan_addons: applicable_plan_addons}).process
      assert_equal update_obj[:addons_added], addons_entity
      assert_equal update_obj[:addons_removed], ba_addon_entity
      assert_equal update_obj[:addons_updated], []
      assert_equal @account.addons_from_cache, {api_pack_v3: {quantity: 2, addon_object: addons_entity[0]} }
    end

    it 'should update business agent addon quantity when business agent addon is added and quantity is different from default trial quantity' do
      create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:cancelled])
      addons_entity = Subscription::Addon.where(name: ['Business Agents'])
      applicable_plan_addons = @account.subscription.applicable_addons(addons_entity, plan_entity)
      cb_addon_params = {'business_agents': {"amount": 3900, "id": "business_agents", "object": "addon", "quantity": 2, "unit_price": 4500} }
      update_obj = Billing::ServiceObjects::UpdateAddons.new(params: {cb_addon_params: cb_addon_params, applicable_plan_addons: applicable_plan_addons}).process
      assert_equal update_obj[:addons_added], []
      assert_equal update_obj[:addons_removed], []
      assert_equal update_obj[:addons_updated], [addons_entity[0]]
      assert_equal @account.addons_from_cache, {business_agents: {quantity: 2, addon_object: addons_entity[0]} }
    end
  end
end
