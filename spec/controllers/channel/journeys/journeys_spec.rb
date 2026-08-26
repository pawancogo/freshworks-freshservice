# frozen_string_literal: true
require 'rails_helper'

describe Channel::Journeys::EmailNotificationsController, type: :controller do
  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  describe 'POST #trigger_notification' do
    let(:notification_type) { 1701 }
    let(:group_notification_type) { 1703 }
    let(:journey_request_ids) { '123,456' }
    let(:journey_request_params) { { type: notification_type, ids: journey_request_ids, entity_type: 'journey_request' } }
    let(:journey_request_params_with_group_type) { { type: group_notification_type, ids: journey_request_ids, entity_type: 'journey_request' } }
    let(:task_notification_type) { 1707 }
    let(:task_ids) { '789,12' }
    let(:task_params) { { type: task_notification_type, ids: task_ids, entity_type: 'task' } }
    let(:mock_journey_request) { double(:journey_request) }
    let(:mock_task) { double(:task) }

    before do
      allow(Journeys::ApiHelper).to receive(:fetch_journey_requests).and_return([mock_journey_request])
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive_message_chain(:itil_tasks, :where).and_return([mock_task])
      allow(Itil::Notifier).to receive(:send_with_sidekiq) # Updated from Notifier to Itil::Notifier
      allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(true)
    end

    context 'when entity_type is journey_request' do
      it 'calls fetch_journey_requests and sends notifications' do
        post :trigger_notification, params: journey_request_params, as: :json

        expect(response).to have_http_status(:accepted)
        expect(Journeys::ApiHelper).to have_received(:fetch_journey_requests).with(journey_request_ids, false)
        expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(:send_journey_notification, notification_type, mock_journey_request, :owner, :agent_notification?).at_least(:once)
        expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(:send_journey_notification, notification_type, mock_journey_request, :requester, :requester_notification?).at_least(:once)
      end

      it 'calls fetch_journey_requests and sends group notifications' do
        post :trigger_notification, params: journey_request_params_with_group_type, as: :json

        expect(response).to have_http_status(:accepted)
        expect(Journeys::ApiHelper).to have_received(:fetch_journey_requests).with(journey_request_ids, false)
        expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(:send_journey_notification, group_notification_type, mock_journey_request, :owner, :agent_notification?).at_least(:once)
        expect(Itil::Notifier).not_to have_received(:send_with_sidekiq).with(:send_journey_notification, group_notification_type, mock_journey_request, :requester, :requester_notification?)
      end

      it 'triggers journey unattended in group notification if flag is enabled' do
        post :trigger_notification, params: { type: Itil::EmailNotificationConstants::JRN_UNATTENDED_IN_GROUP, ids: journey_request_ids, entity_type: 'journey_request' }, as: :json

        expect(response).to have_http_status(:accepted)
        expect(Journeys::ApiHelper).to(have_received(:fetch_journey_requests).with(journey_request_ids, false))
        expect(Itil::Notifier).to(have_received(:send_with_sidekiq)
                                    .with(:send_journey_notification, Itil::EmailNotificationConstants::JRN_UNATTENDED_IN_GROUP, mock_journey_request, :owner, :agent_notification?)
                                    .at_least(:once))
        expect(Itil::Notifier).not_to(have_received(:send_with_sidekiq)
                                        .with(:send_journey_notification, Itil::EmailNotificationConstants::JRN_UNATTENDED_IN_GROUP, mock_journey_request, :requester, :requester_notification?))
      end
    end

    context 'when entity_type is task' do
      it 'calls fetch_journey_requests and sends notifications' do
        post :trigger_notification, params: task_params, as: :json

        expect(response).to have_http_status(:accepted)
        expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(:send_journey_notification, task_notification_type, mock_task, :owner, :agent_notification?).at_least(:once)
        expect(Itil::Notifier).to have_received(:send_with_sidekiq).with(:send_journey_notification, task_notification_type, mock_task, :requester, :requester_notification?).at_least(:once)
      end
    end

    context 'when entity_type is invalid' do
      it 'returns a bad request status for unknown entity_type' do
        post :trigger_notification, params: { type: notification_type, ids: '1', entity_type: 'unknown_type' }, as: :json
        expect(response).to have_http_status(:bad_request)
      end

      it 'returns a bad request status for missing entity_type' do
        post :trigger_notification, params: { type: notification_type, ids: '1' }, as: :json
        expect(response).to have_http_status(:bad_request)
      end

      it 'returns a bad request status for unknown entity_type in case validate_params is bypassed' do
        allow(@controller).to receive(:validate_params).and_return(true)
        post :trigger_notification, params: { type: notification_type, ids: '1', entity_type: 'unknown_type' }, as: :json
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'when ids are missing' do
      it 'returns a bad request status for missing ids with journey_request entity_type' do
        post :trigger_notification, params: { type: notification_type, entity_type: 'journey_request' }, as: :json
        expect(response).to have_http_status(:bad_request)
      end

      it 'returns a bad request status for missing ids with task entity_type' do
        post :trigger_notification, params: { type: notification_type, entity_type: 'task' }, as: :json
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'when entities are not set' do
      it 'does not trigger notification' do
        allow(@controller).to receive(:find_tasks).and_return(nil)

        post :trigger_notification, params: task_params, as: :json

        expect(response).to have_http_status(:accepted)
        expect(Itil::Notifier).not_to receive(:send_with_sidekiq)
      end
    end

    context 'when journeys feature is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:journeys_enabled?).and_return(false)
      end

      it 'returns a 403 forbidden status' do
        post :trigger_notification, params: journey_request_params, as: :json
        expect(response).to have_http_status(403)
      end
    end
  end
end
