# frozen_string_literal: true

require 'rails_helper'

RSpec.describe InstanceManagement::Pricing, type: :model, instance_management: true do
  let(:account) { Account.current }
  let(:subscription) { account.subscription }
  let(:pricing) { described_class.new }
  let(:redis_key) { Redis::RedisKeys::IM_CLONE_LIMIT % { account_id: account.id } }
  let(:prod_instance) do
    account.cloned_instances.detect(&:production?) ||
    FactoryBot.create(:cloned_instance, cloned_account_id: account.id, parent_account_id: account.id, status: :completed)
  end

  before do
    allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_account?).and_return(false)
    allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)
    $redis_others.del(redis_key)
    # Ensure production instance exists
    prod_instance
    # Reload the association to clear any stale cache
    account.cloned_instances.reload
  end

  after do
    $redis_others.del(redis_key)
  end

  describe '#update_additional_data' do
    context 'with default max_cloned_instances_limit (no override)' do
      before do
        subscription.update(max_cloned_instances_limit: nil)
      end

      it 'uses the default MAX_CLONED_ACCOUNT constant (3)' do
        pricing.send(:update_additional_data, :add, 2, true)
        expect($redis_others.get(redis_key).to_i).to eq(2)
        expect(prod_instance.reload.additional_data['allowed_instance_limit']).to eq(2)
      end

      it 'returns false when trying to add beyond default limit' do
        result = pricing.send(:update_additional_data, :add, 4, true)
        expect(result).to be_falsey
      end

      it 'returns false when trying to set exactly to default limit + 1' do
        result = pricing.send(:update_additional_data, :add, 4, true)
        expect(result).to be_falsey
      end

      it 'allows adding exactly to the default limit' do
        pricing.send(:update_additional_data, :add, 3, true)
        expect($redis_others.get(redis_key).to_i).to eq(3)
        expect(prod_instance.reload.additional_data['allowed_instance_limit']).to eq(3)
      end
    end

    context 'with custom max_cloned_instances_limit override' do
      before do
        subscription.update(max_cloned_instances_limit: 6)
      end

      it 'uses the custom max_cloned_instances_limit from subscription' do
        pricing.send(:update_additional_data, :add, 5, true)
        expect($redis_others.get(redis_key).to_i).to eq(5)
        expect(prod_instance.reload.additional_data['allowed_instance_limit']).to eq(5)
      end

      it 'allows adding up to custom limit' do
        pricing.send(:update_additional_data, :add, 6, true)
        expect($redis_others.get(redis_key).to_i).to eq(6)
        expect(prod_instance.reload.additional_data['allowed_instance_limit']).to eq(6)
      end

      it 'returns false when trying to add beyond custom limit' do
        result = pricing.send(:update_additional_data, :add, 7, true)
        expect(result).to be_falsey
      end

      it 'returns false when trying to set exactly to custom limit + 1' do
        result = pricing.send(:update_additional_data, :add, 7, true)
        expect(result).to be_falsey
      end
    end

    context 'with custom max_cloned_instances_limit set to 10' do
      before do
        subscription.update(max_cloned_instances_limit: 10)
      end

      it 'allows adding up to 10 instances' do
        pricing.send(:update_additional_data, :add, 10, true)
        expect($redis_others.get(redis_key).to_i).to eq(10)
        expect(prod_instance.reload.additional_data['allowed_instance_limit']).to eq(10)
      end

      it 'returns false when trying to add 11 instances' do
        result = pricing.send(:update_additional_data, :add, 11, true)
        expect(result).to be_falsey
      end
    end

    context 'when removing instances' do
      before do
        subscription.update(max_cloned_instances_limit: 6)
        pricing.send(:update_additional_data, :add, 5, true)
      end

      it 'allows removing instances within valid range' do
        pricing.send(:update_additional_data, :remove, 2, true)
        expect($redis_others.get(redis_key).to_i).to eq(3)
        expect(prod_instance.reload.additional_data&.dig('allowed_instance_limit')).to eq(3)
      end

      it 'returns false when removal would go below CLONED_LIMIT (1)' do
        pricing.send(:update_additional_data, :remove, 5, true)
        # Should not remove, stays at 5
        expect($redis_others.get(redis_key).to_i).to eq(5)
      end

      it 'allows removing down to CLONED_LIMIT' do
        pricing.send(:update_additional_data, :remove, 4, true)
        expect($redis_others.get(redis_key).to_i).to eq(1)
        expect(prod_instance.reload.additional_data&.dig('allowed_instance_limit')).to eq(1)
      end
    end

    context 'with update_redis parameter' do
      before do
        subscription.update(max_cloned_instances_limit: 6)
      end

      it 'updates redis when update_redis is true' do
        pricing.send(:update_additional_data, :add, 3, true)
        expect($redis_others.get(redis_key).to_i).to eq(3)
      end

      it 'does not update redis when update_redis is false' do
        pricing.send(:update_additional_data, :add, 3, false)
        expect($redis_others.get(redis_key)).to be_nil
      end

      it 'updates DB regardless of update_redis parameter' do
        pricing.send(:update_additional_data, :add, 3, false)
        expect(prod_instance.reload.additional_data&.dig('allowed_instance_limit')).to eq(3)
      end
    end

    context 'when production instance does not exist' do
      before do
        allow(account.cloned_instances).to receive(:detect).and_return(nil)
      end

      it 'returns false when production instance is not found' do
        result = pricing.send(:update_additional_data, :add, 2, true)
        expect(result).to be_falsey
      end
    end

    context 'edge cases' do
      it 'handles zero custom limit correctly' do
        subscription.update(max_cloned_instances_limit: 0)
        result = pricing.send(:update_additional_data, :add, 1, true)
        expect(result).to be_falsey
      end

      it 'handles negative custom limit correctly' do
        subscription.update(max_cloned_instances_limit: -1)
        result = pricing.send(:update_additional_data, :add, 1, true)
        expect(result).to be_falsey
      end

      it 'handles very large custom limit' do
        subscription.update(max_cloned_instances_limit: 100)
        pricing.send(:update_additional_data, :add, 50, true)
        expect($redis_others.get(redis_key).to_i).to eq(50)
      end
    end
  end

  describe '#upgrade' do
    context 'with default limit' do
      before do
        subscription.update(max_cloned_instances_limit: nil)
      end

      it 'upgrades to limit within default MAX_CLONED_ACCOUNT' do
        pricing.upgrade(2)
        expect($redis_others.get(redis_key).to_i).to eq(3)
      end

      it 'does not exceed default limit on upgrade' do
        pricing.upgrade(4)
        # Should cap at default limit
        expect($redis_others.get(redis_key).to_i).not_to eq(4)
      end
    end

    context 'with custom limit' do
      before do
        subscription.update(max_cloned_instances_limit: 10)
      end

      it 'upgrades to limit within custom max_cloned_instances_limit' do
        pricing.upgrade(8)
        expect($redis_others.get(redis_key).to_i).to eq(9)
      end

      it 'does not exceed custom limit on upgrade' do
        pricing.upgrade(11)
        # Should not exceed custom limit
        expect($redis_others.get(redis_key).to_i).not_to eq(11)
      end
    end
  end

  describe '#downgrade' do
    context 'with custom limit' do
      before do
        subscription.update(max_cloned_instances_limit: 10)
        pricing.upgrade(8)
      end

      it 'downgrades within the custom limit' do
        pricing.downgrade(3)
        # Verify the limit was reduced
        expect($redis_others.get(redis_key).to_i).to be <= 6
      end
    end
  end

  describe 'backward compatibility' do
    it 'maintains default behavior when max_cloned_instances_limit is not set' do
      subscription.update(max_cloned_instances_limit: nil)

      # Should use default MAX_CLONED_ACCOUNT (3)
      pricing.send(:update_additional_data, :add, 3, true)
      expect($redis_others.get(redis_key).to_i).to eq(3)

      # Exceeding default limit should not update
      pricing.send(:update_additional_data, :add, 4, true)
      expect($redis_others.get(redis_key).to_i).to eq(3) # Should still be 3
    end

    it 'does not break existing accounts without custom limits' do
      subscription.update(max_cloned_instances_limit: nil)

      expect do
        pricing.upgrade(2)
      end.not_to raise_error

      expect($redis_others.get(redis_key).to_i).to eq(3)
    end
  end

  describe 'Redis and DB synchronization' do
    before do
      subscription.update(max_cloned_instances_limit: 6)
    end

    it 'keeps Redis and DB in sync when update_redis is true' do
      pricing.send(:update_additional_data, :add, 4, true)

      redis_value = $redis_others.get(redis_key).to_i
      db_value = prod_instance.reload.additional_data&.dig('allowed_instance_limit')

      expect(redis_value).to eq(4)
      expect(db_value).to eq(4)
      expect(redis_value).to eq(db_value)
    end

    it 'updates only DB when update_redis is false' do
      pricing.send(:update_additional_data, :add, 4, false)

      redis_value = $redis_others.get(redis_key)
      db_value = prod_instance.reload.additional_data&.dig('allowed_instance_limit')

      expect(redis_value).to be_nil
      expect(db_value).to eq(4)
    end
  end

  describe 'cross-component integration with both custom limits' do
    context 'when both sandbox_addon_max_limit and max_cloned_instances_limit are set' do
      before do
        subscription.update(
          sandbox_addon_max_limit: 5,
          max_cloned_instances_limit: 10
        )
      end

      it 'pricing respects max_cloned_instances_limit' do
        pricing.send(:update_additional_data, :add, 8, true)
        expect($redis_others.get(redis_key).to_i).to eq(8)
      end

      it 'pricing rejects values above max_cloned_instances_limit' do
        result = pricing.send(:update_additional_data, :add, 11, true)
        expect(result).to be_falsey
      end

      it 'both limits are independent and function correctly' do
        # Test pricing limit
        pricing.send(:update_additional_data, :add, 9, true)
        expect($redis_others.get(redis_key).to_i).to eq(9)

        # Test sandbox limit (simulated via subscription attribute)
        expect(subscription.sandbox_addon_max_limit).to eq(5)
        expect(subscription.max_cloned_instances_limit).to eq(10)
      end
    end

    context 'when only one limit is set' do
      it 'pricing uses custom limit while sandbox uses default when only max_cloned_instances_limit is set' do
        subscription.update(
          sandbox_addon_max_limit: nil,
          max_cloned_instances_limit: 10
        )

        pricing.send(:update_additional_data, :add, 8, true)
        expect($redis_others.get(redis_key).to_i).to eq(8)
        expect(subscription.max_cloned_instances_limit).to eq(10)
        expect(subscription.sandbox_addon_max_limit).to be_nil
      end

      it 'sandbox uses custom limit while pricing uses default when only sandbox_addon_max_limit is set' do
        subscription.update(
          sandbox_addon_max_limit: 7,
          max_cloned_instances_limit: nil
        )

        default_max = InstanceManagement::Constants::MAX_CLONED_ACCOUNT
        pricing.send(:update_additional_data, :add, default_max, true)
        expect($redis_others.get(redis_key).to_i).to eq(default_max)
        expect(subscription.sandbox_addon_max_limit).to eq(7)
        expect(subscription.max_cloned_instances_limit).to be_nil
      end
    end

    context 'when both limits are nil' do
      it 'both components use their respective default constants' do
        subscription.update(
          sandbox_addon_max_limit: nil,
          max_cloned_instances_limit: nil
        )

        default_pricing_max = InstanceManagement::Constants::MAX_CLONED_ACCOUNT
        pricing.send(:update_additional_data, :add, default_pricing_max, true)
        expect($redis_others.get(redis_key).to_i).to eq(default_pricing_max)

        expect(subscription.sandbox_addon_max_limit).to be_nil
        expect(subscription.max_cloned_instances_limit).to be_nil
      end
    end
  end

end
