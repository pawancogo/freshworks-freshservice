# frozen_string_literal: true
require 'spec_helper'

class MockService
  attr_reader :logger, :user_agent

  def initialize
    @logger = Logger.new(STDOUT)
    @user_agent = 'MockUserAgent'
  end
end

RSpec.describe IntegrationServices::Services::OfficeCalendar::OperationsResource do
  let(:service) { MockService.new }
  let(:service) { described_class.new(MockService.new) }
  let(:server_url) { 'https://graph.microsoft.com/v1.0/me' }
  let(:response_body) { { id: '100', status: 'success' }.to_json }
  let(:http_response) { instance_double('HTTP Response', body: response_body, status: 201, env: {}) }
  let(:http_response200) { instance_double('HTTP Response', body: response_body, status: 200, env: {}) }
  let(:resource) { described_class.new(service) }

  before do
    allow(resource).to receive(:server_url).and_return(server_url)
    allow(resource).to receive(:http_post).and_return(http_response)
    allow(resource).to receive(:http_patch).and_return(http_response200)
    allow(http_response).to receive(:body).and_return(response_body)
  end

  describe '#create_event' do
    let(:common_payload) do
      {
        subject: 'Meeting Subject',
        description: 'Meeting Description',
        url: 'https://sandeep.freshservice.com/',
        start_time: Time.zone.now,
        end_time: Time.zone.now + 1.hour,
        time_zone: 'Pacific Time (US & Canada)'
      }
    end

    context 'when the payload is for a general meeting' do
      let(:payload) { common_payload.merge(attendee: 'attendee@example.com') }

      it 'sends a request to create an event with the correct body' do
        expected_body = service.send(:build_http_body, payload).to_json

        expect(resource).to receive(:http_post).with("#{server_url}/events", expected_body).and_return(http_response)
        expect(resource).to receive(:process_response).with(http_response, 201).and_call_original

        resource.create_event(payload)
      end
    end

    context 'when the payload is for a cab meeting' do
      let(:payload) { common_payload.merge(type: 'cab_meeting', attendee: ['attendee1@example.com', 'attendee2@example.com']) }

      it 'sends a request to create an event without a URL and with multiple attendees' do
        expected_body = service.send(:build_http_body, payload).to_json

        expect(resource).to receive(:http_post).with("#{server_url}/events", expected_body).and_return(http_response)
        expect(resource).to receive(:process_response).with(http_response, 201).and_call_original

        resource.create_event(payload)
      end
    end

    context 'when the payload has a custom reminder time' do
      let(:payload) { common_payload.merge(attendee: 'attendee@example.com', reminder: 30) }

      it 'sends a request to create an event with the custom reminder time' do
        expected_body = service.send(:build_http_body, payload).to_json

        expect(resource).to receive(:http_post).with("#{server_url}/events", expected_body).and_return(http_response)
        expect(resource).to receive(:process_response).with(http_response, 201).and_call_original

        resource.create_event(payload)
      end
    end

    context 'when the payload has a reminder time of 0' do
      let(:payload) { common_payload.merge(attendee: 'attendee@example.com', reminder: 0) }

      it 'sends a request to create an event with reminders turned off' do
        expected_body = service.send(:build_http_body, payload).to_json

        expect(resource).to receive(:http_post).with("#{server_url}/events", expected_body).and_return(http_response)
        expect(resource).to receive(:process_response).with(http_response, 201).and_call_original

        resource.create_event(payload)
      end
    end

    context 'when the dismiss_reminder is set to true' do
      integrated_resources = FactoryBot.build(:integrated_resource,
                                            installed_application_id: '27',
                                            account_id: 1,
                                            remote_integratable_id: 37707917,
                                            local_integratable_id: 12345,
                                            local_integratable_type: 'Helpdesk::Ticket')
      integrated_resources.save!
      let(:payload) { common_payload.merge(attendee: 'attendee@example.com', integrated_resource: integrated_resources) }
      it 'sends a request to create an event with reminders turned off' do
        expected_body = service.send(:build_http_body, payload, true).to_json
        expect(resource).to receive(:http_patch).with("#{server_url}/events/37707917", expected_body).and_return(http_response200)
        expect(resource).to receive(:process_response).with(http_response200, 200).and_call_original

        resource.update_event(payload, true)
      end
    end

    context 'when the payload does not include an attendee' do
      let(:payload) { common_payload }

      it 'sends a request to create an event without attendees' do
        expected_body = service.send(:build_http_body, payload).to_json

        expect(resource).to receive(:http_post).with("#{server_url}/events", expected_body).and_return(http_response)
        expect(resource).to receive(:process_response).with(http_response, 201).and_call_original

        resource.create_event(payload)
      end
    end
  end

  describe '#meeting_timings' do
    let(:meetings_payload) do
      {
        start_date_time: Time.zone.now,
        end_date_time: Time.zone.now + 1.hour,
        time_zone: 'Pacific Time (US & Canada)',
        msp_enabled: false,
        requester: 'attendee@example.com'
      }
    end

    context 'when dismiss reminder is set to true' do
      it 'sends a request to meeting_timings with msp_enabled' do
        expected_body = service.send(:build_find_meetings_body, meetings_payload).to_json
        allow(resource).to receive(:http_post).and_return(http_response200)
        expect(resource).to receive(:http_post).with("#{server_url}/findMeetingTimes", expected_body).and_return(http_response200)
        expect(resource).to receive(:process_response).with(http_response200, 200).and_call_original

        resource.meeting_timings(meetings_payload)
      end
    end
  end
end
