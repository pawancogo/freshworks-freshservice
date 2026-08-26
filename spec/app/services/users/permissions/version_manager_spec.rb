# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Users::Permissions::VersionManager, type: :service do
  describe '.increment_if_successful' do
    let(:account) { double('Account', id: 123, er_rbac_platform_integration?: true) }
    let(:response) { { status: true } }

    before do
      allow(::Account).to receive(:current).and_return(account)
      allow(described_class).to receive(:increment_version_for_account)
    end

    context 'when account is nil' do
      before do
        allow(::Account).to receive(:current).and_return(nil)
      end

      it 'does not increment version' do
        expect(described_class).not_to receive(:increment_version_for_account)
        described_class.increment_if_successful(response)
      end

      it 'skips when nil is passed explicitly and Account.current is nil' do
        expect(described_class).not_to receive(:increment_version_for_account)
        described_class.increment_if_successful(response, nil)
      end
    end

    context 'when account parameter is passed' do
      it 'uses the passed account instead of Account.current' do
        custom_account = double('Account', id: 456, er_rbac_platform_integration?: true)
        expect(described_class).to receive(:increment_version_for_account).with(456)
        described_class.increment_if_successful(response, custom_account)
      end
    end

    context 'when er_rbac_platform_integration is disabled' do
      before do
        allow(account).to receive(:er_rbac_platform_integration?).and_return(false)
      end

      it 'does not increment version' do
        expect(described_class).not_to receive(:increment_version_for_account)
        described_class.increment_if_successful(response)
      end
    end

    context 'when response is nil' do
      it 'does not increment version' do
        expect(described_class).not_to receive(:increment_version_for_account)
        described_class.increment_if_successful(nil)
      end
    end

    context 'when response is empty' do
      it 'does not increment version' do
        expect(described_class).not_to receive(:increment_version_for_account)
        described_class.increment_if_successful({})
      end
    end

    context 'when all conditions are met' do
      it 'increments version for the account' do
        expect(described_class).to receive(:increment_version_for_account).with(123)
        described_class.increment_if_successful(response)
      end
    end

    context 'when response is present and flag is enabled' do
      let(:response) { { data: 'some_data' } }

      it 'calls increment_version_for_account' do
        expect(described_class).to receive(:increment_version_for_account).with(123)
        described_class.increment_if_successful(response)
      end
    end
  end

  describe '.increment_version_for_account' do
    let(:account_id) { 123 }
    let(:redis_key) { Redis::RedisKeys::ACCOUNT_PERMISSION_ENTITIES_CACHE_VERSION % { account_id: account_id } }

    before do
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('0')
      allow(BaseRedis).to receive(:incr_key).and_return(1)
    end

    context 'when account_id is nil' do
      it 'returns early without incrementing' do
        expect(BaseRedis).not_to receive(:incr_key)
        expect(described_class.increment_version_for_account(nil)).to be_nil
      end
    end

    context 'when account_id is present' do
      it 'increments the version in Redis' do
        expect(BaseRedis).to receive(:incr_key).with(redis_key)
        described_class.increment_version_for_account(account_id)
      end

      it 'returns the new version' do
        result = described_class.increment_version_for_account(account_id)
        expect(result).to eq(1)
      end
    end

    context 'when current version is already non-zero' do
      before do
        allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('5')
        allow(BaseRedis).to receive(:incr_key).and_return(6)
      end

      it 'increments from the current Redis value' do
        expect(BaseRedis).to receive(:incr_key).with(redis_key)
        expect(described_class.increment_version_for_account(account_id)).to eq(6)
      end
    end
  end

  describe '.get_version_for_account' do
    let(:account_id) { 123 }
    let(:redis_key) { Redis::RedisKeys::ACCOUNT_PERMISSION_ENTITIES_CACHE_VERSION % { account_id: account_id } }

    context 'when account_id is nil' do
      it 'returns 0' do
        expect(described_class.get_version_for_account(nil)).to eq(0)
      end
    end

    context 'when key exists in Redis' do
      it 'returns the version as integer' do
        allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('5')
        expect(described_class.get_version_for_account(account_id)).to eq(5)
      end
    end

    context 'when key does not exist in Redis' do
      it 'returns 0' do
        allow(BaseRedis).to receive(:get_key).with(redis_key).and_return(nil)
        expect(described_class.get_version_for_account(account_id)).to eq(0)
      end
    end
  end

  describe '.update_version_for_account' do
    let(:account_id) { 123 }
    let(:redis_key) { Redis::RedisKeys::ACCOUNT_PERMISSION_ENTITIES_CACHE_VERSION % { account_id: account_id } }

    before do
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('0')
    end

    context 'when account_id is nil' do
      it 'returns early' do
        expect(BaseRedis).not_to receive(:set_key)
        described_class.update_version_for_account(nil, 5)
      end
    end

    context 'when new_version is nil' do
      it 'returns early' do
        expect(BaseRedis).not_to receive(:set_key)
        described_class.update_version_for_account(account_id, nil)
      end
    end

    context 'when new_version is negative' do
      it 'returns early' do
        expect(BaseRedis).not_to receive(:set_key)
        described_class.update_version_for_account(account_id, -1)
      end
    end

    context 'when new_version equals current_version' do
      before do
        allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('5')
      end

      it 'returns early without updating' do
        expect(BaseRedis).not_to receive(:set_key)
        described_class.update_version_for_account(account_id, 5)
      end

      it 'returns early when new_version is a string matching current' do
        expect(BaseRedis).not_to receive(:set_key)
        described_class.update_version_for_account(account_id, '5')
      end
    end

    context 'when new_version differs from current_version' do
      before do
        allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('3')
      end

      it 'sets the new version in Redis' do
        expect(BaseRedis).to receive(:set_key).with(redis_key, 5)
        described_class.update_version_for_account(account_id, 5)
      end
    end

    context 'when moving from version 0 to higher version' do
      before do
        allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('0')
      end

      it 'persists the new version' do
        expect(BaseRedis).to receive(:set_key).with(redis_key, 10)
        described_class.update_version_for_account(account_id, 10)
      end

      it 'persists when new_version is a numeric string' do
        expect(BaseRedis).to receive(:set_key).with(redis_key, '10')
        described_class.update_version_for_account(account_id, '10')
      end
    end
  end
end
