# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }

  include(::Ticket::TicketsTestHelper)
  include Ticket::TicketFieldsSpecHelper
  include ControllerTestHelper
  include ClientHelper
  include UsersHelper
  include RolesHelper

  before { setup }

  def wrap_cname(params)
    { ticket: params }
  end

  before(:each) do
    stub_private_api
  end

  context 'when account mode is msp', account_mode: :msp do
    # worksapce/client setup
    let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
    let(:new_workspace) { create_client }
    let(:primary_workspace) { Workspace.primary_workspace }

    # user & rolesetup
    let(:role) { create_role(privilege_list: %w[manage_tickets move_tickets]) }
    let!(:user) { add_agent(@account, { role: role.id, user_roles_attributes: user_role_attributes, group_id: nil, workspace_info: [] }) }
    let(:user_role_attributes) do
      [
        { role_id: role.id, workspace_id: global_workspace_id, assignment_scope: User::TOKEN_MAPPING_BY_KEY[:gl] }
      ]
    end
    let(:requester) { add_new_user(@account) }

    before do
      new_workspace.workspace_users.create(user_id: requester.id)
      primary_workspace.make_current
      login_as(user)
    end

    context 'when ticket with a global nested field is moved' do
      # ticket setup
      let(:ticket) { create_ticket(workspace_id: Workspace.primary_workspace_display_id) }
      let(:move_ws_payload) { { workspace_id: new_workspace.display_id, requester_id: requester.id } }
      let(:global_nested_value) { Faker::Name.name }
      let(:global_nested_field) do
        _parent, nested = create_ticket_nested_field(
          workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
          labels: [Faker::Name.name, Faker::Name.name]
        )
        nested
      end

      before do
        ticket.ticket_additional_data[global_nested_field.prefered_ff_col] = global_nested_value
        ticket.ticket_additional_data.save
      end

      context '#move_workspace' do
        it 'should move the ticket and preserve the global nested field value' do
          Sidekiq::Testing.inline! do
            put :move_workspace, params: construct_params({ ids: [ticket.display_id] }, move_ws_payload)[:params]
          end
          expect(response).to have_http_status(:no_content)
          ticket.reload
          ticket.ticket_additional_data.reload
          expect(ticket.ticket_additional_data[global_nested_field.prefered_ff_col]).to be_eql(global_nested_value)
          expect(ticket.workspace_id).to eq(new_workspace.display_id)
        end
      end

      context '#move_ws' do
        it 'should move the ticket and preserve the global nested field value' do
          put :move_ws, params: construct_params({ id: ticket.display_id }, move_ws_payload)[:params]
          expect(response).to have_http_status(:ok)
          ticket.reload
          ticket.ticket_additional_data.reload
          expect(ticket.ticket_additional_data[global_nested_field.prefered_ff_col]).to be_eql(global_nested_value)
          expect(ticket.workspace_id).to eq(new_workspace.display_id)
        end
      end
    end
  end
end
