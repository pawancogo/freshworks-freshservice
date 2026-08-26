# frozen_string_literal: true
require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Entities::Executor do

  context 'without corrections to CB' do
    before do
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return(asset_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return(fr_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({ result: { agent_limit: 10 } }))
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..2))
    end

    context 'agent and asset/fr limits' do
      it 'should update agent limit' do
        params = ubx_subscription_object({plan_quantity: 10})
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}
        assert_equal Account.current.subscription.agent_limit, 10
      end

      it 'should update agent limit && asset limit' do
        @account.subscription.state = 'active'
        @account.subscription.save
        params = ubx_subscription_object({addons: [{id: "500_packet_v3", quantity: 1}], plan_quantity: 10})
        allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "500_packet_v3", quantity: 1}], resync: false, asset_size: 500})
        allow_any_instance_of(Subscription).to receive(:total_assets).and_return(200)
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}
        assert_equal Account.current.subscription.agent_limit, 10
        assert_equal Account.current.subscription.total_assets_limit, 600
      end

      it 'should update agent limit && asset limit unlimited pack' do
        params = ubx_subscription_object({ addons: [{ id: "unlimited_packet_v3", quantity: 1 }], plan_quantity: 10 })
        allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "unlimited_packet_v3", quantity: 1}], resync: false, asset_size: nil})
        allow_any_instance_of(Subscription).to receive(:total_assets).and_return(200)
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}
        assert_equal Account.current.subscription.agent_limit, 10
        assert_equal Account.current.subscription.total_assets_limit, nil
      end

      it 'should update agent limit && fr_limit' do
        params = ubx_subscription_object({addons: [{id: "fr_project", quantity: 10}],  plan_quantity: 10})
        allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return({result: [{id: "fr_project", quantity: 10, unit_price: 200}], resync: false})
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}
        assert_equal Account.current.subscription.agent_limit, 10
        assert_equal Account.current.subscription.requester_pm_total_licenses, 10
      end

      it 'should update agent limit , asset limit, fr limit ' do
        params = ubx_subscription_object({addons: [{id: "500_packet_v3", quantity: 1}],  plan_quantity: 10})
        allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "500_packet_v3", quantity: 1}], resync: false, asset_size: 500})
        allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return({result: [{id: "fr_project", quantity: 10, unit_price: 200}], resync: false})
        allow_any_instance_of(Subscription).to receive(:total_assets).and_return(200)
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}
        assert_equal Account.current.subscription.agent_limit, 10
        assert_equal Account.current.subscription.total_assets_limit, 600
        assert_equal Account.current.subscription.requester_pm_total_licenses, 10
      end
    end

    context 'copilot' do
      it 'should update copilot limit ' do
        params = ubx_subscription_object({addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10}, {id: "freddy_freshservice_enterprise_grandfathering_usd", quantity: 10}],  plan_quantity: 10})
        allow_any_instance_of(Billing::Handler::Entities::Copilot).to receive(:perform).and_return({result: [{id: "freddy_copilot", quantity: 10}], resync: false})
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}
        assert_equal Account.current.subscribed_freddy_addon_licenses(:freddy_copilot), 10
      end

      it 'should update with string addons' do
        params = ubx_subscription_object({addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10}, {id: "freddy_freshservice_enterprise_grandfathering_usd", quantity: 10}],  plan_quantity: 10})
        allow_any_instance_of(Billing::Handler::Entities::Executor).to receive(:construct_addons).and_return([{:id=>"freddy_copilot_freshservice_usd_monthly", :quantity=>10}.deep_stringify_keys!])
        allow_any_instance_of(Billing::Handler::Entities::Copilot).to receive(:perform).and_return({result: [{id: "freddy_copilot", quantity: 10}], resync: false})
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}
      end
    end

    context 'sandbox addon' do
      before do
        allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "500_packet_v3", quantity: 1}], resync: false, asset_size: 500})
        allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return({result: [{id: "fr_project", quantity: 10, unit_price: 200}], resync: false})
      end

      it 'should update sandbox limit ' do
        @account.subscription.state = 'active'
        @account.subscription.save
        params = ubx_subscription_object({addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10}, {id: "freddy_freshservice_enterprise_grandfathering_usd", quantity: 10}, {id: "freshservice_sandbox_usd_monthly", quantity: 1}],  plan_quantity: 10})
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}
        assert_equal Account.current.addons_from_cache[:sandbox][:quantity], 1
      end

      it 'should resync sandbox addon quantity > 2 ' do
        params = ubx_subscription_object({addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10}, {id: "freddy_freshservice_enterprise_grandfathering_usd", quantity: 10}, {id: "freshservice_sandbox_usd_monthly", quantity: 3}],  plan_quantity: 10})
        @account.subscription.addons = [Subscription::Addon.find_by(name: "Freddy Copilot")]
        @account.subscription.state = 'active'
        @account.subscription.save
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {"addons[id][2]"=>"freshservice_sandbox_usd_monthly", "addons[quantity][2]"=>2}
      ensure
        @account.subscription.state = 'trial'
        @account.subscription.save
      end

      it 'should resync sandbox in trial state ' do
        params = ubx_subscription_object({addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10}, {id: "freddy_freshservice_enterprise_grandfathering_usd", quantity: 10}, {id: "freshservice_sandbox_usd_monthly", quantity: 3}],  plan_quantity: 10})
        @account.subscription.addons = [Subscription::Addon.find_by(name: "Freddy Copilot")]
        @account.subscription.save
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {'addons[id][2]': 'freshservice_sandbox_usd_monthly', 'addons[quantity][2]': 2}.with_indifferent_access
      end
    end

    context 'fsitim addon' do
      before do
        allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "500_packet_v3", quantity: 1}], resync: false, asset_size: 500})
        allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return({result: [{id: "fr_project", quantity: 10, unit_price: 200}], resync: false})
        @account.subscription.addons = [Subscription::Addon.find_by(name: "Freddy Copilot")]
        @account.subscription.save
      end

      it 'should resync fsitim_pro_in trial state fsitim_pro_usd_monthly ' do
        params = ubx_subscription_object({addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10}, {id: "fsitim_pro_usd_monthly", quantity: 1}],  plan_quantity: 10})
        allow_any_instance_of(Billing::Handler::Entities::Fsitim).to receive(:perform).and_return({result: [{id: "fsitim_pro_usd_monthly", quantity: 2, unit_price: 200}], resync: true})
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {"addons[id][2]": "fsitim_pro_usd_monthly", "addons[quantity][2]": 2, "addons[unit_price][2]": 200}.with_indifferent_access
      end

      it 'should not resync fsitim_pro_in trial state and update the addon' do
        params = ubx_subscription_object({addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10}, {id: "fsitim_pro_usd_monthly", quantity: 2}],  plan_quantity: 10})
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}.with_indifferent_access
      end
    end

    context 'sprout plan' do
      before do
        allow_any_instance_of(Subscription).to receive(:free?).and_return(true)
      end

      it 'should update Agent limit for sprout' do
        params = ubx_subscription_object({plan_quantity: 3, plan_id: 'sprout_annual'})
        allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 3}}))
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}
        assert_equal Account.current.subscription.agent_limit, 3
      end

      it 'should enqueue the update amount worker job' do
        params = ubx_subscription_object({plan_quantity: 3, plan_id: 'sprout_annual'})
        allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 3}}))
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge({old_subscription: Psych.dump(Account.current.subscription), amount_changed: true}))
        exec_obj.call
        expect(Sidekiq::Queues.jobs_by_worker['Billing::UpdateAmountWorker'].count).to eq(1)
      end

      it 'should update Agent limit for sprout to throw error' do
        params = ubx_subscription_object({plan_quantity: 3, plan_id: 'sprout_annual'})
        allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 10}}))
        allow(Rails.logger).to receive(:error)
        allow(Rails.logger).to receive(:tagged)
        error_message_prefix = "Error while saving subscription Account_id: #{Account.current.id} ErrorMessage: {agent_limit:"
        allow(Rails.logger).to receive(:error).with(/^#{Regexp.escape(error_message_prefix)}/)
        expect(Rails.logger).to receive(:tagged).with('Resync-worker-EntitiesMismatch-subscription-error').once
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}
      end

      it 'should not update Agent limit for sprout and throw error' do
        params = ubx_subscription_object({plan_quantity: 3, plan_id: 'sprout_annual'})
        @account.subscription.plan_id = 1
        @account.subscription.save(validate: false)
        allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 10}}))
        allow(Rails.logger).to receive(:error)
        allow(Rails.logger).to receive(:tagged)
        error_message_prefix = "Error while saving subscription Account_id: #{Account.current.id} ErrorMessage: {agent_limit:"
        allow(Rails.logger).to receive(:error).with(/^#{Regexp.escape(error_message_prefix)}/)
        expect(Rails.logger).to receive(:tagged).with('Resync-worker-Sprout-EntitiesMismatch-subscription-error').once
        exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
        exec_obj.call
        assert_equal exec_obj.send(:construct_resync_values), {}
      ensure
        @account.subscription.plan_id = 14
        @account.subscription.save(validate: false)
      end
    end
  end

  context 'with corrections to CB' do

    before { allow_any_instance_of(Billing::UbxWrapper).to receive(:header).and_return({}) }

    it 'should update agent limit in CB if db count > cb count' do
      params = ubx_subscription_object({plan_quantity: 5})
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return(asset_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return(fr_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 10}, resync: true}))
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..10))
      ubx_subscription_id = Faker::Number.number(digits: 20)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      url = "https://int.ubx.freshworks360.io/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      assert_equal exec_obj.send(:construct_resync_values), {plan_quantity: 10}
      assert_equal Account.current.subscription.agent_limit, 10
    end

    it 'should update agent limit & asset limit in CB if db count > cb count' do
      params = ubx_subscription_object({addons: [{id: "500_packet_v3", quantity: 1}], plan_quantity: 5})
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "500_packet_v3", quantity: 1}], resync: true, asset_size: 500})
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return(fr_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 10}, resync: true}))
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..10))
      allow_any_instance_of(Subscription).to receive(:total_assets).and_return(200)
      ubx_subscription_id = Faker::Number.number(digits: 20)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      url = "#{::Billing::UBX_CONFIG['endpoint']}/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      @counter = 0
      cb_params = [{id: "500_packet_v3", quantity: 1}].each_with_object({plan_quantity: 10}) do |addon, result|
        construct_addon(addon, result)
        @counter += 1
      end
      assert_equal exec_obj.send(:construct_resync_values), cb_params
      assert_equal Account.current.subscription.agent_limit, 10
      assert_equal Account.current.subscription.total_assets_limit, 600
    end

    it 'should update agent limit & asset limit with unit price in CB if db count > cb count' do
      params = ubx_subscription_object({addons: [{id: "500_packet_v3", quantity: 1, unit_price: 100}], plan_quantity: 5})
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "500_packet_v3", quantity: 1, unit_price: 100}], resync: true, asset_size: 500})
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return(fr_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 10}, resync: true}))
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..10))
      allow_any_instance_of(Subscription).to receive(:total_assets).and_return(200)
      ubx_subscription_id = Faker::Number.number(digits: 20)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      url = "#{::Billing::UBX_CONFIG['endpoint']}/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      @counter = 0
      cb_params = [{id: "500_packet_v3", quantity: 1, unit_price: 100}].each_with_object({plan_quantity: 10}) do |addon, result|
        construct_addon(addon, result)
        @counter += 1
      end
      assert_equal exec_obj.send(:construct_resync_values), cb_params
      assert_equal Account.current.subscription.agent_limit, 10
      assert_equal Account.current.subscription.total_assets_limit, 600
    end

    it 'should update agent limit & asset limit with unit price with other addon in CB if db count > cb count' do
      params = ubx_subscription_object({addons: [{id: "500_packet_v3", quantity: 1, unit_price: 100}, {id: "test_addon", quantity: 1, unit_price: 200}], plan_quantity: 5})
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "500_packet_v3", quantity: 1, unit_price: 100}], resync: true, asset_size: 500})
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return(fr_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 10}, resync: true}))
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..10))
      allow_any_instance_of(Subscription).to receive(:total_assets).and_return(200)
      ubx_subscription_id = Faker::Number.number(digits: 20)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      url = "#{::Billing::UBX_CONFIG['endpoint']}/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      @counter = 0
      cb_params = [{id: "500_packet_v3", quantity: 1, unit_price: 100}, {id: "test_addon", quantity: 1, unit_price: 200}].each_with_object({plan_quantity: 10}) do |addon, result|
        construct_addon(addon, result)
        @counter += 1
      end
      assert_equal exec_obj.send(:construct_ubx_args), cb_params
      assert_equal Account.current.subscription.agent_limit, 10
      assert_equal Account.current.subscription.total_assets_limit, 600
    end

    it 'should update agent limit & copilot limit with other addon in CB if db count > cb count' do
      params = ubx_subscription_object({addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 12, unit_price: 100}, {id: "test_addon", quantity: 1, unit_price: 200}], plan_quantity: 10})
      ubx_subscription_id = Faker::Number.number(digits: 20)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      url = "#{::Billing::UBX_CONFIG['endpoint']}/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      @counter = 0
      cb_params = [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 12, unit_price: 100}, {id: "test_addon", quantity: 1, unit_price: 200}].each_with_object({plan_quantity: 10}) do |addon, result|
        construct_addon(addon, result)
        @counter += 1
      end
      assert_equal exec_obj.send(:construct_ubx_args), cb_params
      assert_equal Account.current.subscription.agent_limit, 10
    end

    it 'should update agent limit only in CB even if db count > without addon' do
      params = ubx_subscription_object({plan_quantity: 10})
      ubx_subscription_id = Faker::Number.number(digits: 20)
      @account.features.freddy_copilot.create
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(false)
      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::AMS_USER_ACCOUNT_ENABLED).and_return(false)
      allow(BaseRedis).to receive(:get_key).with(Itil::RedisKeys::COPILOT_GA % {region: PodConfig['CURRENT_POD']}).and_return(false)
      allow(BaseRedis).to receive(:get_key).with(@account.copilot_license_key).and_return(20)
      url = "#{::Billing::UBX_CONFIG['endpoint']}/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      assert_equal exec_obj.send(:construct_ubx_args), {plan_quantity: 10}
      assert_equal Account.current.subscription.agent_limit, 10
    end

    it 'should update agent limit only in CB even if db count > without addon' do
      params = ubx_subscription_object({plan_quantity: 10})
      ubx_subscription_id = Faker::Number.number(digits: 20)
      @account.features.freddy_copilot.create
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      allow_any_instance_of(Subscription).to receive(:renewal_period).and_return(12)
      allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(false)
      allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::AMS_USER_ACCOUNT_ENABLED).and_return(false)
      allow(BaseRedis).to receive(:get_key).with(Itil::RedisKeys::COPILOT_GA % {region: PodConfig['CURRENT_POD']}).and_return(false)
      allow(BaseRedis).to receive(:get_key).with(@account.copilot_license_key).and_return(20)
      url = "#{::Billing::UBX_CONFIG['endpoint']}/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      assert_equal exec_obj.send(:construct_ubx_args), {plan_quantity: 10}
      assert_equal Account.current.subscription.agent_limit, 10
    end

    it 'should update agent limit & asset limit & fr_limit with unit price with other addon in CB if db count > cb count' do
      params = ubx_subscription_object({addons: [{id: "500_packet_v3", quantity: 1, unit_price: 100}, {id: "test_addon", quantity: 1, unit_price: 200}, {id: "fr_project", quantity: 1, unit_price: 400}], plan_quantity: 5})
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "500_packet_v3", quantity: 1, unit_price: 100}], resync: true, asset_size: 500})
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return({result: [{id: "fr_project", quantity: 10, unit_price: 400}], resync: true})
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 10}, resync: true}))
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..10))
      allow_any_instance_of(Subscription).to receive(:total_assets).and_return(200)
      ubx_subscription_id = Faker::Number.number(digits: 20)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      url = "#{::Billing::UBX_CONFIG['endpoint']}/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      @counter = 0
      cb_params = [{id: "500_packet_v3", quantity: 1, unit_price: 100}, {id: "fr_project", quantity: 10, unit_price: 400}, {id: "test_addon", quantity: 1, unit_price: 200}].each_with_object({plan_quantity: 10}) do |addon, result|
        construct_addon(addon, result)
        @counter += 1
      end
      assert_equal exec_obj.send(:construct_ubx_args), cb_params
      assert_equal Account.current.subscription.agent_limit, 10
      assert_equal Account.current.subscription.total_assets_limit, 600
      assert_equal Account.current.subscription.requester_pm_total_licenses, 10
    end

    it 'should update agent limit for sprout in CB if db count > cb count' do
      params = ubx_subscription_object({plan_quantity: 10, plan_id: 'sprout_annual'})
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return(asset_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return(fr_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 3}, resync: true}))
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..3))
      ubx_subscription_id = Faker::Number.number(digits: 20)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      url = "#{::Billing::UBX_CONFIG['endpoint']}/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      assert_equal exec_obj.send(:construct_ubx_args), {plan_quantity: 3}
      assert_equal Account.current.subscription.agent_limit, 3
    end

    it 'should update business agent license count in cb when db count is greater than cb count' do
      params = ubx_subscription_object
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return(asset_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return(fr_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to receive(:perform).and_return(esm_addon_entity_response({ result: [{ id: "business_agents", quantity: 10 }], resync: true }))
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..10))
      allow_any_instance_of(Account).to receive(:business_agent_count).and_return(5)
      ubx_subscription_id = Faker::Number.number(digits: 20)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      url = "https://int.ubx.freshworks360.io/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      @counter = 0
      sync_params = [{ id: "business_agents", quantity: 10 }].each_with_object({}) do |addon, result|
        construct_addon(addon, result)
        @counter += 1
      end
      assert_equal exec_obj.send(:construct_resync_values), sync_params
    end

    it 'should update business agent license count with unit price in cb if db count > cb count' do
      params = ubx_subscription_object
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return(asset_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return(fr_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response)
      allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to receive(:perform).and_return(esm_addon_entity_response({ result: [{ id: "business_agents", quantity: 10, unit_proce: 3900 }], resync: true }))
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..10))
      allow_any_instance_of(Account).to receive(:business_agent_count).and_return(5)
      ubx_subscription_id = Faker::Number.number(digits: 20)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      url = "#{::Billing::UBX_CONFIG['endpoint']}/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      @counter = 0
      cb_sync_params = [{ id: "business_agents", quantity: 10, unit_proce: 3900 }].each_with_object({}) do |addon, result|
        construct_addon(addon, result)
        @counter += 1
      end
      assert_equal exec_obj.send(:construct_resync_values), cb_sync_params
    end

    it 'should update agent limit sync, asset not sync, fr_sync, test addon' do # handle because of failing cases
      params = ubx_subscription_object({plan_quantity: 5, addons: [{id: "test_addon", quantity: 1, unit_price: 200}, {id: "fr_project", quantity: 1, unit_price: 400}, {id: "500_packet_v3", quantity: 1, unit_price: 200}]})
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "500_packet_v3", quantity: 1, unit_price: 200}], resync: false, asset_size: 500})
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return({result: [{id: "fr_project", quantity: 10, unit_price: 400}], resync: true})
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 10}, resync: true}))
      allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to receive(:perform).and_return(esm_addon_entity_response)
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..10))
      allow_any_instance_of(Subscription).to receive(:total_assets).and_return(200)
      ubx_subscription_id = Faker::Number.number(digits: 20)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      url = "#{::Billing::UBX_CONFIG['endpoint']}/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      @counter = 1
      sync_params = [{id: "fr_project", quantity: 10, unit_price: 400}].each_with_object({plan_quantity: 10}) do |addon, result|
        construct_addon(addon, result)
        @counter += 1
      end
      @counter = 0
      total_params = [{id: "500_packet_v3", quantity: 1, unit_price: 200}, {id: "fr_project", quantity: 10, unit_price: 400}, {id: "test_addon", quantity: 1, unit_price: 200}].each_with_object({plan_quantity: 10}) do |addon, result|
        construct_addon(addon, result)
        @counter += 1
      end
      assert_equal exec_obj.send(:construct_resync_values), sync_params
      assert_equal exec_obj.send(:construct_ubx_args), total_params
      assert_equal Account.current.subscription.agent_limit, 10
      assert_equal Account.current.subscription.total_assets_limit, 600
      assert_equal Account.current.subscription.requester_pm_total_licenses, 10
    end

    it 'should update agent limit sync, asset not sync, fr_sync, business_agents addon sync' do
      params = ubx_subscription_object({plan_quantity: 5, addons: [{id: "fr_project", quantity: 1, unit_price: 400}, {id: "500_packet_v3", quantity: 1, unit_price: 200}, {id: "business_agents", quantity: 10, unit_price: 3900}]})
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "500_packet_v3", quantity: 1, unit_price: 200}], resync: false, asset_size: 500})
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return({result: [{id: "fr_project", quantity: 10, unit_price: 400}], resync: true})
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 10}, resync: true}))
      allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to receive(:perform).and_return({ result: [{ id: "business_agents", quantity: 10, unit_price: 3900 }], resync: true })
      allow_any_instance_of(Account).to receive(:full_time_agents).and_return((1..10))
      allow_any_instance_of(Subscription).to receive(:total_assets).and_return(200)
      allow_any_instance_of(Account).to receive(:business_agent_count).and_return(5)
      ubx_subscription_id = Faker::Number.number(digits: 20)
      allow_any_instance_of(Subscription).to receive(:ubx_subscription_id).and_return(ubx_subscription_id)
      url = "#{::Billing::UBX_CONFIG['endpoint']}/subscriptions/#{ubx_subscription_id}"
      stub_request(:post, url).to_return(status: 200, body: 'success')
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(Account.current.subscription)))
      exec_obj.call
      @counter = 1
      sync_params = [{id: "fr_project", quantity: 10, unit_price: 400}, {id: "business_agents", quantity: 10, unit_price: 3900}].each_with_object({plan_quantity: 10}) do |addon, result|
        construct_addon(addon, result)
        @counter += 1
      end
      @counter = 0
      total_params = [{id: "500_packet_v3", quantity: 1, unit_price: 200}, {id: "fr_project", quantity: 10, unit_price: 400}, {id: "business_agents", quantity: 10, unit_price: 3900}].each_with_object({plan_quantity: 10}) do |addon, result|
        construct_addon(addon, result)
        @counter += 1
      end
      assert_equal exec_obj.send(:construct_resync_values), sync_params
      assert_equal exec_obj.send(:construct_ubx_args), total_params
    end
  end

  describe '#addons_by_ids' do
    it 'indexes addons by normalized ids' do
      params = { subscription: { addons: [] } }
      addons = [
        { id: 'fsitim_pro_usd_monthly', quantity: 2 },
        { id: 'freddy_copilot_freshservice_usd_monthly', quantity: 3 },
        { id: 'plain_addon', quantity: 5 }
      ]
      exec_obj = described_class.new(params: params)
      allow(exec_obj).to receive(:construct_addons).and_return(addons)

      expect(exec_obj.send(:addons_by_ids)).to eq(
        'freddy_copilot' => {:id => "freddy_copilot_freshservice_usd_monthly", :quantity => 3},
        'freshservice_it_infra_mgmt_pro' => {:id => "fsitim_pro_usd_monthly", :quantity => 2},
        'plain_addon' => {:id => "plain_addon", :quantity => 5}
      )
    end

    it 'returns empty hash when no addons' do
      exec_obj = described_class.new(params: { subscription: { addons: [] } })
      allow(exec_obj).to receive(:construct_addons).and_return(nil)

      expect(exec_obj.send(:addons_by_ids)).to eq({})
    end
  end

  context 'when old_subscription parameter is present' do

    before do
      allow_any_instance_of(Billing::Handler::Entities::Asset).to receive(:perform).and_return({result: [{id: "500_packet_v3", quantity: 1, unit_price: 200}], resync: false, asset_size: 500})
      allow_any_instance_of(Billing::Handler::Entities::FrProject).to receive(:perform).and_return({result: [{id: "fr_project", quantity: 10, unit_price: 400}], resync: true})
      allow_any_instance_of(Billing::Handler::Entities::AgentQuantity).to receive(:perform).and_return(agent_entity_response.merge({result: {agent_limit: 10}, resync: true}))
      allow_any_instance_of(Billing::Handler::Entities::BusinessAgent).to receive(:perform).and_return({ result: [{ id: "business_agents", quantity: 10, unit_price: 3900 }], resync: true })
      allow_any_instance_of(Billing::Handler::Entities::Sandbox).to receive(:perform).and_return({ result: [], resync: false })
    end

    it 'should pass old_subscription object to asset handler entity' do
      params = ubx_subscription_object({plan_quantity: 10, plan_id: 'sprout_annual'})
      old_subscription = Subscription.new(state: 'trial')
      expect(Billing::Handler::Entities::Asset).to receive(:new).with(params: params[:subscription], existing_addons: [], options: { old_subscription: be_an_instance_of(Subscription) }).at_least(:once)
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(old_subscription)))
      exec_obj.call
    end

    it 'should load the old_subscription object' do
      params = ubx_subscription_object({plan_quantity: 10, plan_id: 'sprout_annual'})
      old_subscription = Subscription.new(state: 'trial')
      allow_any_instance_of(Billing::Handler::Entities::Executor).to receive(:load_old_subscription).and_return(old_subscription)
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(old_subscription)))
      exec_obj.call
    end

    it 'should not pass old_subscription object to other entity handlers' do
      params = ubx_subscription_object({ plan_quantity: 10, plan_id: 'sprout_annual' })
      old_subscription = Subscription.new(state: 'trial')
      expect(Billing::Handler::Entities::FrProject).to receive(:new).with(params: params[:subscription], existing_addons: [], options: {}).at_least(:once)
      exec_obj = Billing::Handler::Entities::Executor.new(params: params.merge(old_subscription: Psych.dump(old_subscription)))
      exec_obj.call
    end

  end

end
