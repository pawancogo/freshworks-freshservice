# frozen_string_literal: true

require_relative '../../../../../spec_helper'

RSpec.describe Communication::Channels::Zoom::CreateMeetingService do
  include Communication::ZoomHelper
  include Communication::RtsEventSender

  let(:ticket) { Account.current.tickets.first }
  let(:params) do
    { object_id: ticket.display_id, object_type: :tickets, request_id: SecureRandom.uuid }
  end
  let(:service) { described_class.new(params) }
  let(:test_meeting_id) { Faker::Number.number(digits: 11) }
  let(:ok_response) do
    meeting_pwd = Faker::Lorem.characters(number: 32)
    {
       'STATUS' => 'SUCCESS',
       'request_id' => '2d50896a-dc65-45e6-bbde-517d454e0cb3',
       'meeting_id' => test_meeting_id,
       'meeting_password' => meeting_pwd,
       'join_url' => "https://freshworks.zoom.us/j/#{test_meeting_id}?pwd=#{meeting_pwd}"
    }
  end
  let(:unauthorized_response) do
    {
      'MESSAGE' => 'USER_NOT_FOUND',
      'STATUS' => 'FAILURE',
      'code' => 404,
      'DETAIL' => 'USER_NOT_FOUND',
      'request_id' => 'a053cbd6-4ee1-4267-a322-253eea9fbc2d'
    }
  end
  let(:response_keys) { %i(id created_at updated_at workspace_id object_id object_type sender_id sender_email subject communication_channels) }
  let(:public_response_keys) { %i(id created_at updated_at object_id object_type sender_id type notifiers meta_info) }

  describe '#call' do
    before do
      @account.make_current
      installed_application
      @agent.make_current
      allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(:true)
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      allow_any_instance_of(described_class).to receive(:send_event_to_rts).and_return(true)
    end

    context 'with valid params' do
      before { allow_any_instance_of(described_class).to receive(:private_api?).and_return(true) }
      it 'sends meeting request and creates communication_object ' do
        result = described_class.new(params).call
        expect(result).to be_an_instance_of(Communication::CommunicationResponse)
        expect(result.status).to be(:created)
        expect(result.item.keys).to eq(response_keys)
        expect(fetch_communication_obj).to be_present
      end

      it 'calls build_meeting_created_rts_message' do
        service_instance = described_class.new(params)

        expect(service_instance).to receive(:build_meeting_created_rts_message).with(ticket.display_id).and_call_original

        result = service_instance.call
        expect(result).to be_an_instance_of(Communication::CommunicationResponse)
        expect(result.status).to be(:created)
      end

      it 'sends RTS event to new channel' do
        service_instance = described_class.new(params)
        expected_new_channel = "#{Communication::ZoomConstants::COMM_RTS_CHANNEL_NAME}#{ticket.display_id}"
        expected_context_type = Communication::ZoomConstants::ZOOM_RTS_EVENT_CONTEXT_TYPE

        expect(service_instance).to receive(:send_event_to_rts).with(
          expected_new_channel,
          anything, # trace_id contains random hex
          anything, # message from build_meeting_created_rts_message
          expected_context_type
        ).and_return(true)

        service_instance.call
      end
    end

    context 'with valid params and public_api? is true' do
      # before { allow_any_instance_of(described_class).to receive(:private_api?).and_return(false) }
      it 'sends meeting request and creates communication_object ' do
        result = described_class.new(params).call
        expect(result).to be_an_instance_of(Communication::CommunicationResponse)
        expect(result.status).to be(:created)
        expect(result.item[:communication].keys).to eq(public_response_keys)
        expect(fetch_communication_obj).to be_present
      end
    end

    context 'with user present in product but not part of zoom' do
      it 'throws unauthroized error' do
        unauthorized_obj = Faraday::Response.new(status: 404, body: unauthorized_response)
        allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(unauthorized_obj)
        result = described_class.new(params).call
        expect(result.status).to be(:unauthorized)
        expect(result.item[:error]).to be_eql(:user_not_found_in_zoom)
        expect(fetch_communication_obj).to be_nil
      end
    end

    context 'when meeting limits are exceeded' do
      before do
        allow_any_instance_of(described_class).to receive(:validate_meetings_limits).and_return(OpenStruct.new(errors: { meetings_limit: { message: 'Limit exceeded' } }))
      end

      it 'returns an error response without making an HTTP call' do
        result = described_class.new(params).call
        expect(result).to be_an_instance_of(Communication::CommunicationResponse)
        expect(result.status).to be(:unprocessable_entity)
        expect(result.success).to be_falsey
        expect(result.item.errors).to have_key(:meetings_limit)
      end
    end

    context 'when live meeting limits are exceeded' do
      before do
        allow_any_instance_of(described_class).to receive(:validate_meetings_limits).and_return(OpenStruct.new(errors: { live_meetings_limit: { message: 'Live meeting limit exceeded' } }))
      end

      it 'returns an error response without making an HTTP call' do
        result = described_class.new(params).call
        expect(result).to be_an_instance_of(Communication::CommunicationResponse)
        expect(result.status).to be(:unprocessable_entity)
        expect(result.success).to be_falsey
        expect(result.item.errors).to have_key(:live_meetings_limit)
      end
    end

    describe '#validate_meetings_limits' do

      let(:channels) { double('CommunicationChannel') }
      let(:filtered_channels) { double('FilteredChannels') } # Mock for first where
      let(:live_meetings) { double('LiveMeetings', count: live_meeting_count) } # Mock for second where

      before do
        allow(Communication::CommunicationChannel).to receive_message_chain(:joins, :where).and_return(channels)
        # Mock the first `where` for filtering by object_id and object_type
        allow(channels).to receive(:where).with(communications: { object_id: ticket.display_id, object_type: Communication::CommunicationMessage.object_types[:tickets] }).and_return(filtered_channels)
        allow(filtered_channels).to receive(:count).and_return(existing_meeting_count)

        # Mock the second `where` for filtering live meetings
        allow(filtered_channels).to receive(:where).with("JSON_EXTRACT(communication_channels.meta_info, '$.#{Communication::ZoomConstants::META_INFO_STATUS_KEY}') = ?", Communication::ZoomConstants::ZOOM_MEETING_STARTED_STATUS).and_return(live_meetings)
      end

      context 'when non-deleted meetings exceed limit' do
        let(:existing_meeting_count) { Communication::ZoomConstants::ZOOM_NON_DELETED_MEETINGS_LIMIT }
        let(:live_meeting_count) { Communication::ZoomConstants::ZOOM_NON_DELETED_MEETINGS_LIMIT - 1 }

        it 'returns an error' do
          result = service.send(:validate_meetings_limits)
          expect(result).not_to be_nil
          expect(result.errors).to have_key(:meetings_limit)
        end
      end

      context 'when live meetings exceed limit' do
        let(:existing_meeting_count) { Communication::ZoomConstants::ZOOM_NON_DELETED_MEETINGS_LIMIT - 1 }
        let(:live_meeting_count) { Communication::ZoomConstants::ZOOM_LIVE_MEETINGS_LIMIT }

        it 'returns an error' do
          result = service.send(:validate_meetings_limits)
          expect(result.errors).to have_key(:live_meetings_limit)
        end
      end

      context 'when limits are not exceeded' do
        let(:existing_meeting_count) { Communication::ZoomConstants::ZOOM_NON_DELETED_MEETINGS_LIMIT - 1 }
        let(:live_meeting_count) { Communication::ZoomConstants::ZOOM_LIVE_MEETINGS_LIMIT - 1 }

        it 'returns nil' do
          result = service.send(:validate_meetings_limits)
          expect(result).to be_nil
        end
      end
    end

    context 'when communication item fails to save' do
      let(:mock_response_body) do
        {
          STATUS: 'SUCCESS',
          join_url: 'https://us05web.zoom.us/j/86199917325?pwd=zSwUqGr3F3zBsFELXBV8D1eFXE0w2R.1',
          meeting_id: 86199917325,
          meeting_password: 'a5ESK4',
          request_id: 'c3e56868-d992-45a8-8a0c-fd32203dad6d'
        }
      end

      let(:mock_proxy_obj) { OpenStruct.new(body: mock_response_body) }

      before do
        allow_any_instance_of(described_class).to receive(:http_call).and_return([mock_proxy_obj, :ok])
        allow_any_instance_of(Communication::CommunicationMessage).to receive(:save).and_return(false)
      end

      it 'returns failure handler response' do
        service.instance_variable_set(:@response, mock_proxy_obj)
        fake_item = instance_double(
          'Communication::CommunicationMessage',
          save: false,
          errors: double(
            full_messages: ['Save failed'],
            messages: { base: ['Save failed'] }
          )
        )
        allow(service).to receive(:item).and_return(fake_item)

        result = service.call
        expect(result.success).to be_falsey
        expect(result.status).to eq(:unprocessable_entity)
        expect(result.item).to be(fake_item)
      end
    end

    describe '#payload' do
      it 'includes required meeting fields' do
        allow(service).to receive(:response).and_return(OpenStruct.new(body: ok_response.deep_symbolize_keys))
        result = service.send(:payload)

        expect(result).to include(:host, :meeting, :metadata)
        expect(result[:meeting][:content][:type]).to eq(Communication::ZoomConstants::MEETING_TYPE[:instant])
      end
    end

    describe '#build_meeting_created_rts_message' do
      before do
        service.instance_variable_set(:@response, OpenStruct.new(body: ok_response.deep_symbolize_keys))
      end

      it 'builds valid RTS event data structure for new channel' do
        ticket_id = ticket.display_id
        message = service.send(:build_meeting_created_rts_message, ticket_id)

        expect(message).to be_a(Hash)
        expect(message).to include(:event, :channel_type, :module_type, :module_id, :resource_type, :resource_id, :metadata)
      end

      it 'includes correct event type and channel information' do
        ticket_id = ticket.display_id
        message = service.send(:build_meeting_created_rts_message, ticket_id)

        expect(message[:event]).to eq(Communication::ZoomConstants::ZOOM_RTS_EVENT_CREATE_TYPE)
        expect(message[:channel_type]).to eq(Communication::ZoomConstants::ZOOM_CHANNEL_TYPE)
        expect(message[:module_type]).to eq(Communication::ZoomConstants::TICKET_MODULE_TYPE)
        expect(message[:module_id]).to eq(ticket_id.to_s)
        expect(message[:resource_type]).to eq(Communication::ZoomConstants::MEETING_RESOURCE_TYPE)
      end

      it 'includes correct resource_id from meeting details' do
        ticket_id = ticket.display_id
        message = service.send(:build_meeting_created_rts_message, ticket_id)

        expect(message[:resource_id]).to eq(test_meeting_id.to_s)
      end

      it 'includes correct metadata with status and actor_id' do
        ticket_id = ticket.display_id
        message = service.send(:build_meeting_created_rts_message, ticket_id)

        expect(message[:metadata]).to be_a(Hash)
        expect(message[:metadata][:status]).to eq('created')
        expect(message[:metadata][:actor_id]).to eq(User.current.id)
      end

      it 'converts ticket_id to string in module_id' do
        ticket_id = ticket.display_id
        message = service.send(:build_meeting_created_rts_message, ticket_id)

        expect(message[:module_id]).to be_a(String)
        expect(message[:module_id]).to eq(ticket_id.to_s)
      end

      it 'converts meeting_id to string in resource_id' do
        ticket_id = ticket.display_id
        message = service.send(:build_meeting_created_rts_message, ticket_id)

        expect(message[:resource_id]).to be_a(String)
        expect(message[:resource_id]).to eq(test_meeting_id.to_s)
      end

      it 'uses correct constant values from ZoomConstants' do
        ticket_id = ticket.display_id
        message = service.send(:build_meeting_created_rts_message, ticket_id)

        expect(message[:event]).to eq('created')
        expect(message[:channel_type]).to eq('zoom')
        expect(message[:module_type]).to eq('ticket')
        expect(message[:resource_type]).to eq('meeting')
      end
    end

    describe '#meeting_details' do
      it 'returns only required meeting keys' do
        service.instance_variable_set(:@response, OpenStruct.new(body: ok_response.deep_symbolize_keys))

        details = service.send(:meeting_details)
        expect(details).to include(:meeting_id, :meeting_password, :join_url)
        expect(details.keys.count).to eq(3)
      end
    end

    context 'when http_call fails' do
      let(:error_response) { Faraday::Response.new(status: 500, body: { error: 'internal error' }) }

      before do
        allow_any_instance_of(described_class).to receive(:http_call).and_return([error_response.body, :internal_server_error])
      end

      it 'logs error and returns failure response' do
        result = described_class.new(params).call
        expect(result).to be_a(Communication::CommunicationResponse)
        expect(result.success).to be_falsey
        expect(result.status).to eq(:internal_server_error)
      end
    end
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: ok_response)
  end

  def fetch_communication_obj
    Account.current.communication_channels.find_by(remote_integratable_id: test_meeting_id)
  end
end
