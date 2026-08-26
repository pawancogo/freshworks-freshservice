# frozen_string_literal: true

require 'spec_helper'
require(Rails.root.join('spec/support/channel/internal/auth_helper.rb'))
require(Rails.root.join('spec/support/channel/approvals/associations_helper.rb'))
module Channel
  module Approvals
    RSpec.describe AssociationsController, type: :controller, v2_controller: true do
      include ::Channel::Internal::AuthHelper
      include TicketHelper
      include Itil::ChangeHelper
      include ::Channel::Approvals::AssociationsHelper

      let(:test_ticket) { create_ticket({ status: 2 }) }
      let(:test_change) { create_change }
      let(:test_user) { add_new_user(@account) }
      let(:test_mi_ticket) { create_ticket({ticket_type: TicketConstants::MAJOR_INCIDENT }) }
      let(:post_incident_report) { FactoryBot.create(:post_incident_report, ticket_id: test_ticket.id, updated_by: test_ticket.id, workspace_id: test_ticket.workspace_id) }

      before do
        setup
        stub_private_api
        @account.make_current
        @controller.request.env['HTTP_AUTHORIZATION'] = auth_token_for(iss: 'approvals_service')
      end

      it 'fetch_tickets' do
        test_ticket
        get :tickets, params: controller_params(ids: test_ticket.id)[:params]
        expect(response).to be_successful
        expect(parsed_response).to match_json_expression(tickets_final_response(tickets: [test_ticket]))
      end

      it 'fetch_itil_changes' do
        test_change
        get :itil_changes, params: controller_params(ids: test_change.id)[:params]
        expect(response).to be_successful
        expect(parsed_response).to match_json_expression(itil_changes_final_response(itil_changes: [test_change]))
      end

      it 'fetch_users' do
        test_user
        get :users, params: controller_params(ids: test_user.id)[:params]
        expect(response).to be_successful
        expect(parsed_response).to match_json_expression(users_final_response(users: [test_user]))
      end

      it 'fetch_system_user' do
        test_user
        get :users, params: controller_params(ids: -1)[:params]
        expect(response).to be_successful
        expect(parsed_response['users'].first['id']).to eq(Account.current.system_user_from_cache.id)
      end

      it 'fetch_post_incident_reports' do
        test_ticket
        get :post_incident_reports, params: controller_params(ids: post_incident_report.id)[:params]
        expect(response).to be_successful
      end

      describe 'GET #tickets' do
        let(:ticket1) { create_ticket(account: @account) }
        let(:ticket2) { create_ticket(account: @account) }
        let(:other_account) { 12345 }
        let(:other_ticket) { create_ticket(account: other_account) }

        it 'returns tickets for valid ids' do
          get :tickets, params: { ids: "#{ticket1.id},#{ticket2.id}" }, format: :json
          expect(response).to be_successful
          expect(parsed_response['tickets'].map { |t| t['id'] }).to contain_exactly(ticket1.id, ticket2.id)
        end

        it 'does not return tickets from other accounts' do
          get :tickets, params: { ids: "#{999999}" }, format: :json
          expect(response).to be_successful
          expect(parsed_response['tickets']).to be_empty
        end
      end
    end
  end
end
