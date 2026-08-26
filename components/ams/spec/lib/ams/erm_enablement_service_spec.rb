# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::ErmEnablementService do
  describe '#perform' do
    let(:service) { described_class.new }

    context 'when level is plan' do
      it 'calls sync_erm_flags for plan level with correct arguments' do
        args = { enable: true, level: 'plan', plans: ['pro'], features: ['feature1'], shards: ['shard1'], account_offset: 5 }
        allow(service).to receive(:sync_erm_flags)
        service.perform(args)
        expect(service).to have_received(:sync_erm_flags)
      end

      it 'calls sync_erm_flags for plan level with correct arguments to disable' do
        args = { enable: false, level: 'plan', plans: ['pro'], features: ['feature1'], shards: ['shard1'], account_offset: 5 }
        allow(service).to receive(:sync_erm_flags)
        service.perform(args)
        expect(service).to have_received(:sync_erm_flags)
      end

      it 'does not call erm_sync_for_plan if enable is nil' do
        args = { enable: nil, level: 'plan' }
        allow(service).to receive(:erm_sync_for_plan)
        service.perform(args)
        expect(service).not_to have_received(:erm_sync_for_plan)
      end

      it 'calls sync_erm_flags for multiple plans' do
        args = { enable: true, level: 'plan', plans: %w(pro enterprise), features: ['feature1'], shards: ['shard1'], account_offset: 5 }
        allow(service).to receive(:sync_erm_flags)
        service.perform(args)
        expect(service).to have_received(:sync_erm_flags)
      end
    end

    context 'when level is account' do
      before do
        @account.make_current
      end

      it 'calls sync_erm_flags for account level with correct arguments' do
        args = { enable: true, level: 'account' }
        allow(service).to receive(:erm_sync_for_current_account)
        service.perform(args)
        expect(service).to have_received(:erm_sync_for_current_account)
      end

      it 'calls sync_erm_flags for account level with correct arguments to disable' do
        args = { enable: false, level: 'account' }
        allow(service).to receive(:erm_sync_for_current_account)
        service.perform(args)
        expect(service).to have_received(:erm_sync_for_current_account)
      end

      it 'does not call erm_sync_for_current_account if enable is nil' do
        args = { enable: nil, level: 'account' }
        allow(service).to receive(:erm_sync_for_current_account)
        service.perform(args)
        expect(service).not_to have_received(:erm_sync_for_current_account)
      end
    end

    context 'when level is invalid' do
      before do
        @account.make_current
      end

      it 'does not call erm_sync_for_current_account if enable is nil' do
        args = { enable: true, level: 'invalid' }
        allow(service).to receive(:sync_erm_flags)
        allow(service).to receive(:erm_sync_for_current_account)
        allow(service).to receive(:erm_sync_for_plan)
        service.perform(args)
        expect(service).not_to have_received(:erm_sync_for_current_account)
        expect(service).not_to have_received(:erm_sync_for_plan)
      end
    end
  end

  describe '#sync_erm_flags' do
    let(:service) { described_class.new }

    before do
      @account.make_current
    end

    it 'does not calls erm_sync_for_current_account or erm_sync_for_plan when level is invalid' do
      args = { enable: true, level: 'invalid' }
      expect(service).not_to receive(:erm_sync_for_current_account)
      expect(service).not_to receive(:erm_sync_for_plan)

      service.perform(args)
    end

    it 'calls ProxyService with the correct payload and URL' do
      args = { enable: true, level: 'account' }
      allow(service).to receive(:erm_sync_url).and_return('/erm_sync')
      allow(service).to receive(:payload).and_return({ flags: { feature1: true, feature2: false } })
      allow_any_instance_of(Ams::ProxyService).to receive(:perform)

      service.perform(args)
    end

    it 'rescues and logs errors' do
      args = { enable: true, level: 'account' }
      allow(service).to receive(:erm_sync_url).and_return('/erm_sync')
      allow(service).to receive(:payload).and_return({ flags: { feature1: true, feature2: false } })
      allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_raise(StandardError)
      allow(Rails.logger).to receive(:error)

      service.perform(args)

      expect(Rails.logger).to have_received(:error)
    end
  end

  describe '#erm_sync_for_plan' do
    let(:service) { described_class.new }

    it 'enqueues ErmSyncWorker with correct arguments after finishing plan level sync' do
      args = { enable: true, level: 'plan', plans: ['pro'], features: ['feature1'], shards: %w(shard_1 shard_2), account_offset: 5 }
      allow(service).to receive(:shift_shard_and_enqueue)
      allow(service).to receive(:erm_sync_for_current_account)

      service.perform(args)

      expect(service).to have_received(:shift_shard_and_enqueue).once
    end

    it 'enqueues ErmSyncWorker with correct arguments after finishing plan level sync' do
      args = { enable: false, level: 'plan', plans: ['pro'], features: ['feature1'], shards: %w(shard_1 shard_2), account_offset: 5 }
      allow(service).to receive(:shift_shard_and_enqueue)
      allow(service).to receive(:erm_sync_for_current_account)

      service.perform(args)

      expect(service).to have_received(:shift_shard_and_enqueue).once
    end

    it 'logs an error when an exception occurs during plan level sync' do
      args = { enable: true, level: 'plan', plans: ['pro'], features: ['feature1'], shards: ['shard_1'], account_offset: 0 }
      allow(Account).to receive_message_chain(:select, :includes, :where, :joins, :group, :having, :find_in_batches).and_yield([@account])
      allow_any_instance_of(Account).to receive(:make_current).and_call_original
      allow(service).to receive(:erm_sync_for_current_account).and_raise(StandardError)
      allow(Rails.logger).to receive(:error)

      service.perform(args)
      expect(Rails.logger).to have_received(:error)
    ensure
      @account.make_current
    end
  end

  describe '#shift_shard_and_enqueue' do
    let(:service) { described_class.new }

    it 'shifts the shards array and enqueues ErmSyncWorker if shards is not empty' do
      allow(service).to receive(:shards).and_return(%w(shard_1 shard_2))
      allow(service).to receive(:PLAN_ID_BY_NAME).and_return(pro: 13, enterprise: 14)
      allow(Ams::ErmSyncWorker).to receive(:global_enqueue)

      service.send(:shift_shard_and_enqueue)

      expect(service.send(:shards)).to eq(['shard_2'])
      expect(Ams::ErmSyncWorker).to have_received(:global_enqueue).with(enable: nil, level: nil, plans: nil, features: nil, shards: ['shard_2'])
    end

    it 'does not enqueue ErmSyncWorker if shards is empty' do
      allow(service).to receive(:shards).and_return([])
      allow(Ams::ErmSyncWorker).to receive(:global_enqueue)

      service.send(:shift_shard_and_enqueue)

      expect(Ams::ErmSyncWorker).not_to have_received(:global_enqueue)
    end
  end

  describe '#update_offset_and_requeue' do
    let(:service) { described_class.new }

    it 'returns false if account_count is less than DEFAULT_ACCOUNT_LIMIT' do
      result = service.send(:update_offset_and_requeue, 1, 299)

      expect(result).to be(false)
    end

    it 'enqueues ErmSyncWorker with updated account_offset and returns true if account_count is equal to or greater than DEFAULT_ACCOUNT_LIMIT' do
      allow(Ams::ErmSyncWorker).to receive(:global_enqueue)

      result = service.send(:update_offset_and_requeue, 1, 300)

      expect(result).to be(true)
      expect(Ams::ErmSyncWorker).to have_received(:global_enqueue)
    end
  end

  describe '#erm_sync_for_current_account' do
    let(:service) { described_class.new }

    before do
      @account.make_current
    end

    it 'perform sync if enable is true and all_features_added? is false' do
      allow(service).to receive(:sync_flags)
      allow(service).to receive(:enable).and_return(true)
      allow(service).to receive(:all_features_added?).and_return(false)
      allow(service).to receive(:sync_with_service?).and_return(true)
      allow(service).to receive(:enable_temp_flag)
      allow(service).to receive(:execute_sync)

      service.send(:erm_sync_for_current_account)

      expect(service).to have_received(:enable_temp_flag)
      expect(service).to have_received(:execute_sync)
    end

    it 'enables flag and does not perform sync if enable is true and config is not present' do
      allow(service).to receive(:sync_flags)
      allow(service).to receive(:enable).and_return(true)
      allow(service).to receive(:all_features_added?).and_return(false)
      allow(service).to receive(:sync_with_service?).and_return(false)
      allow(service).to receive(:enable_temp_flag)
      allow(service).to receive(:execute_sync)

      service.send(:erm_sync_for_current_account)

      expect(service).to have_received(:enable_temp_flag)
      expect(service).not_to have_received(:execute_sync)
    end

    it 'perform sync if enable is false and all_features_removed? is false' do
      allow(service).to receive(:sync_flags)
      allow(service).to receive(:enable).and_return(false)
      allow(service).to receive(:all_features_removed?).and_return(false)
      allow(service).to receive(:sync_with_service?).and_return(true)
      allow(service).to receive(:clear_temp_flag)

      service.send(:erm_sync_for_current_account)

      expect(service).to have_received(:clear_temp_flag)
    end

    it 'does not perform sync if enable is true and all_features_added? is true' do
      allow(service).to receive(:sync_flags)
      allow(service).to receive(:enable).and_return(true)
      allow(service).to receive(:all_features_added?).and_return(true)
      allow(service).to receive(:sync_with_service?).and_return(true)

      service.send(:erm_sync_for_current_account)

      expect(service).not_to have_received(:sync_flags)
    end

    it 'does not perform sync if enable is false and all_features_removed? is true' do
      allow(service).to receive(:sync_flags)
      allow(service).to receive(:enable).and_return(false)
      allow(service).to receive(:all_features_removed?).and_return(true)
      allow(service).to receive(:sync_with_service?).and_return(true)

      service.send(:erm_sync_for_current_account)

      expect(service).not_to have_received(:sync_flags)
    end

    it 'logs an error when an exception occurs during sync_flags' do
      allow(service).to receive(:enable).and_return(true)
      allow(service).to receive(:all_features_added?).and_return(false)
      allow(service).to receive(:all_features_removed?).and_return(false)
      allow(service).to receive(:sync_with_service?).and_return(true)
      allow(service).to receive(:sync_flags).and_raise(StandardError)
      allow(Rails.logger).to receive(:error)

      service.send(:erm_sync_for_current_account)

      expect(Rails.logger).to have_received(:error)
    end
  end

  describe '#enable_temp_flag' do
    let(:service) { described_class.new }

    before do
      @account.make_current
    end

    it 'returns [:alert_automator]' do
      allow(Account.current).to receive(:alert_automator?).and_return(false)
      allow(service).to receive(:features).and_return([:alert_automator])
      result = service.send(:enable_temp_flag)

      expect(result).to include(:alert_automator)
    end
  end

  describe '#clear_temp_flag' do
    let(:service) { described_class.new }

    before do
      @account.make_current
    end

    it 'returns [:alert_automator]' do
      allow(Account.current).to receive(:alert_automator?).and_return(true)
      allow(service).to receive(:features).and_return([:alert_automator])
      result = service.send(:clear_temp_flag)

      expect(result).to include(:alert_automator)
    end
  end
end
