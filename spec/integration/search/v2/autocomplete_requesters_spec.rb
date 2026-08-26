# frozen_string_literal: true

RSpec.describe 'Search Autocomplete Requesters', type: :request do
  include RolesHelper
  include UsersHelper

  before_all do
    @account = make_account_current
  end

  let(:headers) { {} }

  describe 'GET /api/_/search/autocomplete/requesters' do
    context 'when agent has manage_status_page_configs privilege' do
      let(:status_page_role) { create_role(privilege_list: %w[manage_status_page_configs]) }
      let(:agent) { add_test_agent(@account, role: status_page_role.id) }

      it 'allows access to requesters autocomplete', testID: 'TC-61809523' do
        headers['Authorization'] = generate_authorization_header(agent)

        get '/api/_/search/autocomplete/requesters', params: { q: 'test' }, headers: headers

        expect(response).not_to have_http_status(:forbidden)
      end
    end

    context 'helpdesk_agent field in response' do
      let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
      let(:test_agent_user) { add_test_agent(@account, email: "autocomplete_agent_#{SecureRandom.hex(4)}@example.com") }
      let(:test_requester) { add_new_user(@account, name: 'AutocompleteRequester', email: "autocomplete_req_#{SecureRandom.hex(4)}@example.com") }

      before do
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results)
          .and_return(status: 500, body: {}, headers: {})
      end

      [
        { user_type: 'agent', user_let: :test_agent_user, expected_result: true },
        { user_type: 'requester', user_let: :test_requester, expected_result: false }
      ].each do |params|
        it "returns helpdesk_agent field #{params[:expected_result]} for #{params[:user_type]}",
           testID: %w[TC-61809611 TC-61809541] do
          target_user = public_send(params[:user_let])
          headers['Authorization'] = generate_authorization_header(admin_user)

          get '/api/_/search/autocomplete/requesters', params: { q: target_user.email }, headers: headers

          expect(response).to have_http_status(:ok)
          json = JSON.parse(response.body)
          row = json['results'].find { |r| r['email'] == target_user.email }
          expect(row).to be_present
          expect(row['helpdesk_agent']).to eq(params[:expected_result])
        end
      end
    end
  end
end
