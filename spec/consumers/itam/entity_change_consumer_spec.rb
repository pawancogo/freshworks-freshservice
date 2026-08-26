# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itam::EntityChangeConsumer, type: :consumer do
  describe '#consume_message' do
    let(:current_user) { @agent || Account.current.users.first }
    let(:account) { Account.current }
    let(:model_properties) { { 'id' => 123, 'object_type' => 'device', 'name' => 'Test Device' } }
    let(:payload) { { 'model_properties' => model_properties, 'actor' => { 'id' => current_user.id } } }
    let(:event) { 'd42_device_destroy' }
    
    subject(:consumer) { described_class.new }

    before do
      account.make_current
      current_user&.make_current
    end

    context 'when account is powered by Device42' do
      before do
        allow(account).to receive(:itam_powered_from_device42?).and_return(true)
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, event)
      end

      it 'calls Karafka::Itam::SyncService with correct arguments' do
        expect(Karafka::Itam::SyncService).to receive(:call).with(
          event: event,
          model: model_properties
        )
        consumer.consume_message
      end

      it 'sets current user when actor is present' do
        expect(User).to receive(:find_by).with(id: current_user.id).and_return(current_user)
        expect(current_user).to receive(:make_current)
        allow(Karafka::Itam::SyncService).to receive(:call)
        consumer.consume_message
      end
    end

    context 'when account is not powered by Device42' do
      before do
        allow(account).to receive(:itam_powered_from_device42?).and_return(false)
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, event)
      end

      it 'does not call Karafka::Itam::SyncService' do
        expect(Karafka::Itam::SyncService).not_to receive(:call)
        consumer.consume_message
      end
    end

    context 'when event is not in allowed payload types' do
      let(:event) { 'unknown_event_type' }

      before do
        allow(account).to receive(:itam_powered_from_device42?).and_return(true)
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, event)
      end

      it 'does not call Karafka::Itam::SyncService' do
        expect(Karafka::Itam::SyncService).not_to receive(:call)
        consumer.consume_message
      end
    end

    context 'when actor is not present' do
      let(:payload) { { 'model_properties' => model_properties } }

      before do
        allow(account).to receive(:itam_powered_from_device42?).and_return(true)
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, event)
      end

      it 'does not set current user' do
        expect(User).not_to receive(:find_by)
        expect(Karafka::Itam::SyncService).to receive(:call).with(
          event: event,
          model: model_properties
        )
        consumer.consume_message
      end
    end

    context 'when user from actor is not found' do
      let(:payload) { { 'model_properties' => model_properties, 'actor' => { 'id' => 99999 } } }

      before do
        allow(account).to receive(:itam_powered_from_device42?).and_return(true)
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, event)
      end

      it 'falls back to system user' do
        system_user = account.system_user_from_cache
        expect(User).to receive(:find_by).with(id: 99999).and_return(nil)
        expect(account).to receive(:system_user_from_cache).and_return(system_user)
        expect(system_user).to receive(:make_current)
        allow(Karafka::Itam::SyncService).to receive(:call)
        consumer.consume_message
      end
    end

    context 'with different ITAM event types' do
      before do
        allow(account).to receive(:itam_powered_from_device42?).and_return(true)
      end

      Itam::Constants::ITAM_PAYLOAD_TYPES.each do |payload_type|
        it "processes #{payload_type} events" do
          consumer.instance_variable_set(:@payload, payload)
          consumer.instance_variable_set(:@event, payload_type)
          expect(Karafka::Itam::SyncService).to receive(:call).with(
            event: payload_type,
            model: model_properties
          )
          consumer.consume_message
        end
      end
    end

    context 'when payload_data returns model_properties' do
      before do
        allow(account).to receive(:itam_powered_from_device42?).and_return(true)
        consumer.instance_variable_set(:@payload, payload)
        consumer.instance_variable_set(:@event, event)
      end

      it 'extracts model_properties from payload' do
        expect(Karafka::Itam::SyncService).to receive(:call).with(
          event: event,
          model: model_properties
        )
        consumer.consume_message
      end
    end
  end

  describe '#allowed_payload_types' do
    it 'returns ITAM_PAYLOAD_TYPES constant' do
      consumer = described_class.new
      result = consumer.send(:allowed_payload_types)
      expect(result).to eq(Itam::Constants::ITAM_PAYLOAD_TYPES)
    end
  end

  describe '#payload_data' do
    subject(:consumer) { described_class.new }

    context 'when send_whole_payload? is false' do
      let(:payload) do
        {
          'model_properties' => { 'id' => 123 },
          'other_data' => 'value'
        }
      end

      before do
        consumer.instance_variable_set(:@payload, payload)
      end

      it 'returns only model_properties' do
        result = consumer.send(:payload_data)
        expect(result).to eq({ 'id' => 123 })
      end
    end

    context 'when send_whole_payload? is true' do
      let(:payload) { { 'full' => 'payload' } }

      before do
        consumer.instance_variable_set(:@payload, payload)
        allow(consumer).to receive(:send_whole_payload?).and_return(true)
      end

      it 'returns entire payload' do
        result = consumer.send(:payload_data)
        expect(result).to eq(payload)
      end
    end
  end

  describe '#send_whole_payload?' do
    it 'returns false by default' do
      consumer = described_class.new
      result = consumer.send(:send_whole_payload?)
      expect(result).to be false
    end
  end

  describe '#set_current_user' do
    subject(:consumer) { described_class.new }
    let(:current_user) { @agent || Account.current.users.first }

    context 'when user is found' do
      let(:payload) { { 'actor' => { 'id' => current_user.id } } }

      before do
        consumer.instance_variable_set(:@payload, payload)
      end

      it 'makes the user current' do
        expect(User).to receive(:find_by).with(id: current_user.id).and_return(current_user)
        expect(current_user).to receive(:make_current)
        consumer.send(:set_current_user)
      end
    end

    context 'when user is not found' do
      let(:payload) { { 'actor' => { 'id' => 99999 } } }
      let(:system_user) { instance_double(User, make_current: true) }

      before do
        consumer.instance_variable_set(:@payload, payload)
      end

      it 'falls back to system user' do
        expect(User).to receive(:find_by).with(id: 99999).and_return(nil)
        expect(Account.current).to receive(:system_user_from_cache).and_return(system_user)
        expect(system_user).to receive(:make_current)
        consumer.send(:set_current_user)
      end
    end
  end
end
