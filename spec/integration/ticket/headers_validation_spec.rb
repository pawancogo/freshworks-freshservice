# frozen_string_literal: true

NON_EXISTENT_TICKET_ID = 2_147_483_647

# Request spec for API v2 ticket header validations
# Converted from freshservice_automation/spec/ESM/API_V2/Tickets/headers_validation_spec.rb
# Tests authentication, authorization, not-found, and method-not-allowed scenarios
RSpec.describe 'API v2 Tickets Headers Validation', type: :request do
  include Integration::Core::TicketApiHelper
  include Integration::UserManagement::RequesterApiHelper

  before_all do
    @account = make_account_current
    @admin_user = @account.users.find_by!(email: 'sample@freshservice.com')
  end

  let(:admin_user) { @admin_user }
  let(:headers) { json_api_headers(admin_user) }

  let(:ticket_payload) do
    {
      email: Faker::Internet.email,
      subject: "Headers validation spec #{Time.zone.now.strftime('%H%M%S')}",
      description: 'Description',
      status: 2,
      priority: 2
    }
  end

  before do
    @account.make_current
  end

  describe 'POST /api/v2/tickets' do
    context 'when Authorization header is invalid or missing' do
      it 'returns access_denied when Authorization header is invalid', testID: '61640069' do
        invalid_headers = headers.merge('Authorization' => invalid_auth_header)
        json = post_ticket_at_v2_root(headers: invalid_headers, **ticket_payload)

        expect(response).to have_http_status(:forbidden)
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end
    end

    context 'when user is a requester without create privilege' do
      it 'returns access_denied when requester tries to create a ticket', testID: '61640070' do
        requester_user = create_and_activate_requester_user(headers: headers)
        requester_headers = json_api_headers(requester_user)

        json = post_ticket_at_v2_root(headers: requester_headers, **ticket_payload)

        expect(response).to have_http_status(:forbidden)
        expect(json['code']).to eq('access_denied')
        expect(json['message']).to eq('You are not authorized to perform this action.')
      end
    end

    context 'when wrong HTTP method is used' do
      it 'returns method not allowed when PUT is used instead of POST for create', testID: '61640072' do
        json = put_ticket_at_v2_root(headers: headers, **ticket_payload)

        expect(response).to have_http_status(:method_not_allowed)
        expect(json['message']).to eq('PUT method is not allowed. It should be one of these method(s): GET, HEAD, POST')
      end
    end
  end

  describe 'GET /api/v2/tickets/:id' do
    context 'when requested resource does not exist' do
      it 'returns not found when ticket ID is invalid', testID: '61640071' do
        get_ticket(ticket_id: NON_EXISTENT_TICKET_ID, headers: headers)

        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
