# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../spec_helper'

RSpec.describe Communication::Channels::Zoom::RtsEventSender do
  include CommunicationHelper

  let(:communication_id) { 123 }
  let(:meeting_id) { 'meeting_456' }
  let(:logger_context) do
    {
      account_id: 789,
      ticket_id: 101112,
      communication_id: communication_id
    }
  end
  let(:sender) { described_class.new(communication_id, meeting_id, logger_context) }
  let(:communication) { double('communication', object_id: 12345) }

  before do
    @account.make_current
    allow(Account).to receive(:current).and_return(@account)
    allow(Communication::CommunicationMessage).to receive(:find).with(communication_id).and_return(communication)
  end

  describe '#send_artifact_available_event' do
    context 'when sending is successful' do
      before do
        allow(sender).to receive(:send_event_to_rts).and_return([true, nil])
      end

      it 'sends the RTS event successfully' do
        expect(sender).to receive(:send_event_to_rts).with(
          /fs_tkt_comm_update_12345/,
          /itom_mim_zoom_12345_123_/,
          hash_including(
            event: 'artifact_available',
            channel_type: 'zoom',
            module_type: 'ticket',
            module_id: '12345',
            resource_type: 'meeting',
            resource_id: meeting_id
          ),
          Communication::ZoomConstants::ZOOM_RTS_EVENT_CONTEXT_TYPE
        )

        expect { sender.send_artifact_available_event }.not_to raise_error
      end

      it 'generates correct trace ID format' do
        trace_id_pattern = /#{Communication::ZoomConstants::ZOOM_RTS_EVENT_TRACE_ID_PREFIX}12345_123_\h{#{Communication::ZoomConstants::RANDOM_HEX_STRING_LENGTH}}/o

        expect(sender).to receive(:send_event_to_rts) do |_channel, trace_id, _message, _context|
          expect(trace_id).to match(trace_id_pattern)
        end

        sender.send_artifact_available_event
      end

      it 'builds correct RTS message structure' do
        expect(sender).to receive(:send_event_to_rts) do |_channel, _trace_id, message, _context|
          expect(message).to include(
            event: 'artifact_available',
            channel_type: 'zoom',
            module_type: 'ticket',
            module_id: '12345',
            resource_type: 'meeting',
            resource_id: meeting_id,
            metadata: {
              status: 'ended',
              actor_id: nil
            }
          )
        end

        sender.send_artifact_available_event
      end

      it 'uses correct channel name format' do
        channel_pattern = "#{Communication::ZoomConstants::COMM_RTS_CHANNEL_NAME}12345"

        expect(sender).to receive(:send_event_to_rts) do |channel, _trace_id, _message, _context|
          expect(channel).to eq(channel_pattern)
        end

        sender.send_artifact_available_event
      end

      it 'logs successful event sending' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Successfully sent RTS event/)

        sender.send_artifact_available_event
      end
    end

    context 'when sending fails' do
      before do
        allow(sender).to receive(:send_event_to_rts).and_raise(StandardError.new('RTS service unavailable'))
      end

      it 'handles RTS sending errors gracefully' do
        expect { sender.send_artifact_available_event }.not_to raise_error
      end

      it 'logs RTS sending errors' do
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Error sending RTS event, error: RTS service unavailable/)

        sender.send_artifact_available_event
      end

      it 'includes error details and backtrace in log' do
        error = StandardError.new('RTS service unavailable')
        error.set_backtrace(%w[line1 line2 line3 line4])
        allow(sender).to receive(:send_event_to_rts).and_raise(error)

        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Error sending RTS event, error: RTS service unavailable, backtrace: line1 \| line2 \| line3/)

        sender.send_artifact_available_event
      end
    end

    context 'when communication is not found' do
      before do
        allow(Communication::CommunicationMessage).to receive(:find)
          .with(communication_id).and_raise(ActiveRecord::RecordNotFound)
      end

      it 'handles missing communication gracefully' do
        expect { sender.send_artifact_available_event }.not_to raise_error
      end

      it 'logs the error for missing communication' do
        allow(Rails.logger).to receive(:error)
        expect(Rails.logger).to receive(:error).with(/Error sending RTS event/)

        sender.send_artifact_available_event
      end
    end
  end

  describe 'trace ID generation' do
    it 'generates unique trace IDs' do
      trace_id_one = sender.send(:generate_trace_id, 12345)
      trace_id_two = sender.send(:generate_trace_id, 12345)

      expect(trace_id_one).not_to eq(trace_id_two)
    end

    it 'includes all required components in trace ID' do
      trace_id = sender.send(:generate_trace_id, 12345)

      expect(trace_id).to include(Communication::ZoomConstants::ZOOM_RTS_EVENT_TRACE_ID_PREFIX)
      expect(trace_id).to include('12345')
      expect(trace_id).to include(communication_id.to_s)
    end

    it 'generates hex string of correct length' do
      trace_id = sender.send(:generate_trace_id, 12345)
      hex_part = trace_id.split('_').last

      expect(hex_part.length).to eq(Communication::ZoomConstants::RANDOM_HEX_STRING_LENGTH * 2)
      expect(hex_part).to match(/\A\h+\z/) # Only hexadecimal characters
    end
  end

  describe 'RTS message building' do
    it 'builds message with all required fields' do
      message = sender.send(:build_rts_message, 12345)

      expect(message).to be_a(Hash)
      expect(message.keys).to include(:event, :channel_type, :module_type, :module_id, :resource_type, :resource_id, :metadata)
    end

    it 'sets correct event type' do
      message = sender.send(:build_rts_message, 12345)
      expect(message[:event]).to eq('artifact_available')
    end

    it 'sets correct channel type' do
      message = sender.send(:build_rts_message, 12345)
      expect(message[:channel_type]).to eq('zoom')
    end

    it 'sets correct module information' do
      message = sender.send(:build_rts_message, 12345)
      expect(message[:module_type]).to eq('ticket')
      expect(message[:module_id]).to eq('12345')
    end

    it 'sets correct resource information' do
      message = sender.send(:build_rts_message, 12345)
      expect(message[:resource_type]).to eq('meeting')
      expect(message[:resource_id]).to eq(meeting_id)
    end

    it 'includes correct metadata' do
      message = sender.send(:build_rts_message, 12345)
      expect(message[:metadata]).to eq({
        status: 'ended',
        actor_id: nil
      })
    end
  end

  describe 'logger context handling' do
    context 'with full context' do
      it 'includes all context information in logs' do
        allow(sender).to receive(:send_event_to_rts).and_return([true, nil])
        allow(Rails.logger).to receive(:info)

        expect(Rails.logger).to receive(:info) do |message|
          expect(message).to include("account_id: #{@account.id}")
          expect(message).to include('ticket_id: 101112')
          expect(message).to include('communication_id: 123')
          expect(message).to include('trace_id:')
        end

        sender.send_artifact_available_event
      end
    end

    context 'with minimal context' do
      let(:sender) { described_class.new(communication_id, meeting_id, {}) }

      before do
        allow(sender).to receive(:send_event_to_rts).and_return([true, nil])
      end

      it 'handles empty logger context gracefully' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Successfully sent RTS event/)

        sender.send_artifact_available_event
      end
    end

    context 'with partial context' do
      let(:sender) { described_class.new(communication_id, meeting_id, { ticket_id: 999 }) }

      before do
        allow(sender).to receive(:send_event_to_rts).and_return([true, nil])
      end

      it 'includes available context information' do
        allow(Rails.logger).to receive(:info)

        expect(Rails.logger).to receive(:info) do |message|
          expect(message).to include('ticket_id: 999')
          expect(message).to include('communication_id: 123')
        end

        sender.send_artifact_available_event
      end
    end
  end

  describe 'integration with RtsEventSender module' do
    it 'includes the RtsEventSender module' do
      expect(described_class.included_modules).to include(Communication::RtsEventSender)
    end

    it 'includes the ZoomConstants module' do
      expect(described_class.included_modules).to include(Communication::ZoomConstants)
    end
  end
end
