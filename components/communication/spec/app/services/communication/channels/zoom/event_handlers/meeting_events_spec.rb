# frozen_string_literal: true

require_relative '../../../../../../spec_helper'

RSpec.describe Communication::Channels::Zoom::EventHandlers::MeetingEvents do
  include Communication::ZoomHelper

  let(:meeting_id) { Faker::Number.number(digits: 11).to_s }

  let(:meeting_details) do
    {
      meeting_id: meeting_id,
      meeting_password: Faker::Lorem.characters(number: 10),
      join_url: 'https://freshworks.zoom.us/j/92483735456?pwd=bnlUYnBNWE1GeVZmN3EzZFlqTHlnQT09'
    }
  end

  let(:ticket_id) { Account.current.tickets.first.display_id }

  let(:communication) do
    FactoryBot.create(:communication, account: @account, object_id: ticket_id)
  end

  let(:communication_channel) do
    FactoryBot.create(:communication_channel,
                      communication_id: communication.id,
                      remote_integratable_id: meeting_id,
                      meta_info: meeting_details
    )
  end

  let(:context) do
    {"channel_name": "fs_ticket_update_#{ticket_id}", "ti": "#{Communication::ZoomConstants::ZOOM_RTS_EVENT_TRACE_ID_PREFIX}#{ticket_id}_abcd1234", "context_type": Communication::ZoomConstants::ZOOM_RTS_EVENT_CONTEXT_TYPE}
  end

  let(:rts_message) do
    { event: 'zoom_meeting_status', meeting_id: meeting_id, status: Communication::ZoomConstants::ZOOM_MEETING_STARTED_STATUS }
  end

  context 'with valid event params' do
    before do
      # Mock RTS events since the flag removal means they always fire now
      allow_any_instance_of(described_class).to receive(:send_event_to_rts).and_return(true)
      # Ensure communication_channel is created before the test
      communication_channel
    end

    it 'updates communication_channel object with meeting status' do
      channel_obj = communication_channel
      result = described_class.new(params: meeting_event_params(meeting_id: meeting_id), application: installed_application).call
      expect(result).to be_truthy
      expect(channel_obj.reload.meta_info[Communication::ZoomConstants::META_INFO_STATUS_KEY]).to eql(Communication::ZoomConstants::ZOOM_MEETING_STARTED_STATUS)
    end
  end

  context 'with invalid meeting_id in event params' do
    it 'does not update the communication_channel object' do
      communication_channel
      result = described_class.new(params: meeting_event_params(meeting_id: 'wrong_meeting_id'), application: installed_application).call
      expect(result).to be_nil
    end
  end

  context 'with invalid event_type in event params' do
    it 'does not update the communication_channel object' do
      communication_channel
      result = described_class.new(params: meeting_event_params(meeting_id: meeting_id, event_type: 'dummy'), application: installed_application).call
      expect(result).to be_nil
    end
  end

  context 'when valid_request? returns false' do
    before do
      allow_any_instance_of(described_class).to receive(:valid_request?).and_return(false)
    end

    it 'does not send an RTS event' do
      expect_any_instance_of(described_class).not_to receive(:send_event_to_rts)
      result = described_class.new(params: meeting_event_params(meeting_id: meeting_id), application: installed_application).call
      expect(result).to be_nil
    end
  end

  context 'when update_meeting_status fails' do
    before do
      allow_any_instance_of(described_class).to receive(:update_meeting_status).and_return(false)
    end

    it 'does not send an RTS event' do
      expect_any_instance_of(described_class).not_to receive(:send_event_to_rts)
      result = described_class.new(params: meeting_event_params(meeting_id: meeting_id), application: installed_application).call
      expect(result).to be_nil
    end
  end

  context 'when host user is not found' do
    before do
      allow(Account.current.users).to receive(:find_by).and_return(nil)
      communication_channel # ensure it's created
    end
  end

  context 'with MEETING_ENDED event' do
    before do
      # Mock RTS events since the flag removal means they always fire now
      allow_any_instance_of(described_class).to receive(:send_event_to_rts).and_return(true)
      # Ensure communication_channel is created before the test
      communication_channel
    end

    it 'updates status to ended' do
      channel_obj = communication_channel
      params = meeting_event_params(meeting_id: meeting_id, event_type: 'MEETING_ENDED')
      described_class.new(params: params, application: installed_application).call
      expect(channel_obj.reload.meta_info[Communication::ZoomConstants::META_INFO_STATUS_KEY]).to eq(Communication::ZoomConstants::ZOOM_MEETING_ENDED_STATUS)
    end
  end

  context 'when update_meeting_status is successful' do
    before do
      communication_channel
    end

    it 'sends an RTS event' do
      handler = described_class.new(params: meeting_event_params(meeting_id: meeting_id), application: installed_application)
      allow(handler).to receive(:send_event_to_rts)

      handler.call

      expect(handler).to have_received(:send_event_to_rts).once
    end

    it 'calls build_meeting_updated_rts_message when sending RTS events' do
      handler = described_class.new(params: meeting_event_params(meeting_id: meeting_id), application: installed_application)
      allow(handler).to receive(:send_event_to_rts)

      expect(handler).to receive(:build_meeting_updated_rts_message).with(ticket_id).and_call_original

      handler.call
    end

    it 'sends RTS event to the new channel only' do
      handler = described_class.new(params: meeting_event_params(meeting_id: meeting_id), application: installed_application)

      expected_channel = "#{Communication::ZoomConstants::COMM_RTS_CHANNEL_NAME}#{ticket_id}"
      expected_context_type = Communication::ZoomConstants::ZOOM_RTS_EVENT_CONTEXT_TYPE

      expect(handler).to receive(:send_event_to_rts).with(
        expected_channel,
        anything, # trace_id contains random hex
        anything, # message from build_meeting_updated_rts_message
        expected_context_type
      ).and_return(true)

      handler.call
    end
  end

  describe '#build_meeting_updated_rts_message' do
    let(:handler) { described_class.new(params: meeting_event_params(meeting_id: meeting_id), application: installed_application) }
    let(:user) { Account.current.users.first }

    before do
      communication_channel
      allow(handler).to receive(:user_id).and_return(user.id)
    end

    context 'for MEETING_STARTED event' do
      it 'builds valid RTS event data structure for new channel' do
        message = handler.send(:build_meeting_updated_rts_message, ticket_id)

        expect(message).to be_a(Hash)
        expect(message).to include(:event, :channel_type, :module_type, :module_id, :resource_type, :resource_id, :metadata)
      end

      it 'includes correct event type and channel information' do
        message = handler.send(:build_meeting_updated_rts_message, ticket_id)

        expect(message[:event]).to eq(Communication::ZoomConstants::ZOOM_RTS_EVENT_UPDATE_TYPE)
        expect(message[:channel_type]).to eq(Communication::ZoomConstants::ZOOM_CHANNEL_TYPE)
        expect(message[:module_type]).to eq(Communication::ZoomConstants::TICKET_MODULE_TYPE)
        expect(message[:module_id]).to eq(ticket_id.to_s)
        expect(message[:resource_type]).to eq(Communication::ZoomConstants::MEETING_RESOURCE_TYPE)
      end

      it 'includes correct resource_id from meeting details' do
        message = handler.send(:build_meeting_updated_rts_message, ticket_id)

        expect(message[:resource_id]).to eq(meeting_id.to_s)
      end

      it 'includes correct metadata with started status and actor_id' do
        message = handler.send(:build_meeting_updated_rts_message, ticket_id)

        expect(message[:metadata]).to be_a(Hash)
        expect(message[:metadata][:status]).to eq(Communication::ZoomConstants::ZOOM_MEETING_STARTED_STATUS)
        expect(message[:metadata][:actor_id]).to eq(user.id)
      end

      it 'converts ticket_id to string in module_id' do
        message = handler.send(:build_meeting_updated_rts_message, ticket_id)

        expect(message[:module_id]).to be_a(String)
        expect(message[:module_id]).to eq(ticket_id.to_s)
      end

      it 'converts meeting_id to string in resource_id' do
        message = handler.send(:build_meeting_updated_rts_message, ticket_id)

        expect(message[:resource_id]).to be_a(String)
        expect(message[:resource_id]).to eq(meeting_id.to_s)
      end
    end

    context 'for MEETING_ENDED event' do
      let(:ended_handler) { described_class.new(params: meeting_event_params(meeting_id: meeting_id, event_type: 'MEETING_ENDED'), application: installed_application) }

      before do
        allow(ended_handler).to receive(:user_id).and_return(user.id)
      end

      it 'includes correct metadata with ended status and actor_id' do
        message = ended_handler.send(:build_meeting_updated_rts_message, ticket_id)

        expect(message[:metadata]).to be_a(Hash)
        expect(message[:metadata][:status]).to eq(Communication::ZoomConstants::ZOOM_MEETING_ENDED_STATUS)
        expect(message[:metadata][:actor_id]).to eq(user.id)
      end

      it 'uses correct constant values from ZoomConstants' do
        message = ended_handler.send(:build_meeting_updated_rts_message, ticket_id)

        expect(message[:event]).to eq('updated')
        expect(message[:channel_type]).to eq('zoom')
        expect(message[:module_type]).to eq('ticket')
        expect(message[:resource_type]).to eq('meeting')
        expect(message[:metadata][:status]).to eq('ended')
      end
    end

    context 'when user_id is nil' do
      before do
        allow(handler).to receive(:user_id).and_return(nil)
      end

      it 'includes nil actor_id in metadata' do
        message = handler.send(:build_meeting_updated_rts_message, ticket_id)

        expect(message[:metadata][:actor_id]).to be_nil
      end
    end
  end

  describe '#update_meeting_status' do
    let(:handler) { described_class.new(params: meeting_event_params(meeting_id: meeting_id), application: installed_application) }
    let(:mock_obj) { double('CommunicationChannel', meta_info: {}, save: true) }

    context 'for MEETING_STARTED event' do
      let(:start_time_ms) { 1640995200000 } # 2022-01-01 00:00:00 UTC in milliseconds
      let(:params_with_start_time) do
        meeting_event_params(
          meeting_id: meeting_id,
          event_type: 'MEETING_STARTED',
          additional_params: {
            meeting: {
              content: {
                meeting_id: meeting_id,
                start_time: start_time_ms
              }
            }
          }
        )
      end

      it 'updates status and start_time when start_time is provided and not already set' do
        handler_with_time = described_class.new(params: params_with_start_time, application: installed_application)
        allow(handler_with_time).to receive(:communication_obj).and_return(mock_obj)
        allow(handler_with_time).to receive(:meeting_event).and_return(:started)

        result = handler_with_time.send(:update_meeting_status)

        expect(result).to be_truthy
        expect(mock_obj.meta_info['status']).to eq(:started)
        expect(mock_obj.meta_info['start_time']).to eq(Time.at(start_time_ms / 1000).iso8601)
      end

      it 'does not update start_time when start_time is already set' do
        existing_start_time = '2022-01-01T00:00:00Z'
        mock_obj_with_start_time = double('CommunicationChannel', meta_info: { 'start_time' => existing_start_time }, save: true)

        handler_with_time = described_class.new(params: params_with_start_time, application: installed_application)
        allow(handler_with_time).to receive(:communication_obj).and_return(mock_obj_with_start_time)
        allow(handler_with_time).to receive(:meeting_event).and_return(:started)

        result = handler_with_time.send(:update_meeting_status)

        expect(result).to be_truthy
        expect(mock_obj_with_start_time.meta_info['status']).to eq(:started)
        expect(mock_obj_with_start_time.meta_info['start_time']).to eq(existing_start_time)
      end

      it 'does not update start_time when start_time is not provided' do
        # Create params without start_time
        params_without_start_time = meeting_event_params(meeting_id: meeting_id, event_type: 'MEETING_STARTED')
        params_without_start_time[:meeting][:content].delete(:start_time)

        handler_without_time = described_class.new(params: params_without_start_time, application: installed_application)
        allow(handler_without_time).to receive(:communication_obj).and_return(mock_obj)
        allow(handler_without_time).to receive(:meeting_event).and_return(:started)

        result = handler_without_time.send(:update_meeting_status)

        expect(result).to be_truthy
        expect(mock_obj.meta_info['status']).to eq(:started)
        expect(mock_obj.meta_info['start_time']).to be_nil
      end

      it 'returns false when status is already set to started' do
        mock_obj_with_status = double('CommunicationChannel', meta_info: { 'status' => 'started' }, save: true)

        handler_with_status = described_class.new(params: params_with_start_time, application: installed_application)
        allow(handler_with_status).to receive(:communication_obj).and_return(mock_obj_with_status)
        allow(handler_with_status).to receive(:meeting_event).and_return(:started)

        result = handler_with_status.send(:update_meeting_status)

        expect(result).to be_falsey
        expect(mock_obj_with_status.meta_info['status']).to eq('started')
      end
    end

    context 'for MEETING_ENDED event' do
      let(:end_time_ms) { 1640998800000 } # 2022-01-01 01:00:00 UTC in milliseconds
      let(:params_with_end_time) do
        meeting_event_params(
          meeting_id: meeting_id,
          event_type: 'MEETING_ENDED',
          additional_params: {
            meeting: {
              content: {
                meeting_id: meeting_id,
                end_time: end_time_ms
              }
            }
          }
        )
      end
      let(:mock_obj_ended) { double('CommunicationChannel', meta_info: {}, save: true) }

      it 'updates status and end_time when end_time is provided and not already set' do
        handler_with_time = described_class.new(params: params_with_end_time, application: installed_application)
        allow(handler_with_time).to receive(:communication_obj).and_return(mock_obj_ended)
        allow(handler_with_time).to receive(:meeting_event).and_return(:ended)

        result = handler_with_time.send(:update_meeting_status)

        expect(result).to be_truthy
        expect(mock_obj_ended.meta_info['status']).to eq(:ended)
        expect(mock_obj_ended.meta_info['end_time']).to eq(Time.at(end_time_ms / 1000).iso8601)
      end

      it 'does not update end_time when end_time is already set' do
        existing_end_time = '2022-01-01T01:00:00Z'
        mock_obj_with_end_time = double('CommunicationChannel', meta_info: { 'end_time' => existing_end_time }, save: true)

        handler_with_time = described_class.new(params: params_with_end_time, application: installed_application)
        allow(handler_with_time).to receive(:communication_obj).and_return(mock_obj_with_end_time)
        allow(handler_with_time).to receive(:meeting_event).and_return(:ended)

        result = handler_with_time.send(:update_meeting_status)

        expect(result).to be_truthy
        expect(mock_obj_with_end_time.meta_info['status']).to eq(:ended)
        expect(mock_obj_with_end_time.meta_info['end_time']).to eq(existing_end_time)
      end

      it 'does not update end_time when end_time is not provided' do
        # Create params without end_time
        params_without_end_time = meeting_event_params(meeting_id: meeting_id, event_type: 'MEETING_ENDED')
        params_without_end_time[:meeting][:content].delete(:end_time)
        # Also remove start_time since it's not relevant for MEETING_ENDED
        params_without_end_time[:meeting][:content].delete(:start_time)

        ended_handler = described_class.new(params: params_without_end_time, application: installed_application)
        allow(ended_handler).to receive(:communication_obj).and_return(mock_obj_ended)
        allow(ended_handler).to receive(:meeting_event).and_return(:ended)

        result = ended_handler.send(:update_meeting_status)

        expect(result).to be_truthy
        expect(mock_obj_ended.meta_info['status']).to eq(:ended)
        expect(mock_obj_ended.meta_info['end_time']).to be_nil
      end

      it 'returns false when status is already set to ended' do
        mock_obj_with_status = double('CommunicationChannel', meta_info: { 'status' => 'ended' }, save: true)

        handler_with_status = described_class.new(params: params_with_end_time, application: installed_application)
        allow(handler_with_status).to receive(:communication_obj).and_return(mock_obj_with_status)
        allow(handler_with_status).to receive(:meeting_event).and_return(:ended)

        result = handler_with_status.send(:update_meeting_status)

        expect(result).to be_falsey
        expect(mock_obj_with_status.meta_info['status']).to eq('ended')
      end
    end
  end

  describe '#convert_timestamp_to_iso8601' do
    let(:handler) { described_class.new(params: meeting_event_params(meeting_id: meeting_id), application: installed_application) }

    it 'converts milliseconds timestamp to ISO8601 format' do
      timestamp_ms = 1640995200000 # 2022-01-01 00:00:00 UTC in milliseconds
      expected_time = Time.at(timestamp_ms / 1000).iso8601

      result = handler.send(:convert_timestamp_to_iso8601, timestamp_ms)

      expect(result).to eq(expected_time)
    end

    it 'handles string timestamp input' do
      timestamp_ms = '1640995200000'
      expected_time = Time.at(timestamp_ms.to_i / 1000).iso8601

      result = handler.send(:convert_timestamp_to_iso8601, timestamp_ms)

      expect(result).to eq(expected_time)
    end

    it 'converts different timestamp correctly' do
      timestamp_ms = 1609459200000 # 2021-01-01 00:00:00 UTC in milliseconds
      expected_time = Time.at(timestamp_ms / 1000).iso8601

      result = handler.send(:convert_timestamp_to_iso8601, timestamp_ms)

      expect(result).to eq(expected_time)
    end

    it 'handles timestamps with fractional seconds' do
      timestamp_ms = 1640995200123 # 2022-01-01 00:00:00.123 UTC in milliseconds
      expected_time = Time.at(timestamp_ms / 1000).iso8601 # ISO8601 truncates milliseconds

      result = handler.send(:convert_timestamp_to_iso8601, timestamp_ms)

      expect(result).to eq(expected_time)
    end
  end
end
