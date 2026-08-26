# frozen_string_literal: true

require_relative '../../../spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))

RSpec.describe Ocs::Channel::AuthorizationController, type: :controller do
  routes { Ocs::Engine.routes }
  include(::Channel::Internal::AuthHelper)
  include TicketHelper

  before do
    setup
    stub_private_api
    @controller.request.env['HTTP_AUTHORIZATION'] = auth_token
  end

  describe 'GET #show' do
    let(:valid_user_id) { @agent.id }
    let(:object_type_calendar) { 'calendar' }
    let(:unsupported_object_type) { 'unsupported_type' }

    context 'when user is found' do
      it 'calls AuthorizationService and renders response as array' do
        expect(Ocs::Services::CalendarAuthorizationService).to receive(:new).with(schedule_id: nil).and_call_original
        get :show, params: { user_id: valid_user_id, object_type: object_type_calendar }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parsed_response.class).to eq(Array)
      end

      it 'renders error for unsupported object type' do
        get :show, params: { user_id: valid_user_id, object_type: unsupported_object_type }, format: :json
        expect(response).to have_http_status(:unprocessable_entity)
        expect(parsed_response['error']).to eq("Unsupported object type: #{unsupported_object_type}")
      end
    end

    context 'when user is not found' do
      it 'renders 404' do
        get :show, params: { user_id: Faker::Number.number(digits: 4), object_type: object_type_calendar }, format: :json
        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when auth token is invalid' do
      it 'renders 401' do
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token + 'invalid'
        get :show, params: { user_id: valid_user_id, object_type: object_type_calendar }, format: :json
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context 'when object type is calendar' do
      it 'initializes CalendarAuthorizationService with correct schedule_id' do
        schedule_id = 123
        expect(Ocs::Services::CalendarAuthorizationService).to receive(:new).with(schedule_id: schedule_id).and_call_original
        get :show, params: { user_id: valid_user_id, object_type: object_type_calendar, object_id: schedule_id }, format: :json
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when object type is ticket' do
      it 'initializes TicketAuthorizationService with correct ticket_display_id' do
        ticket_display_id = create_ticket.display_id
        object_type_ticket = 'ticket'
        get :show, params: { user_id: valid_user_id, object_type: object_type_ticket, object_id: ticket_display_id }, format: :json
        expect(response).to have_http_status(:ok)
        expect(parsed_response).to match_array([ticket_display_id])
      end

      context 'when object type is ticket and object_id is nil' do
        it 'initializes TicketAuthorizationService with nil ticket_display_id' do
          object_type_ticket = 'ticket'
          expect(Ocs::Services::TicketAuthorizationService).to receive(:new).with(ticket_display_id: nil).and_call_original
          get :show, params: { user_id: valid_user_id, object_type: object_type_ticket }, format: :json
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end
end
