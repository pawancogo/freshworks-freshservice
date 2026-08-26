# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Communication::RtsEventSender do
  let(:dummy_class) { Class.new { include Communication::RtsEventSender } }
  let(:instance) { dummy_class.new }
  let(:ticket_id) { Faker::Number.number(digits: 8) }
  let(:meeting_id) { Faker::Number.number(digits: 11) }
  let(:trace_id) { "#{Communication::ZoomConstants::ZOOM_RTS_EVENT_TRACE_ID_PREFIX}#{ticket_id}_#{SecureRandom.hex(Communication::ZoomConstants::RANDOM_HEX_STRING_LENGTH)}" }
  let(:context_type) { Communication::ZoomConstants::ZOOM_RTS_EVENT_CONTEXT_TYPE }

  describe '#send_event_to_rts' do
    let(:rts_sender_instance) { instance_double('Rts::Sender') }

    before do
      allow(Rts::Sender).to receive(:new).and_return(rts_sender_instance)
    end

    context 'when sending meeting creation event to legacy channel' do
      let(:channel_name) { "#{Communication::ZoomConstants::RTS_CHANNEL_NAME}#{ticket_id}" }
      let(:message) do
        {
          payload: {
            action: Communication::ZoomConstants::ZOOM_MEETING_CREATE_ACTION,
            notification_type: Communication::ZoomConstants::ZOOM_RTS_EVENT_NOTIFICATION_TYPE,
            zoom_meeting_details: {
              meeting_id: meeting_id,
              status: Communication::ZoomConstants::ZOOM_MEETING_CREATED_STATUS
            },
            extra: {
              actor_id: '123'
            }
          }
        }
      end

      context 'when RTS message is sent successfully' do
        it 'logs success and calls Rts::Sender with correct parameters' do
          rts_response = instance_double('Rts::SenderResponse', success?: true)

          expect(Rts::Sender).to receive(:new).with(
            context: {
              "channel_name": channel_name,
              "ti": trace_id,
              "context_type": context_type
            },
            message: message
          ).and_return(rts_sender_instance)

          expect(rts_sender_instance).to receive(:call).and_return(rts_response)

          log_messages = []
          allow(Rails.logger).to receive(:info) { |msg| log_messages << msg }

          instance.send_event_to_rts(channel_name, trace_id, message, context_type)

          # Verify info logs
          expect(log_messages.length).to eq(2)

          first_log = JSON.parse(log_messages.first)
          expect(first_log['message']).to eq('--- Sending message to RTS ---')
          expect(first_log['channel_name']).to eq(channel_name)
          expect(first_log['trace_id']).to eq(trace_id)

          last_log = JSON.parse(log_messages.last)
          expect(last_log['message']).to eq('--- RTS Message Sent Successfully ---')
          expect(last_log['channel_name']).to eq(channel_name)
          expect(last_log['trace_id']).to eq(trace_id)
        end
      end

      context 'when RTS message fails to send' do
        it 'logs an error' do
          rts_response = instance_double('Rts::SenderResponse', success?: false)

          expect(rts_sender_instance).to receive(:call).and_return(rts_response)

          info_log_messages = []
          error_log_messages = []
          allow(Rails.logger).to receive(:info) { |msg| info_log_messages << msg }
          allow(Rails.logger).to receive(:error) { |msg| error_log_messages << msg }

          instance.send_event_to_rts(channel_name, trace_id, message, context_type)

          # Verify we get the initial info log
          expect(info_log_messages.length).to eq(1)
          first_log = JSON.parse(info_log_messages.first)
          expect(first_log['message']).to eq('--- Sending message to RTS ---')

          # Verify we get the error log
          expect(error_log_messages.length).to eq(1)
          error_log = JSON.parse(error_log_messages.first)
          expect(error_log['message']).to eq('--- RTS Message Sending Failed ---')
          expect(error_log['channel_name']).to eq(channel_name)
          expect(error_log['trace_id']).to eq(trace_id)
        end
      end
    end

    context 'when sending meeting creation event to new communication channel' do
      let(:channel_name) { "#{Communication::ZoomConstants::COMM_RTS_CHANNEL_NAME}#{ticket_id}" }
      let(:message) do
        {
          event: Communication::ZoomConstants::ZOOM_RTS_EVENT_CREATE_TYPE,
          channel_type: Communication::ZoomConstants::ZOOM_CHANNEL_TYPE,
          module_type: Communication::ZoomConstants::TICKET_MODULE_TYPE,
          module_id: ticket_id.to_s,
          resource_type: Communication::ZoomConstants::MEETING_RESOURCE_TYPE,
          resource_id: meeting_id.to_s,
          metadata: {
            status: 'created',
            actor_id: 123
          }
        }
      end

      context 'when RTS message is sent successfully' do
        it 'logs success and calls Rts::Sender with correct parameters' do
          rts_response = instance_double('Rts::SenderResponse', success?: true)

          expect(Rts::Sender).to receive(:new).with(
            context: {
              "channel_name": channel_name,
              "ti": trace_id,
              "context_type": context_type
            },
            message: message
          ).and_return(rts_sender_instance)

          expect(rts_sender_instance).to receive(:call).and_return(rts_response)

          log_messages = []
          allow(Rails.logger).to receive(:info) { |msg| log_messages << msg }

          instance.send_event_to_rts(channel_name, trace_id, message, context_type)

          expect(log_messages.length).to eq(2)
          last_log = JSON.parse(log_messages.last)
          expect(last_log['message']).to eq('--- RTS Message Sent Successfully ---')
        end
      end
    end

    context 'with different context types' do
      let(:channel_name) { "test_channel_#{ticket_id}" }
      let(:custom_context_type) { 'custom_context' }
      let(:message) { { event: 'test_event' } }

      it 'uses the provided context_type parameter' do
        rts_response = instance_double('Rts::SenderResponse', success?: true)

        expect(Rts::Sender).to receive(:new).with(
          context: {
            "channel_name": channel_name,
            "ti": trace_id,
            "context_type": custom_context_type
          },
          message: message
        ).and_return(rts_sender_instance)

        expect(rts_sender_instance).to receive(:call).and_return(rts_response)
        allow(Rails.logger).to receive(:info)

        instance.send_event_to_rts(channel_name, trace_id, message, custom_context_type)
      end
    end
  end
end
