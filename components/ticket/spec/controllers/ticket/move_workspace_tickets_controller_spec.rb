# frozen_string_literal: true

require_relative '../../spec_helper'
require(Rails.root.join('spec/support/workspace_helper.rb'))
require(Rails.root.join('spec/support/workspaces_helper.rb'))
module Ticket
  RSpec.describe TicketsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::TicketHelper)
    include(::WorkspaceHelper)
    include(::WorkspacesHelper)
    include(::Ticket::WorkspaceHelper)

    before do
      setup
      Sidekiq::Worker.clear_all
      workspace_setup
      @it_workspace = create_workspace(name: 'IT Workspace', template_type: :it)
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets create_tickets move_tickets view_tickets])
      RoleAssignmentService::Create.new({role_hash: {role_id: test_role.id, workspace_id: @it_workspace.display_id}, user_obj: @agent}).call
      @agent.workspace_privileges.create(workspace_id: @it_workspace.display_id)
      @ticket1 = create_ticket(workspace_id: primary_workspace.display_id, requester_id: @agent.id)
      @ticket2 = create_ticket(workspace_id: primary_workspace.display_id, requester_id: @agent.id)
    end

    after do
      @ticket1&.destroy
      @ticket2&.destroy
    end

    let(:move_workspace_params) do
      { ids: ("#{@ticket1.display_id},#{@ticket2.display_id}"), workspace_id: @it_workspace.display_id }
    end

    describe 'movement of ticket to different workspace' do
      context 'with all tickets being moved successfulll' do
        it 'renders no_content response code' do
          allow(User).to receive(:current).and_return(@agent)
          allow(@agent).to receive(:privilege?).and_call_original
          allow(@agent).to receive(:privilege?).with(:move_tickets, anything).and_return(true)
          params = move_workspace_params
          Sidekiq::Testing.fake! do
            put(:move_workspace, construct_params(params))
          end
          expect(response).to have_http_status(:no_content)
          Itil::MoveWorkspace.jobs.size.should eql(1)
        end
      end
    end
  end
end
