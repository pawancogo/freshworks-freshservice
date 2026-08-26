# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ::FreshidConcerns::Syncable, type: :model do
  describe '#sync_extensions_fid' do
    let(:model_instance) { FactoryBot.build_stubbed(:agent) }

    before do
      allow(BaseRedis).to receive(:get_key)
                            .with(Redis::RedisKeys::AMS_USER_ACCOUNT_ENABLED)
                            .and_return(redis_value)
    end

    context "when AMS_USER_ACCOUNT_ENABLED is 'disabled'" do
      let(:redis_value) { 'disabled' }

      it 'does not call sync_extensions' do
        expect(Freshid::V2::Extensions::Factory).not_to receive(:for)
        model_instance.sync_extensions_fid
      end
    end

    context "when AMS_USER_ACCOUNT_ENABLED is not 'disabled'" do
      let(:redis_value) { 'enabled' }

      context 'when skip_fid_sync is true' do
        before do
          allow(model_instance).to receive(:skip_fid_sync).and_return(true)
        end

        it 'does not call sync_extensions' do
          expect(Freshid::V2::Extensions::Factory).not_to receive(:for)
          model_instance.sync_extensions_fid
        end
      end

      context 'when skip_fid_sync is false' do
        before do
          allow(model_instance).to receive(:skip_fid_sync).and_return(false)
        end

        it 'calls sync_extensions' do
          factory_double = double(sync_extensions: true)
          allow(Freshid::V2::Extensions::Factory).to receive(:for).and_return(factory_double)
          expect(factory_double).to receive(:sync_extensions)
          model_instance.sync_extensions_fid
        end
      end
    end
  end

  describe '#skip_fid_sync' do
    context 'when the including model does not override skip_fid_sync' do
      let(:syncable_only_model_class) do
        Class.new(ApplicationRecord) do
          self.table_name = 'agents'
          include FreshidConcerns::Syncable
        end
      end

      it 'returns false' do
        expect(syncable_only_model_class.new.skip_fid_sync).to be(false)
      end
    end
  end
end
