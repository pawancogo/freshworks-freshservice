# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Search::V2::TicketsController, type: :controller do
  setup :activate_authlogic

  include TicketHelper
  include UsersHelper
  include WorkspaceTestHelper

  before do
    log_in(@agent)
  end

  let(:ticket) { create_ticket }

  describe 'GET #index' do
    describe '#requester' do
      let(:requester) { add_new_user(@account) }
      let(:ticket) { create_ticket(requester_id: requester.id) }

      before do
        allow_any_instance_of(Search::V2::TicketsController).to receive(:search_users).and_return([requester.id])
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::V2::PaginationWrapper.new([ticket], { total_entries: 1 }))
      end

      it 'returns tickets of given requester' do
        get :index, params: { search_field: 'requester', term: Faker::Name.name }, format: :json
        expect(response).to have_http_status(:success)
        expect(parsed_response['results'][0]['requester_name']).to eq(requester.name)
      end
    end

    describe '#display_id' do
      before do
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::V2::PaginationWrapper.new([ticket], { total_entries: 1 }))
      end

      it 'returns ticket of given display_id' do
        get :index, params: { search_field: 'display_id', term: ticket.display_id }, format: :json
        expect(response).to have_http_status(:success)
        expect(parsed_response['results'][0]['display_id']).to eq(ticket.display_id)
      end
    end

    describe '#subject' do
      before do
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::V2::PaginationWrapper.new([ticket], { total_entries: 1 }))
      end

      it 'returns ticket of given subject' do
        get :index, params: { search_field: 'subject', term: ticket.subject }, format: :json
        expect(response).to have_http_status(:success)
        expect(parsed_response['results'][0]['subject']).to eq(ticket.subject)
      end
    end

    context 'when workspace_ids are present' do
      before do
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::V2::PaginationWrapper.new([ticket], { total_entries: 1 }))
      end

      it 'returns ticket of given workspace_ids' do
        get :index, params: { search_field: 'display_id', term: ticket.display_id, workspace_ids: '2' }, format: :json
        expect(response).to have_http_status(:success)
        expect(parsed_response['results'][0]['display_id']).to eq(ticket.display_id)
      end
    end

    context 'when user does not have access to given workspace' do
      context 'when user does not have access to one of the workspace_ids' do
        let(:user_ws_ticket) { create_ticket(workspace_id: test_workspace.display_id) }
        let(:test_workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false) }

        before do
          role = @account.roles.find_by(name: 'IT Supervisor')
          ws_info = {
            workspace_info: [
              { workspace_id: test_workspace.display_id, observer_of: [], name: Faker::Name.name, active: 1, member_of: [], role_ids: [role.id], roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
            ]
          }
          new_agent = add_test_agent(@account, ws_info)
          log_in(new_agent)
        end

        before do
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::V2::PaginationWrapper.new([user_ws_ticket], { total_entries: 1 }))
        end

        it 'returns ticket from user accessible workspace' do
          get :index, params: { search_field: 'display_id', term: ticket.display_id, workspace_ids: "#{Workspace.primary_workspace.display_id},#{test_workspace.display_id}" }, format: :json
          expect(response).to have_http_status(:success)
          expect(parsed_response['results'].count).to eq(1)
          expect(parsed_response['results'][0]['display_id']).to eq(user_ws_ticket.display_id)
        end
      end

      context 'when user does not have access to any of the workspace_ids' do
        let(:test_workspace) { create_workspace(state: Workspace::WORKSPACE_STATE[:active], primary: false) }

        before do
          role = @account.roles.find_by(name: 'IT Supervisor')
          ws_info = {
            workspace_info: [
              { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], name: Faker::Name.name, active: 1, member_of: [], role_ids: [role.id], roles: [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }
            ]
          }
          new_agent = add_test_agent(@account, ws_info)
          log_in(new_agent)
          allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(Search::V2::PaginationWrapper.new([], { total_entries: 0 }))
        end

        it 'returns empty results' do
          get :index, params: { search_field: 'display_id', term: ticket.display_id, workspace_ids: "#{test_workspace.display_id}" }, format: :json
          expect(response).to have_http_status(:success)
          expect(parsed_response['results']).to be_empty
        end
      end
    end
  end
end
