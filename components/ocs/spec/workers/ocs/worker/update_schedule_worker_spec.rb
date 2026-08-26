# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Ocs::Worker::UpdateSchedule, type: :worker do
  let(:args_remove_agent) { { schedule_id: Faker::Number.number(digits: 2), user_removed: Faker::Number.number(digits: 2), current_user_id: Faker::Number.number(digits: 2), action: :remove_agent } }
  let(:args_sync_group_name) { { schedule_id: Faker::Number.number(digits: 2), group_name: Faker::Lorem.word, current_user_id: Faker::Number.number(digits: 2), action: :sync_group_name } }

  it { is_expected.to be_processed_in :ocs_schedule_sync }
  it { is_expected.to be_retryable 1 }

  describe '#perform' do
    context 'when action is remove_agent' do
      it 'removes agent from schedule' do
        allow(Oncall::Api::Schedule).to receive(:remove_agent).and_return(true)
        expect(Oncall::Api::Schedule).to receive(:remove_agent).with(args_remove_agent[:schedule_id], args_remove_agent[:user_removed], Account.current.id)
        described_class.new.perform(args_remove_agent)
      end

      it 'deletes current_user_id from args' do
        allow(Oncall::Api::Schedule).to receive(:remove_agent).and_return(true)
        described_class.new.perform(args_remove_agent)
        expect(args_remove_agent).not_to have_key(:current_user_id)
      end
    end

    context 'when action is sync_group_name' do
      it 'syncs group name to OCS' do
        allow(Oncall::Api::Schedule).to receive(:sync_group_name).and_return(true)
        expect(Oncall::Api::Schedule).to receive(:sync_group_name).with(args_sync_group_name[:schedule_id], args_sync_group_name[:group_name], Account.current.id)
        described_class.new.perform(args_sync_group_name)
      end

      it 'deletes current_user_id from args' do
        allow(Oncall::Api::Schedule).to receive(:sync_group_name).and_return(true)
        described_class.new.perform(args_sync_group_name)
        expect(args_sync_group_name).not_to have_key(:current_user_id)
      end
    end
  end

  describe '.enqueue' do
    it 'enqueues the worker with arguments' do
      expect(SidekiqWorker).to receive(:enqueue).with(described_class, args_remove_agent)
      described_class.enqueue(args_remove_agent)
    end
  end
end
