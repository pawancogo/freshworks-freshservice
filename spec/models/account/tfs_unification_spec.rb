# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Account, type: :model do
  describe '#tfs_unification?' do
    let(:account) { Account.new }
    let(:redis_key) { Redis::RedisKeys::EX_COPILOT_TFS_UNIFICATION % { region: PodConfig['CURRENT_POD'] } }

    before do
      allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('us-east-1')
    end

    it 'returns true when Redis key is present' do
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return('1')
      expect(account.tfs_unification?).to eq(true)
    end

    it 'returns false when Redis key is not present' do
      allow(BaseRedis).to receive(:get_key).with(redis_key).and_return(nil)
      expect(account.tfs_unification?).to eq(false)
    end
  end
end
