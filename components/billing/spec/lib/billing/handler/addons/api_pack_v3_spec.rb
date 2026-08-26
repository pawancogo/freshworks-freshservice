# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Addons::ApiPackV3 do

  context 'When addon added' do
    it 'should call subscription notifier if addon is added with proper reason' do
      expect(SubscriptionNotifier).to receive(:api_pack_addon_update).with(Account.current, 'Added API Pack', 1).at_least(:once)
      Billing::Handler::Addons::ApiPackV3.call(addon: {id: 'api_pack_v3', quantity: 1}, subscription: @account.subscription, options: {operation: :addition})
    end

    it 'should update the API limit in Redis for pack 1 and enqueue the update in Fluffy' do
      expect(SidekiqWorker).to receive(:enqueue).with(UpdateFluffy, { account_id: Account.current.id, action: "update_account", granularity: "MINUTE" })
      Billing::Handler::Addons::ApiPackV3.call(addon: {id: 'api_pack_v3', quantity: 1}, subscription: @account.subscription, options: {operation: :addition})
      expect(Class.new.extend(Helpdesk::ApiMethods).api_min_limit[:total]).to eq(SubscriptionPlan::ADDON_API_PACK_LIMITS.stringify_keys["1"][:overall_limit])
    end

    it 'should update the API limit in Redis for pack 2 and enqueue the update in Fluffy' do
      expect(SidekiqWorker).to receive(:enqueue).with(UpdateFluffy, { account_id: Account.current.id, action: "update_account", granularity: "MINUTE" })
      Billing::Handler::Addons::ApiPackV3.call(addon: {id: 'api_pack_v3', quantity: 2}, subscription: @account.subscription, options: {operation: :addition})
      expect(Class.new.extend(Helpdesk::ApiMethods).api_min_limit[:total]).to eq(SubscriptionPlan::ADDON_API_PACK_LIMITS.stringify_keys["2"][:overall_limit])
    end
  end

  context 'When addon updated' do
    it 'should update the API limit in Redis for pack 1 and enqueue the update in Fluffy' do
      expect(SidekiqWorker).to receive(:enqueue).with(UpdateFluffy, { account_id: Account.current.id, action: "update_account", granularity: "MINUTE" })
      Billing::Handler::Addons::ApiPackV3.call(addon: {id: 'api_pack_v3', quantity: 1}, subscription: @account.subscription, options: {operation: :updated})
      expect(Class.new.extend(Helpdesk::ApiMethods).api_min_limit[:total]).to eq(SubscriptionPlan::ADDON_API_PACK_LIMITS.stringify_keys["1"][:overall_limit])
    end
  end

  context 'When addon removed' do
    it 'should call subscription notifier if addon is removed with proper reason' do
      expect(SubscriptionNotifier).to receive(:api_pack_addon_update).with(Account.current, 'Removed API Pack', nil).at_least(:once)
      Billing::Handler::Addons::ApiPackV3.call(addon: nil, subscription: @account.subscription, options: {operation: :removal})
    end

    it 'should update the API limit in Redis based on the quantity and enqueue the update in Fluffy' do
      expect(SidekiqWorker).to receive(:enqueue).with(UpdateFluffy, { account_id: Account.current.id, action: "update_account", granularity: "MINUTE" })
      Billing::Handler::Addons::ApiPackV3.call(addon: nil, subscription: @account.subscription, options: {operation: :removal})
      expect(Class.new.extend(Helpdesk::ApiMethods).api_min_limit[:total]).to eq(80)
    end
  end
end
