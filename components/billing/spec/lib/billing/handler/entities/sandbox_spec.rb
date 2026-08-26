# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Billing::Handler::Entities::Sandbox do

  context 'Feature not present' do
    it 'Should return empty values if the subscription is non sandbox plan' do
      params = ubx_subscription_object[:subscription]
      params[:plan_id] = 'pro_monthly'
      response = Billing::Handler::Entities::Sandbox.new(params: params).perform
      assert_equal response, sandbox_entity_response
    end
  end

  context 'Without Addon in CB' do

    it 'Should return empty result and resync false if cb sandbox monthly addon is 0' do
      allow_any_instance_of(Billing::Handler::Entities::Sandbox).to receive(:sandbox_addon).and_return(nil)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::Sandbox.new(params: params).perform
      assert_equal response, sandbox_entity_response.merge({result: [], resync: false})
    end

    it 'Should return empty result and resync false if cb sandbox yearly addon is 0' do
      allow_any_instance_of(Billing::Handler::Entities::Sandbox).to receive(:sandbox_addon).and_return(nil)
      allow_any_instance_of(Subscription).to receive(:renewal_period).and_return(12)
      params = ubx_subscription_object[:subscription]
      response = Billing::Handler::Entities::Sandbox.new(params: params).perform
      assert_equal response, sandbox_entity_response.merge({result: [], resync: false})
    end
  end

  context 'With Addon in CB' do
    it 'Should return configured addon if db count < subscribed count' do
      addon = {id: "freshservice_sandbox_usd_monthly", quantity: 1, unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, sandbox_entity_response.merge({result: [addon]})
    end

    it 'Should return sandbox with yearly pack unit price if the subscription' do
      addon = {id: "freshservice_sandbox_usd_yearly", quantity: 2,  unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_yearly", quantity: 2, unit_price: 200}], resync: false})
    end

    it 'Should return sandbox_pack without unit price if the subscription' do
      addon = {id: "freshservice_sandbox_usd_monthly", quantity: 2}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: 2}], resync: false})
    end

    it 'resync needed for having more sandbox addon limit' do
      addon = {id: "freshservice_sandbox_usd_monthly", quantity: 3,  unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: 2, unit_price: 200}], resync: true})
    end

    it 'should not resync sandbox addon if account in trial and addon quantity < 3' do
      @account.subscription.state = 'trial'
      @account.subscription.save!
      addon = {id: "freshservice_sandbox_usd_monthly", quantity: 1, unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]
      response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: 1, unit_price: 200}], resync: false})
    end
  end

  context 'sandbox_addon_max_limit method' do
    context 'when subscription.sandbox_addon_max_limit is set' do
      it 'returns the custom limit from subscription' do
        @account.subscription.update(sandbox_addon_max_limit: 5)
        addon = {id: "freshservice_sandbox_usd_monthly", quantity: 3, unit_price: 200}
        params = ubx_subscription_object({addons: [addon]})[:subscription]

        sandbox_handler = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup)
        expect(sandbox_handler.send(:sandbox_addon_max_limit)).to eq(5)
      end

      it 'uses custom limit in check_mismatch when addon quantity is within custom limit' do
        @account.subscription.update(sandbox_addon_max_limit: 5)
        addon = {id: "freshservice_sandbox_usd_monthly", quantity: 4, unit_price: 200}
        params = ubx_subscription_object({addons: [addon]})[:subscription]

        response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
        assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: 4, unit_price: 200}], resync: false})
      end

      it 'uses custom limit in check_mismatch when addon quantity exceeds custom limit' do
        @account.subscription.update(sandbox_addon_max_limit: 3)
        addon = {id: "freshservice_sandbox_usd_monthly", quantity: 5, unit_price: 200}
        params = ubx_subscription_object({addons: [addon]})[:subscription]

        response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
        assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: 3, unit_price: 200}], resync: true})
      end

    end

    context 'when subscription.sandbox_addon_max_limit is nil' do
      it 'falls back to SANDBOX_ADDON_MAX_LIMIT constant' do
        @account.subscription.update(sandbox_addon_max_limit: nil)
        addon = {id: "freshservice_sandbox_usd_monthly", quantity: 1, unit_price: 200}
        params = ubx_subscription_object({addons: [addon]})[:subscription]

        sandbox_handler = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup)
        expect(sandbox_handler.send(:sandbox_addon_max_limit)).to eq(Billing::Handler::Entities::Sandbox::SANDBOX_ADDON_MAX_LIMIT)
      end

      it 'uses default constant when addon quantity exceeds default limit' do
        @account.subscription.update(sandbox_addon_max_limit: nil)
        addon = {id: "freshservice_sandbox_usd_monthly", quantity: 3, unit_price: 200}
        params = ubx_subscription_object({addons: [addon]})[:subscription]

        response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
        expected_limit = Billing::Handler::Entities::Sandbox::SANDBOX_ADDON_MAX_LIMIT
        assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: expected_limit, unit_price: 200}], resync: true})
      end

    end

    context 'when subscription.sandbox_addon_max_limit is zero' do
      it 'returns zero and triggers resync for any non-zero quantity' do
        @account.subscription.update(sandbox_addon_max_limit: 0)
        addon = {id: "freshservice_sandbox_usd_monthly", quantity: 1, unit_price: 200}
        params = ubx_subscription_object({addons: [addon]})[:subscription]

        response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
        assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: 0, unit_price: 200}], resync: true})
      end
    end

    context 'when subscription.sandbox_addon_max_limit has very high value' do
      it 'allows addon quantities up to the custom high limit' do
        @account.subscription.update(sandbox_addon_max_limit: 100)
        addon = {id: "freshservice_sandbox_usd_monthly", quantity: 50, unit_price: 200}
        params = ubx_subscription_object({addons: [addon]})[:subscription]

        response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
        assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: 50, unit_price: 200}], resync: false})
      end

      it 'caps addon quantity at custom high limit when exceeded' do
        @account.subscription.update(sandbox_addon_max_limit: 100)
        addon = {id: "freshservice_sandbox_usd_monthly", quantity: 150, unit_price: 200}
        params = ubx_subscription_object({addons: [addon]})[:subscription]

        response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
        assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: 100, unit_price: 200}], resync: true})
      end
    end
  end

  context 'check_mismatch with dynamic limit' do
    it 'handles exact match at custom limit boundary without resync' do
      @account.subscription.update(sandbox_addon_max_limit: 5)
      addon = {id: "freshservice_sandbox_usd_monthly", quantity: 5, unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]

      response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: 5, unit_price: 200}], resync: false})
    end

    it 'triggers resync when exceeding custom limit by one' do
      @account.subscription.update(sandbox_addon_max_limit: 5)
      addon = {id: "freshservice_sandbox_usd_monthly", quantity: 6, unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]

      response = Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
      assert_equal response, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: 5, unit_price: 200}], resync: true})
    end
  end

  context 'backward compatibility' do
    it 'maintains existing behavior when sandbox_addon_max_limit is not set' do
      @account.subscription.update(sandbox_addon_max_limit: nil)

      # Test with addon within default limit
      addon1 = {id: "freshservice_sandbox_usd_monthly", quantity: 2, unit_price: 200}
      params1 = ubx_subscription_object({addons: [addon1]})[:subscription]
      response1 = Billing::Handler::Entities::Sandbox.new(params: params1, existing_addons: [addon1].deep_dup).perform
      assert_equal response1, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: 2, unit_price: 200}], resync: false})

      # Test with addon exceeding default limit
      addon2 = {id: "freshservice_sandbox_usd_monthly", quantity: 3, unit_price: 200}
      params2 = ubx_subscription_object({addons: [addon2]})[:subscription]
      response2 = Billing::Handler::Entities::Sandbox.new(params: params2, existing_addons: [addon2].deep_dup).perform
      default_limit = Billing::Handler::Entities::Sandbox::SANDBOX_ADDON_MAX_LIMIT
      assert_equal response2, sandbox_entity_response.merge({result: [{id: "freshservice_sandbox_usd_monthly", quantity: default_limit, unit_price: 200}], resync: true})
    end

    it 'does not break for existing accounts without the new attribute' do
      # Ensure the attribute is nil (simulating old accounts)
      @account.subscription.update(sandbox_addon_max_limit: nil)

      addon = {id: "freshservice_sandbox_usd_monthly", quantity: 1, unit_price: 200}
      params = ubx_subscription_object({addons: [addon]})[:subscription]

      expect do
        Billing::Handler::Entities::Sandbox.new(params: params, existing_addons: [addon].deep_dup).perform
      end.not_to raise_error
    end
  end

  context 'sandbox' do
    it 'should return addon quantity if sandbox is present' do
      subscription_changes = {addons: [{id: "freshservice_sandbox_usd_monthly", quantity: 2, unit_price: 200}, {id: "freddy_copilot_freshservice_usd_monthly", quantity: 10, unit_price: 200}]}
      expect(described_class.sandbox(subscription_changes)).to eq(2)
    end

    it 'should return addon quantity if sandbox is present without price value' do
      subscription_changes = {addons: [{id: "freshservice_sandbox_usd_monthly", quantity: 2}, {id: "freddy_copilot_freshservice_usd_monthly", quantity: 10, unit_price: 200}]}
      expect(described_class.sandbox(subscription_changes)).to eq(2)
    end

    it 'should return nil if sandbox is not present' do
      subscription_changes = {addons: [{id: "freddy_copilot_freshservice_usd_monthly", quantity: 10, unit_price: 200}]}
      expect(described_class.sandbox(subscription_changes)).to eq(0)
    end
  end

  context 'downgrade' do
    it 'should return false on upgrade' do
      subscription_changes = {sandbox: 2}
      subscription = @account.subscription
      subscription.addons = [Subscription::Addon.find_by(name: "Sandbox")]
      subscription.save
      allow_any_instance_of(Subscription).to receive(:sandbox_plan?).and_return true
      expect(described_class.downgrade?(subscription_changes, subscription)).to be_falsey
    end

    it 'should return true on downgrade' do
      subscription_changes = {sandbox: 0}
      subscription = @account.subscription
      sandbox_addon = Subscription::Addon.find_by(name: "Sandbox")
      subscription.addons = [sandbox_addon]
      subscription.save
      addon = Account.current.subscription.addons.select { |addon| addon.id == sandbox_addon.id }.first
      addon = addon.subscription_addon_mappings.first
      addon.quantity = 2
      addon.save
      allow_any_instance_of(Subscription).to receive(:sandbox_plan?).and_return true
      expect(described_class.downgrade?(subscription_changes, subscription)).to be_truthy
    end

    it 'should return false on if not aplicable for plan' do
      subscription_changes = {sandbox: 2}
      subscription = @account.subscription
      subscription.addons = [Subscription::Addon.find_by(name: "Sandbox")]
      subscription.save
      allow_any_instance_of(Subscription).to receive(:sandbox_plan?).and_return false
      expect(described_class.downgrade?(subscription_changes, subscription)).to be_falsey
    end
  end
end
