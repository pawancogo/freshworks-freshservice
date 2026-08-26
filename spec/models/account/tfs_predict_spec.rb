# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Account, type: :model do
  describe '#tfs_predict?' do
    let(:account) { Account.new }
    let(:predict_key) { Redis::RedisKeys::EX_COPILOT_TFS_PREDICT % { region: PodConfig['CURRENT_POD'] } }
    let(:unification_key) { Redis::RedisKeys::EX_COPILOT_TFS_UNIFICATION % { region: PodConfig['CURRENT_POD'] } }

    before do
      allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('us-east-1')
    end

    it 'returns true when predict Redis key is present and tfs_unification? is true' do
      allow(BaseRedis).to receive(:get_key).with(predict_key).and_return('1')
      allow(BaseRedis).to receive(:get_key).with(unification_key).and_return('1')

      expect(account.tfs_predict?).to be(true)
    end

    it 'returns false when predict Redis key is not present' do
      allow(BaseRedis).to receive(:get_key).with(predict_key).and_return(nil)
      allow(BaseRedis).to receive(:get_key).with(unification_key).and_return('1')

      expect(account.tfs_predict?).to be(false)
    end

    it 'returns false when predict Redis key is present but tfs_unification? is false' do
      allow(BaseRedis).to receive(:get_key).with(predict_key).and_return('1')
      allow(BaseRedis).to receive(:get_key).with(unification_key).and_return(nil)

      expect(account.tfs_predict?).to be(false)
    end

    it 'returns false when tfs_unification? is false even if predict key is absent' do
      allow(BaseRedis).to receive(:get_key).with(predict_key).and_return(nil)
      allow(BaseRedis).to receive(:get_key).with(unification_key).and_return(nil)

      expect(account.tfs_unification?).to be(false)
      expect(account.tfs_predict?).to be(false)
    end
  end
end
