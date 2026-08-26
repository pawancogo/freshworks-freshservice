# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }

  include(::Ticket::TicketsTestHelper)
  include(::Ticket::TicketsPublicApiHelper)
  include(::Ticket::TicketsPrivateApiHelper)
  include WorkspaceHelper
  include RolesHelper
  include UsersHelper
  include GroupHelper

  before { setup }

  def wrap_cname(params)
    { ticket: params }
  end

  describe '#export_workspace_context' do
    before(:each) do
      stub_private_api
    end

    it 'should return primary workspace in single workspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      controller_instance = described_class.new
      expect(controller_instance.send(:export_workspace_context)).to eq(Workspace.primary_workspace)
    end

    it 'should return current_context in multi workspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      controller_instance = described_class.new
      allow(controller_instance).to receive(:current_context).and_return(Workspace.current)
      expect(controller_instance.send(:export_workspace_context)).to eq(Workspace.current)
    end
  end

  describe '#Ticket Export with export_tickets privilege' do

    before(:each) do
      stub_private_api
      Sidekiq::Worker.clear_all
    end

    it 'should not check export tickets without permission' do
      export_params = export_params_constructor
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace.primary_workspace.id, format: 'csv'))[:params]
      expect(User).to_not receive(:user_workspace_ids).with(:export_tickets)
    end

    it 'should not export tickets without privilege' do
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.primary_workspace.id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      create_ticket
      export_params = export_params_constructor
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: nil, format: 'csv'))[:params]
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 0)
    end

    it 'should not export tickets with no privileged workspace' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(User).to receive(:user_workspace_ids).with(:export_tickets).and_return([])
      export_params = export_params_constructor
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace.primary_workspace.id, format: 'csv'))[:params]
      expect(response).to have_http_status(403)
    end

    it 'should not export tickets with privilege and different workspace' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(User).to receive(:user_workspace_ids).with(:export_tickets).and_return([4])
      export_params = export_params_constructor
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: 2, format: 'csv'))[:params]
      expect(response).to have_http_status(403)
    end

    it 'should export tickets with privilege' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(User).to receive(:user_workspace_ids).with(:export_tickets).and_return([Workspace::primary_workspace.id])
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      create_ticket
      export_params = export_params_constructor
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace.primary_workspace.id, format: 'csv'))[:params]
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
    end

    it 'should export tickets with privilege and empty data_hash' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow_any_instance_of(User).to receive(:user_workspace_ids).with(:export_tickets).and_return([Workspace::primary_workspace.id])
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      create_ticket
      export_params = export_params_constructor
      export_params[:data_hash] = []
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace.primary_workspace.id, format: 'csv'))[:params]
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
    end

    it 'should export tickets with privilege and single workspace' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[manage_tickets export_tickets])
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.primary_workspace.id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
        ]
      }
      agent = add_test_esm_agent(@account, ws_info)
      log_in(agent)
      create_ticket
      export_params = export_params_constructor
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: nil, format: 'csv'))[:params]
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
    end

    it 'should export tickets with privilege and global workspace' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      allow_any_instance_of(User).to receive(:user_workspace_ids).with(:export_tickets).and_return([Workspace::primary_workspace.id])
      export_params = export_params_constructor
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, format: 'csv'))[:params]
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
    end

    it 'should export tickets with privilege with advanced data hash' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      allow_any_instance_of(User).to receive(:user_workspace_ids).with(:export_tickets).and_return([Workspace.primary_workspace.id])
      export_params = export_params_constructor
      export_params[:advanced_data_hash] = {'all':export_params[:data_hash], 'any':[]}
      export_params[:data_hash] = nil
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace.primary_workspace.id, format: 'csv'))[:params]
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
    end

    it 'should not export tickets without privileged group' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      new_group = create_group(@account)
      group_role = create_role({name: Faker::Name.name, privilege_list: [:manage_tickets]})
      add_agent_to_account(@account, {role: group_role.id, active: true, group_id: new_group.id})
      add_users_to_primary_workspace
      export_params = export_params_constructor
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace::primary_workspace.id, format: 'csv'))[:params]
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 0)
    end

    it 'should export tickets with privileged group' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      new_group = create_group(@account)
      group_role = create_role({name: Faker::Name.name, privilege_list: [:manage_tickets, :export_tickets]})
      add_agent_to_account(@account, {role: group_role.id, active: true, group_id: new_group.id})
      add_users_to_primary_workspace
      create_ticket({ status: 2 }, new_group)
      export_params = export_params_constructor
      post :export, params: construct_params(export_params, export_params.merge(workspace_id: Workspace::primary_workspace.id, format: 'csv'))[:params]
      expect(Sidekiq::Queues.jobs_by_queue['module_export'].size == 1)
    end
  end

  private

  def export_params_constructor
    {
    "date_filter": 30,
    "export_fields": {
        "workspace_name": "Workspace",
        "subject": "Subject",
        "status_name": "Status",
        "priority_name": "Priority",
        "group_name": "Group",
        "responder_name": "Agent",
        "display_id": "Ticket Id",
        "requester_name": "Requester Name",
        "requester_info": "Requester Email",
        "updated_at": "Last Updated Time"
    },
    "custom_fields": {},
    "data_hash": [
        {
            "condition": "workspace_id",
            "operator": "is",
            "value": Workspace.primary_workspace.id,
            "type": "default"
        },
        {
            "condition": "created_at",
            "operator": "is_greater_than",
            "value": "six_months",
            "type": "default"
        }
    ],
    "ticket_state_filter": "created_at",
    "advanced_data_hash": nil
}
  end
end
