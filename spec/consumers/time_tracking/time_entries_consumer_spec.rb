# frozen_string_literal: true

require 'rails_helper'

RSpec.describe TimeTracking::TimeEntriesConsumer, type: :consumer do
  describe '#consume_message' do
    let(:current_user) { create_dummy_customer }
    let!(:account) { current_user.account }

    subject(:consumer) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
      allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
    end

    context 'when payload has actor and user is found' do
      let(:payload) { { 'actor' => { 'id' => current_user.id }, 'some_data' => 'value' } }

      before do
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, 'time_entry.updated')
      end

      it 'calls make_current if user is not a system user' do
        allow(current_user).to receive(:system_user?).and_return(false)
        expect(User).to receive(:find_by).with(id: current_user.id).and_return(current_user)
        expect(current_user).to receive(:make_current)
        expect(Karafka::TimeTracking::SyncService).to receive(:call).with(event: 'time_entry.updated', payload: payload)
        consumer.consume_message
      end

      it 'does not call make_current if user is a system user' do
        allow(current_user).to receive(:system_user?).and_return(true)
        expect(User).to receive(:find_by).with(id: current_user.id).and_return(current_user)
        expect(current_user).not_to receive(:make_current)
        expect(Karafka::TimeTracking::SyncService).to receive(:call).with(event: 'time_entry.updated', payload: payload)
        consumer.consume_message
      end

      it 'does not call make_current when user is not found (covers set_current_user with nil user)' do
        expect(User).to receive(:find_by).with(id: current_user.id).and_return(nil)
        expect(Karafka::TimeTracking::SyncService).to receive(:call).with(event: 'time_entry.updated', payload: payload)
        consumer.consume_message
      end
    end

    context 'when payload does not have actor' do
      let(:payload) { { 'some_data' => 'value' } }

      it 'does not attempt to find a user and still calls the sync service' do
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, 'time_entry.updated')
        expect(User).not_to receive(:find_by)
        expect(Karafka::TimeTracking::SyncService).to receive(:call).with(event: 'time_entry.updated', payload: payload)
        consumer.consume_message
      end
    end

    context 'when advanced_time_tracking is disabled' do
      let(:payload) { { 'actor' => { 'id' => current_user.id }, 'some_data' => 'value' } }

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:advanced_time_tracking?).and_return(false)
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, 'time_entry.updated')
      end

      it 'returns early without calling SyncService (covers line 6: return unless advanced_time_tracking?)' do
        expect(Karafka::TimeTracking::SyncService).not_to receive(:call)
        consumer.consume_message
      end
    end
  end
end
