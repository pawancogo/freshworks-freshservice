# frozen_string_literal: true

require 'spec_helper'

# ApiContactsController#timeline — private requester activity timeline API.
RSpec.describe ApiContactsController, type: :controller, v2_controller: true do
  include ::UsersTestHelper
  include ::ControllerTestHelper

  before { setup }

  before_all do
    @account.reload
    @account.save
  end

  def get_user
    @account.all_contacts.where(deleted: false, blocked: false, delta: true).first
  end

  describe '#timeline' do
    let(:user) { get_user }
    let(:admin) { get_admin }
    let(:timeline_data) do
      {
        'timeline' => [
          {
            'event_type' => 'ticket_create',
            'event_timestamp' => '1710000000000',
            'event_data' => { 'display_id' => 123, 'subject' => 'Test Ticket' }
          }
        ],
        'next_page_token' => 'token123'
      }
    end
    let(:empty_timeline_data) { { 'timeline' => [] } }

    def ticket_activity(display_id, timestamp: '1710000000000', action: 'ticket_create')
      {
        'action' => action,
        'timestamp' => timestamp,
        'content' => {
          'properties' => { 'display_id' => display_id, 'id' => display_id, 'human_display_id' => "INC-#{display_id}" }
        },
        'object' => { 'id' => display_id }
      }
    end

    def journey_activity(display_id, timestamp: '1710000000000')
      {
        'action' => 'journey_request_entity_create',
        'timestamp' => timestamp,
        'content' => {
          'properties' => { 'display_id' => display_id, 'human_display_id' => "JNY-#{display_id}" }
        },
        'object' => { 'id' => display_id }
      }
    end

    before do
      login_as(admin)
      stub_private_api
    end

    context 'controller wiring' do
      let(:base_service) { instance_double(FreshpipeServices::BaseService) }

      before do
        allow(FreshpipeServices::BaseService).to receive(:new).and_return(base_service)
        allow(base_service).to receive(:from_consumer).and_return(timeline_data)
      end

      it 'returns timeline data successfully' do
        expect(base_service).to receive(:from_consumer).with(
          :activity_serv, :requester, hash_including(object_id: satisfy { |v| v.to_i == user.id })
        ).and_return(timeline_data)

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
        res = JSON.parse(response.body)
        expect(res['timeline']).to be_an(Array)
        expect(res['timeline'].first['event_type']).to eq('ticket_create')
        expect(res['next_page_token']).to eq('token123')
      end

      it 'passes optional parameters to the service' do
        since_time = '1700000000000'
        before_time = '1710000000000'
        type = ['ticket']
        next_page_token = 'token456'

        expect(base_service).to receive(:from_consumer).with(
          :activity_serv, :requester, hash_including(
            since: since_time,
            before: before_time,
            type: type,
            start_token: next_page_token
          )
        ).and_return(timeline_data)

        get :timeline, params: {
          id: user.id,
          since: since_time,
          before: before_time,
          type: type,
          next_page_token: next_page_token
        }, format: :json

        assert_response(200)
      end

      it 'forwards all required consumer arguments including account and agent' do
        expect(base_service).to receive(:from_consumer).with(
          :activity_serv,
          :requester,
          hash_including(
            object_type: :requester,
            object_id: satisfy { |v| v.to_i == user.id },
            account_id: @account.id,
            agent: kind_of(User)
          )
        ).and_return(timeline_data)

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
      end

      it 'defaults since to approximately one year ago when since is not provided' do
        one_year_ago_ms = (1.year.ago.utc.to_f * 1000).to_i

        expect(base_service).to receive(:from_consumer).with(
          :activity_serv,
          :requester,
          hash_including(since: be_within(60_000).of(one_year_ago_ms))
        ).and_return(timeline_data)

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
      end

      it 'defaults before to approximately current time when before is not provided' do
        now_ms = (Time.now.utc.to_f * 1000).to_i

        expect(base_service).to receive(:from_consumer).with(
          :activity_serv,
          :requester,
          hash_including(before: be_within(60_000).of(now_ms))
        ).and_return(timeline_data)

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
      end

      it 'omits type from consumer args when type param is not provided' do
        expect(base_service).to receive(:from_consumer).with(
          :activity_serv,
          :requester,
          hash_including(type: nil)
        ).and_return(timeline_data)

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
      end

      it 'forwards multiple type filter values to the consumer' do
        type = %w[ticket document_template]

        expect(base_service).to receive(:from_consumer).with(
          :activity_serv,
          :requester,
          hash_including(type: type)
        ).and_return(timeline_data)

        get :timeline, params: { id: user.id, type: type }, format: :json

        assert_response(200)
      end

      it 'returns an empty timeline when the service returns no activities' do
        allow(base_service).to receive(:from_consumer).and_return(empty_timeline_data)

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
        res = JSON.parse(response.body)
        expect(res['timeline']).to eq([])
      end

      it 'raises Result::Error when service returns nil' do
        allow(base_service).to receive(:from_consumer).and_return(nil)

        expect do
          get :timeline, params: { id: user.id }, format: :json
        end.to raise_error(Result::Error, 'Error from Hypertrail Service or Transformer') do |error|
          expect(error.code).to eq(:service_unavailable)
        end
      end

      it 'loads the requester from the id param' do
        expect(base_service).to receive(:from_consumer).with(
          :activity_serv,
          :requester,
          hash_including(object_id: satisfy { |v| v.to_i == user.id })
        ).and_return(timeline_data)

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
      end

      it 'invokes set_locale before processing timeline' do
        expect(controller).to receive(:set_locale).and_call_original

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
      end

    end

    context 'with hypertrail enrichment' do
      before do
        FakeHypertrailService.reset!
        stub_request(:any, /hypertrail-staging\.freshworksapi\.com/).to_rack(FakeHypertrailService)
        stub_request(:any, /freshservice\.ms\.us-east-1\.edge/).to_rack(FakeJourneyService)
        allow(Journeys::ApiHelper).to receive(:build_client_headers).and_return({})
      end

      it 'enriches ticket activity through RequesterTimelineTransformer' do
        ticket = FactoryBot.create(:ticket,
                                   account_id: @account.id,
                                   requester_id: user.id,
                                   subject: 'Controller timeline ticket')
        FakeHypertrailService.activities = [ticket_activity(ticket.display_id)]

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
        res = JSON.parse(response.body)
        expect(res['timeline'].size).to eq(1)
        data = res['timeline'].first['event_data']
        expect(data['display_id']).to eq(ticket.display_id)
        expect(data['subject']).to eq('Controller timeline ticket')
        expect(data['has_access']).to be(true)
        expect(data['deleted']).to be_falsey
      end

      it 'returns deleted ticket event data when ticket does not exist' do
        FakeHypertrailService.activities = [ticket_activity(999_999)]

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
        data = JSON.parse(response.body)['timeline'].first['event_data']
        expect(data['has_access']).to be(false)
        expect(data['deleted']).to be(true)
        expect(data['display_id']).to eq(999_999)
      end

      it 'enriches journey activity when journey exists and agent has access' do
        allow_any_instance_of(User).to receive(:privilege?).and_call_original
        allow_any_instance_of(User).to receive(:privilege?).with(:view_journey_requests).and_return(true)
        FakeHypertrailService.activities = [journey_activity(50)]

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
        entry = JSON.parse(response.body)['timeline'].first
        expect(entry['event_type']).to eq('journey_create')
        expect(entry['event_data']['display_id']).to eq(50)
        expect(entry['event_data']['title']).to eq('Timeline Integration Journey')
        expect(entry['event_data']['has_access']).to be(true)
      end

      it 'returns deleted journey event data when journey does not exist in API' do
        FakeHypertrailService.activities = [journey_activity(99_999)]

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
        data = JSON.parse(response.body)['timeline'].first['event_data']
        expect(data['has_access']).to be(false)
        expect(data['deleted']).to be(true)
        expect(data['display_id']).to eq(99_999)
      end

      it 'filters unsupported hypertrail action types from the timeline response' do
        ticket = FactoryBot.create(:ticket,
                                   account_id: @account.id,
                                   requester_id: user.id,
                                   subject: 'Supported ticket')
        unsupported_activity = {
          'action' => 'unsupported_action',
          'timestamp' => '1710000000000',
          'content' => { 'properties' => { 'id' => 999 } },
          'object' => { 'id' => 999 }
        }
        FakeHypertrailService.activities = [ticket_activity(ticket.display_id), unsupported_activity]

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
        timeline = JSON.parse(response.body)['timeline']
        expect(timeline.size).to eq(1)
        expect(timeline.first['event_type']).to eq('ticket_create')
      end

      it 'returns next_page_token extracted from hypertrail links' do
        ticket = FactoryBot.create(:ticket,
                                   account_id: @account.id,
                                   requester_id: user.id,
                                   subject: 'Pagination ticket')
        FakeHypertrailService.activities = [ticket_activity(ticket.display_id)]
        FakeHypertrailService.links = [{ 'href' => 'start_token=next-cursor-abc' }]

        get :timeline, params: { id: user.id }, format: :json

        assert_response(200)
        res = JSON.parse(response.body)
        expect(res['next_page_token']).to eq('next-cursor-abc')
        expect(res['timeline'].size).to eq(1)
      end

      it 'raises Result::Error when hypertrail returns an error response' do
        FakeHypertrailService.status_code = 500

        expect do
          get :timeline, params: { id: user.id }, format: :json
        end.to raise_error(Result::Error, 'Error from Hypertrail Service or Transformer')
      ensure
        FakeHypertrailService.status_code = 200
      end
    end
  end
end
