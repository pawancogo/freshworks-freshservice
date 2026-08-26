# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('spec/support/roles_helper.rb')

RSpec.describe ApiChangeManagementController, type: :controller, v2_controller: true do
  include StateFlowsHelper
  include WorkspaceTestHelper
  include ControllerTestHelper
  include RolesHelper

  setup :activate_authlogic

  context 'Change Life Cycles' do
    before_all do
      @account.reload.make_current
      @account.reload
      @account.technicians.first.make_current

      @ws1 = @account.workspaces.create(
        name: 'Workspace1', account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active],
        template_type: Workspace::TEMPLATE_TYPE[:it]
      )

      @agent_role = begin
        role_data = Helpdesk::Roles::ESM_CORE_ROLES[2]
        name_and_desc = "Agent Role #{Time.now.to_i}"
        role_args = {
          name: name_and_desc,
          description: name_and_desc,
          default: false,
          privilege_list: role_data[1],
          role_type: role_data[4],
          modules_scope: Role.get_scopes(role_data[1])
        }
        RoleCreateService.new({role_params: role_args}).call
      end
    end

    before do
      allow_any_instance_of(Workspace::Path::WebPath).to receive(:matches?).and_return(true)
      @account.reload.make_current

      setup
      stub_private_api
    end

    after(:each) do
      @account.reload.make_current
    end

    it ':used_status_list action should check in non global workspaces for used statuses' do
      gws = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      ws_info = {
        workspace_info: [
          {workspace_id: @ws1.display_id, observer_of: [], member_of: [],
            roles:[{role_id: @agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]},
          {workspace_id: gws.display_id, observer_of: [], member_of: [],
            roles:[{role_id: Role.account_admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      user = add_test_esm_agent(@account, ws_info)
      user.make_current
      @user = user
      log_in(user)

      change_status_field = @account.itil_fields.find_by("field_type = 'default_status' AND type = ?", 'Itil::ChangeField')
      status = FactoryBot.create(:itil_status, custom_field_type: 'Itil::ChangeField', custom_field_id: change_status_field.id, deleted: 0)

      state_flow = FactoryBot.build(:state_flows,
        condition_data: [{name: 'change_type', value: Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:standard], operator: 'is'}],
        state_list: [Itil::ChangeConstants::STATUS_NAMES_BY_KEY.invert[:open], Itil::ChangeConstants::STATUS_NAMES_BY_KEY.invert[:planning], status.id],
        account_id: account.id, status: StateMachine::StateFlow::STATES[:active])

      tranistion_open_to_planning = FactoryBot.build(:state_transitions,
        'state_flow_id' => state_flow.id, 'from_state' => Itil::ChangeConstants::STATUS_NAMES_BY_KEY.invert[:open],
        'to_state' => Itil::ChangeConstants::STATUS_NAMES_BY_KEY.invert[:planning],
        'entry_criteria' => nil, 'action_data' => nil, 'account_id' => account.id)

      tranistion_open_to_custom_status = FactoryBot.build(:state_transitions,
        'state_flow_id' => state_flow.id, 'from_state' => Itil::ChangeConstants::STATUS_NAMES_BY_KEY.invert[:open],
        'to_state' => status.id, 'entry_criteria' => nil, 'action_data' => nil, 'account_id' => account.id)

      state_flow.state_transitions = [tranistion_open_to_planning, tranistion_open_to_custom_status]
      state_flow.name = Faker::Name.name
      state_flow.workspace_id = @ws1.display_id
      state_flow.save!

      put(:used_status_list, params: {workspace_id: gws.display_id, format: 'json'})

      expect(response.status).to eq(200)
      response_body = JSON.parse(response.body)
      expect(response_body.keys).to include('used_status_list')
      expect(response_body['used_status_list']).to include(status.id)
    end
  end
end
