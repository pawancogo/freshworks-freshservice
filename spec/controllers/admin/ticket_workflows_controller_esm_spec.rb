# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Admin::TicketWorkflowsController do
  include TicketHelper
  include WorkflowsHelper
  include Itil::Action
  include WorkspaceHelper
  include Itil::ChangeHelper

  setup :activate_authlogic

  before_all do
    ActsAsTenant.current_tenant = Account.current
    Account.current.features.workflow.create
  end

  before(:each) do
    login_admin
  end

  context 'ESM enabled workflow exection cases' do
    before_all do
      map_default_sla
    end

    before(:each) do
      Account.current.all_workflows.destroy_all
      Account.current.ticket_fields.custom_fields.destroy_all
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
    end

    def workflow_hash(workspace_id)
      {
        name: 'Set impact as high when', description: 'testing', workspace_id: workspace_id,
        status: Workflow::STATES[:active], position: nil, module_id: 1,
        additional_config: { 1 => { c: '1', r: '1'}, 40002 => { c: '2', r: '1' } },
        events: [
          {
            wf_node: 1, data: {
              performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"},
              events: ["name": 'ticket_action', "value": 'update']
            },
            flow: {1 => 40002}, label: 'State impact', workspace_id: workspace_id,
            nodes: [
              action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
            ]
          }
        ]
      }
    end

    def fetch_primary_workspace
      Account.current.workspaces.primary_workspace
    end

    def fetch_global_workspace
      Account.current.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    def map_default_sla
      sla_policy = Account.current.sla_policies.ticket_default
      global_workspace = fetch_global_workspace.make_current
      sla_policy.workspace_id = global_workspace.display_id
      sla_policy.save
      Workspace.reset_current
    end

    it 'should test global workflow execution with local workspace ticket' do
      global_workspace = fetch_global_workspace
      create_consolidated_workflow(workflow_hash(global_workspace.display_id))

      ticket = create_ticket({workspace_id: fetch_primary_workspace.display_id})

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.urgency = TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]
        ticket.save
      end

      expect(ticket.reload.impact).to be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      ticket.destroy
    end

    it 'should test local workflow execution with same workspace ticket' do
      primary_workspace = fetch_primary_workspace
      create_consolidated_workflow(workflow_hash(primary_workspace.display_id))

      ticket = create_ticket({workspace_id: primary_workspace.display_id})

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.urgency = TicketConstants::URGENCY_KEYS_BY_TOKEN['high']
        ticket.save
      end

      expect(ticket.reload.impact).to be_eql(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      ticket.destroy
    end

    it 'should test local workflow execution with different workspace ticket' do
      primary_workspace = fetch_primary_workspace
      create_consolidated_workflow(workflow_hash(primary_workspace.display_id))
      local_workspace = create_workspaces

      ticket = create_ticket({workspace_id: local_workspace.display_id})

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.urgency = TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]
        ticket.save
      end

      expect(!ticket.reload.impact.eql?(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])).to eq(true)
      ticket.destroy
    end

    it 'should fail with same name in same workspace' do
      primary_workspace = fetch_primary_workspace
      workflow1 = create_workflow_with_description({name: 'test1', description: 'abcd1', status: Workflow::STATES[:active], module_id: 1,
                                                    workspace_id: primary_workspace.display_id})
      workflow1.save
      put :publish , format: :json, params: { id: workflow1.id, token: workflow1.updated_at.to_i}
      put :activate_deactivate,  params: {wf_base: {status: Workflow::STATES[:active]}, id: workflow1.id}
      expect do
        workflow2 = create_workflow_with_description({name: 'test1', description: 'abcd2', status: Workflow::STATES[:active], module_id: 1,
                                                      workspace_id: primary_workspace.display_id})
        workflow2.save
      end.to raise_error
    end

    it 'should success with same name in different module' do
      primary_workspace = fetch_primary_workspace
      workflow1 = create_workflow_with_description({name: 'test1', description: 'abcd1', status: Workflow::STATES[:active], module_id: 1,
                                                    workspace_id: primary_workspace.display_id})
      workflow1.save
      put :publish , format: :json, params: { id: workflow1.id, token: workflow1.updated_at.to_i}
      put :activate_deactivate,  params: {wf_base: {status: Workflow::STATES[:active]}, id: workflow1.id}
      expect do
        workflow2 = create_workflow_with_description({name: 'test1', description: 'abcd2', status: Workflow::STATES[:active], module_id: 2,
                                                      workspace_id: primary_workspace.display_id})
        workflow2.save
      end.not_to raise_error
    end

    it 'should test workspace changed event in workflow' do
      global_workspace = fetch_global_workspace
      primary_workspace = fetch_primary_workspace
      local_workspace = create_workspaces
      global_workflow_params = {
        name: 'Global Workflow', description: 'testing', workspace_id: global_workspace.display_id,
        status: Workflow::STATES[:active], position: nil, module_id: 1,
        additional_config: { 1 => { c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [
          {
            wf_node: 1, data: {
              performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"},
              events: ["name": 'ticket_action', "value": 'update']
            },
            flow: {1 => 20001, 20001 => {1 => 40001}}, label: 'State impact', workspace_id: global_workspace.display_id,
            nodes: [
              filter_hash(20001, :any, 'ticket', 'workspace_id', 'includes_any', [primary_workspace.display_id.to_s], Faker::Lorem.sentence(word_count: 1)),
              action_hash(40001, 'ticket', 'Assign workspace as', 'workspace_id', local_workspace.display_id)
            ]
          }
        ]
      }

      create_consolidated_workflow(global_workflow_params)
      create_consolidated_workflow(workflow_hash(local_workspace.display_id))

      ticket = create_ticket({workspace_id: primary_workspace.display_id})

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.urgency = TicketConstants::URGENCY_KEYS_BY_TOKEN[:high]
        ticket.save
      end

      ticket.reload
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      expect(ticket.workspace_id).to eq(local_workspace.display_id)
      ticket.destroy
    end

    # cases written to cover lines starts here.
    it 'clone workflow' do
      global_workspace = fetch_global_workspace
      workflow = create_consolidated_workflow(workflow_hash(global_workspace.display_id))

      post :clone_workflow, format: :json, params: { name: "Copy of #{workflow.name}", description: '', id: workflow.id, workspace_id: global_workspace.display_id }
      expect(response.status).to eq(200)
    end

    it 'clone workflow with has_v1_api' do
      allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
      allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
      global_workspace = fetch_global_workspace
      workflow = create_consolidated_workflow(workflow_hash(global_workspace.display_id))
      additional_config = workflow.additional_config || {}
      additional_config[:has_v1_api] = true
      workflow.additional_config = additional_config
      workflow.save!
      post :clone_workflow, format: :json, params: { name: "Copy of #{workflow.name}", description: '', id: workflow.id, workspace_id: global_workspace.display_id }
      expect(response.status).to eq(200)
    end

    it 'clone workflow without has_v1_api' do
      allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
      allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
      global_workspace = fetch_global_workspace
      workflow = create_consolidated_workflow(workflow_hash(global_workspace.display_id))
      workflow.additional_config.delete(:has_v1_api) if workflow.additional_config&.dig(:has_v1_api).present?
      workflow.save!
      post :clone_workflow, format: :json, params: { name: "Copy of #{workflow.name}", description: '', id: workflow.id, workspace_id: global_workspace.display_id }
      expect(response.status).to eq(200)
    end

    it 'clone workflow without additional config' do
      allow_any_instance_of(Account).to receive(:api_v1_deprecated_wf_feature?).and_return(true)
      allow_any_instance_of(Account).to receive(:api_v1_restricted?).and_return(false)
      global_workspace = fetch_global_workspace
      workflow = create_consolidated_workflow(workflow_hash(global_workspace.display_id))
      workflow.additional_config = nil
      workflow.save!
      post :clone_workflow, format: :json, params: { name: "Copy of #{workflow.name}", description: '', id: workflow.id, workspace_id: global_workspace.display_id }
      expect(response.status).to eq(200)
    end

    it 'test task fields in wf Automation definition' do
      primary_workspace = fetch_primary_workspace
      primary_workspace.make_current
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:current_account).and_return(Account.current)
      result = wf_automation_obj.safe_send(:task_fields, :ticket)

      expect(result.present?).to eq(true)
      Workspace.reset_current
    end

    it 'test reader choices in wf Automation definition' do
      global_workspace = fetch_global_workspace
      global_workspace.make_current
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      Account.current.features.cmdb.create
      result = wf_automation_obj.safe_send(:reader_choices)

      expect(result.present?).to eq(true)
      Workspace.reset_current
    end

    describe 'Parallel Approvals' do
      it 'Should fetch init data for send_email_to action' do
        data = { actions: [{ name: 'send_email_to', email_to: @agent.id.to_s }] }
        data2 = { actions: [{ name: 'send_email_to', email_to: { 'user': @agent.id.to_s } }] }
        obj = Object.new.extend(Va::WfAutomationDefinition)
        allow(obj).to receive(:module_type).and_return(:ticket)
        allow(obj).to receive(:current_account).and_return(Account.current)
        obj.safe_send(:add_approver_data, data)
        obj.safe_send(:add_approver_data, data2)
        expect(data[:actions].first[:init_data].first[:id]).to eq(@agent.id)
      end

      context 'Config cases - new action addition' do
        before(:each) do
          primary_workspace = fetch_primary_workspace
          primary_workspace.make_current
          @wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition).extend(Itil::RouteHelper)
          allow(@wf_automation_obj).to receive(:current_account).and_return(Account.current)
          allow(@wf_automation_obj).to receive(:t).and_return('test')
          allow(@wf_automation_obj).to receive(:msp_content_change).and_return('test')
          allow(@wf_automation_obj).to receive(:department_search_enabled?).and_return(Account.current.department_search_enabled?)
          allow(@wf_automation_obj).to receive(:module_type).and_return('ticket')
        end

        after(:each) do
          Workspace.reset_current
          Account.current.clear_parallel_approvals!
        end

        it 'Should validate the send_approval_mail config infos' do
          Account.current.clear_parallel_approvals!
          ticket_result = @wf_automation_obj.safe_send(:ticket_actions_def)
          expect(ticket_result.count >= 33).to eq(true)

          allow(@wf_automation_obj).to receive(:module_type).and_return('change')
          change_result = @wf_automation_obj.safe_send(:change_actions_def)
          expect(change_result.count >= 24).to eq(true)
        end

        it 'Should get approval groups meta in the info' do
          res = @wf_automation_obj.safe_send(:send_approval_mail)
          expect(res.dig(:meta, :group)).to eq(false)
          res = @wf_automation_obj.safe_send(:send_approval_mail_change)
          expect(res.dig(:meta, :group)).to eq(false)

          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          res = @wf_automation_obj.safe_send(:send_approval_mail)
          expect(res.dig(:meta, :group)).to eq(true)
          expect(res.dig(:meta, :proceed_when_types).keys).to eq([1, 2, 3, 4, 5])
          expect(res.dig(:meta, :chain_rules).keys).to eq([1, 2, 3, 4])

          res = @wf_automation_obj.safe_send(:send_approval_mail_change)
          expect(res.dig(:meta, :group)).to eq(true)
          expect(res.dig(:meta, :chain_rules).keys).to eq([1, 2, 3, 4])
        end
      end

      context 'node_info response and approval grouping cases' do
        before(:each) do
          @workflow = create_workflow({ account_id: @account.id, module_id: 1,
                                        additional_config: { 1 => { c: '1', r: '1' }, 40_001 => { c: '2', r: '1' } } }).reload
          @workflow.status = Workflow::STATES[:active]
          @workflow.position = 1
          @workflow.save!
          event = create_event(
            { wf_node: 1, label: 'Ticket is updated', flow: { 1 => 40_001 },
              data: { events: [{ name: 'ticket_action', value: 'update' }] } }, @workflow.id
          )
          @node = create_node(
            { label: 'Send approval mail', wf_node: 40_001, flow: {},
              data: { target: 'ticket', actions: [{ name: 'send_approval_mail', value: [@agent.id.to_s], approval_type: '2' }] }, additional_config: { type: 1 } }, event.id
          )
        end

        it 'should get the init data for new and old format' do
          @node.data[:actions] << new_format_sample
          @node.save!
          allow_any_instance_of(Account).to receive(:er_wf_orc_cred_fields?).and_return(true)
          get :node_info, format: :json, params: { id: @workflow.id, wf_node: @node.wf_node, stage_id: 1 }
          old_format = JSON.parse(response.stream.instance_variable_get('@buf').first)['item']['data']['actions'].first
          new_format = JSON.parse(response.stream.instance_variable_get('@buf').first)['item']['data']['actions'].last
          expect(new_format['init_data'].first['id']).to be_eql(@agent.id)
          expect(old_format['init_data'].first['id']).to be_eql(@agent.id)
        end

        it 'should not get the init data if users not present' do
          @node.data[:actions].first[:value] = ['0']
          sample_data = new_format_sample
          sample_data[:value].reject! { |item| item[:type] == 'user_data' }
          @node.data[:actions] << sample_data
          @node.save!
          get :node_info, format: :json, params: { id: @workflow.id, wf_node: @node.wf_node, stage_id: 1 }
          old_format = JSON.parse(response.stream.instance_variable_get('@buf').first)['item']['data']['actions'].first
          new_format = JSON.parse(response.stream.instance_variable_get('@buf').first)['item']['data']['actions'].last
          expect(new_format['init_data']).to be_nil
          expect(old_format['init_data']).to be_nil
        end

        it 'should group approval data in the api response' do
          @node.data[:actions].first[:value] = ['0']
          sample_data = new_format_sample
          sample_data[:value].reject! { |item| item[:type] == 'user_data' }
          @node.data[:actions] << sample_data
          @node.save!
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          get :node_info, format: :json, params: { id: @workflow.id, wf_node: @node.wf_node, stage_id: 1 }
          response = JSON.parse(@response.stream.instance_variable_get('@buf').first)['item']['data']['actions']
          expect(response.count).to be_eql(1)
          expect(response.first['name']).to be_eql('request_for_approval')
        ensure
          Account.current.clear_parallel_approvals!
        end

        it 'should test the approval grouping' do
          obj = Object.new.extend(Workflow::ControllerMethods)

          data = {
            actions: [
              { name: 'send_approval_mail', value: [1] },
              { name: 'send_approval_mail', value: [2] },
              { name: 'send_approval_mail', value: [5] },
              { name: 'approval_chain_rule', value: '1'}
            ]
          }
          res = obj.safe_send(:group_approval_data, data.dup)
          expect(res.count).to eq(1)
          appr_index = res.find_index { |action| action['name'] == 'request_for_approval' }
          expect(appr_index).to eq(0)
          expect(res[appr_index]['group'].count).to eq(3)
          expect(res[appr_index]['approval_chain_rule']).to eq('1')

          data = {
            actions: [
              { name: 'update_status', value: [3] },
              { name: 'assign_ticket', value: [4] },
              { name: 'assign_ticket', value: [6] }
            ]
          }
          res = obj.safe_send(:group_approval_data, data.dup)
          expect(res).to be_nil

          data = {
            actions: [
              { name: 'update_status', value: [3] },
              { name: 'assign_ticket', value: [4] },
              { name: 'send_approval_mail', value: [2] },
              { name: 'send_approval_mail', value: [5] },
              { name: 'assign_ticket', value: [6] }
            ]
          }
          res = obj.safe_send(:group_approval_data, data.dup)
          expect(res.count).to eq(4)
          appr_index = res.find_index { |action| action['name'] == 'request_for_approval' }
          expect(appr_index).to eq(2)
          expect(res[appr_index]['group'].count).to eq(2)

          data = {
            actions: [
              { name: 'update_status', value: [3] },
              { name: 'send_approval_mail', value: [1] },
              { name: 'assign_ticket', value: [4] },
              { name: 'send_approval_mail', value: [2] },
              { name: 'send_approval_mail', value: [5] },
              { name: 'assign_ticket', value: [6] },
              { name: 'send_approval_mail', value: [5] }
            ]
          }
          res = obj.safe_send(:group_approval_data, data.dup)
          expect(res.count).to eq(4)
          appr_index = res.find_index { |action| action['name'] == 'request_for_approval' }
          expect(appr_index).to eq(3)
          expect(res[appr_index]['group'].count).to eq(4)

          data = {
            actions: [
              { name: 'update_status', value: [3] },
              { name: 'send_approval_mail', value: [1] },
              { name: 'assign_ticket', value: [4] },
              { name: 'assign_ticket', value: [6] }
            ]
          }
          res = obj.safe_send(:group_approval_data, data.dup)
          expect(res.count).to eq(4)
          appr_index = res.find_index { |action| action['name'] == 'request_for_approval' }
          expect(appr_index).to eq(1)
          expect(res[appr_index]['group'].count).to eq(1)

          data = {
            actions: [
              { name: 'send_approval_mail', value: [1] },
              { name: 'update_status', value: [3] },
              { name: 'assign_ticket', value: [4] },
              { name: 'assign_ticket', value: [6] }
            ]
          }
          res = obj.safe_send(:group_approval_data, data.dup)
          expect(res.count).to eq(4)
          appr_index = res.find_index { |action| action['name'] == 'request_for_approval' }
          expect(appr_index).to eq(0)
          expect(res[appr_index]['group'].count).to eq(1)
        end

        def new_format_sample
          { name: 'send_approval_mail',
            email_from: '3',
            approval_type: '3',
            group_name: 'test',
            value: [{ type: 'const_users', value: 0 },
                    { type: 'const_users', value: -3 },
                    { type: 'user_data', value: @agent.id },
                    { type: 'readers', value: 'R1.req' },
                    { type: 'lookup_data', value: 'lf_agent_lookup_2' },
                    { type: 'sr_lookup_fields', value: '42.cf_agent_lookup_2_2' },
                    { type: 'sr_lookup_fields', value: '42.cf_agent_lookup_1_2' }],
            meta: { readers: { R1: { req: { id: 'R1',
                                            node_id: 60_001,
                                            value: 'req',
                                            name: 'R1.req',
                                            parent: 'reader' } } },
                    lookup_data: { lf_agent_lookup: { name: 'Ticket Field.agent lookup',
                                                        value: 'lf_agent_lookup_2' } },
                    sr_lookup_fields: { "42": { cf_agent_lookup_2_2: { name: 'Adobe Illustrator CC.agent lookup 2',
                                                                       value: 'cf_agent_lookup_2_2' },
                                                cf_agent_lookup_1_2: { name: 'Adobe Illustrator CC.agent lookup 1',
                                                                       value: 'cf_agent_lookup_1_2' } } } } }
        end
      end

      context 'node save reverse transform' do
        before :each do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          @workflow1 = create_workflow_with_description({ name: SecureRandom.hex.to_s, description: 'abcd1', status: Workflow::STATES[:draft], module_id: 1,
                                                          workspace_id: 2 })
          @workflow1.additional_config = {}
          @workflow1.save(validate: false)
          @workflow1.reload
          put :event, format: :json, params: { id: @workflow1.id, wf_node: 1, label: 'First event', c: 1, r: 1,
                                               token: @workflow1.updated_at.to_i, data: { events: [{ name: 'ticket_type', operator: 'is', value: 'Service Request' }] }.to_json }
          @workflow1.reload
        end

        after :each do
          @workflow1.destroy
        end

        it 'should reverse transform request_for_approval' do
          data = { target: 'ticket',
                   actions: [{ name: 'priority', value: '1' },
                             { name: 'request_for_approval', group: [{ name: 'send_approval_mail', value: [{ type: 'const_users', value: 0 }, { type: 'lookup_data', value: 'lf_single_select_allusers_410013749' }], approval_type: '1', group_name: 'Group1', meta: { lookup_data: { lf_single_select_allusers_410013749: { name: 'Ticket Fields.single select allusers', value: 'lf_single_select_allusers_410013749' } } } }, { name: 'send_approval_mail', value: [{ type: 'const_users', value: 0 }, { type: 'const_users', value: -3 }], approval_type: '2', group_name: 'Groups 2', meta: {} }], proceed_when: '1', approval_chain_rule: '1' }, { name: 'urgency', value: '2' }] }
          put :node, format: :json, params: { id: @workflow1.id, wf_node: 40_001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: { id: 1 },
                                              token: @workflow1.updated_at.to_i, data: data.to_json }
          result = JSON.parse response.body
          result = result.dig('item', 'data', 'actions')
          expect(data[:actions].count).to eq(3)
          expect(result.count).to eq(5)
          expect(result.map do |rec|
                   rec['name']
                 end).to eq(%w[priority send_approval_mail send_approval_mail urgency approval_chain_rule])
        end

        it 'should validate node params' do
          data = { target: 'ticket',
                   actions: [{ name: 'priority', value: '1' },
                             { name: 'request_for_approval', group: [{ name: 'send_approval_mail', value: [{ type: 'const_users', value: 3 }, { type: 'lookup_data', value: 'lf_single_select_allusers_410013749' }], approval_type: '1', group_name: 'Group1', meta: { lookup_data: { lf_single_select_allusers_410013749: { name: 'Ticket Fields.single select allusers', value: 'lf_single_select_allusers_410013749' } } } }, { name: 'send_approval_mail', value: [{ type: 'const_users', value: 0 }, { type: 'const_users', value: -3 }], approval_type: '2', group_name: 'Groups 2', meta: {} }], proceed_when: '1' }, { name: 'urgency', value: '2' }] }
          put :node, format: :json, params: { id: @workflow1.id, wf_node: 40_001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: { id: 1 },
                                              token: @workflow1.updated_at.to_i, data: data.to_json }
          result = JSON.parse response.body
          expect(response.status).to eq(400)
          expect(result['message']['value'].first).to eq('Invalid const_users value at index 0. Must be <= 0')
        end

        it 'should reverse transform request_for_approval - create_special_node - flag enabled' do
          node_args = { label: 'Request for approval', wf_node: 40003, data: {target: 'ticket', actions: [{name: 'send_approval_mail', value: [{type: 'const_users', value: 0}], approval_type: 1, group_name: 'IT Approval group', meta: {}}], proceed_when: 1}}
          prev_node = create_node(node_args, @workflow1.events.first.id)
          @workflow1.events.first.update(flow: {1 => prev_node.wf_node})
          data = { target: 'ticket',
                   actions: [{ name: 'priority', value: '1' },
                             { name: 'request_for_approval', group: [{ name: 'send_approval_mail', value: [{ type: 'const_users', value: 0 }, { type: 'lookup_data', value: 'lf_single_select_allusers_410013749' }], approval_type: '1', group_name: 'Group1', meta: { lookup_data: { lf_single_select_allusers_410013749: { name: 'Ticket Fields.single select allusers', value: 'lf_single_select_allusers_410013749' } } } }, { name: 'send_approval_mail', value: [{ type: 'const_users', value: 0 }, { type: 'const_users', value: -3 }], approval_type: '2', group_name: 'Groups 2', meta: {} }], proceed_when: '1' }, { name: 'urgency', value: '2' }] }
          params = {
            label: 'Timer for 10 minutes',
            wf_node: 40_001,
            c: 3,
            r: 1,
            token: @workflow1.updated_at.to_i,
            data: data.to_json,
            stage_id: 1,
            prev_node: { id: prev_node.wf_node },
            type: 'approval',
            prev_stage_id: 'NaN',
            next_node: { id: 40_002 },
            m_nodes: { 40_002 => { c: 4, r: 1 } },
            hidden_stage: { wf_node: 2,
                            label: 'Approval',
                            flow: 'prev',
                            node_type: 'approval',
                            data: { "performer": { "type": 3 },
                                    "events": [{ name: 'approval_status', "from": '--', "to": '--' }] }.to_json,
                            cond: 1 },
            id: @workflow1.id
          }
          allow_any_instance_of(Workflow::WorkflowNode).to receive(:push_to_central_v2).and_return(true)
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
          put :create_special_node, format: :json, params: params
          result = JSON.parse response.body
          result = result.dig('item', 'data', 'actions')
          expect(data[:actions].count).to eq(3)
          expect(result.count).to eq(4)
          expect(result.map do |rec|
                   rec['name']
                 end).to eq(%w[priority send_approval_mail send_approval_mail urgency])
        end

        it 'should process data if does not request_for_approval in it' do
          data = { target: 'ticket',
                   actions: [{ name: 'priority', value: '1' }, { name: 'urgency', value: '2' }] }
          put :node, format: :json, params: { id: @workflow1.id, wf_node: 40_001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: { id: 1 },
                                              token: @workflow1.updated_at.to_i, data: data.to_json }
          result = JSON.parse response.body
          result = result.dig('item', 'data', 'actions')
          expect(data[:actions].count).to eq(2)
          expect(result.count).to eq(2)
          expect(result.map { |rec| rec['name'] }).to eq(%w[priority urgency])
        end

        it 'should process data if flag disabled' do
          allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
          data = { target: 'ticket',
                   actions: [{ name: 'priority', value: '1' }, { name: 'urgency', value: '2' }] }
          put :node, format: :json, params: { id: @workflow1.id, wf_node: 40_001, label: 'First action', stage_id: 1, c: 2, r: 1, prev_node: { id: 1 },
                                              token: @workflow1.updated_at.to_i, data: data.to_json }
          result = JSON.parse response.body
          result = result.dig('item', 'data', 'actions')
          expect(data[:actions].count).to eq(2)
          expect(result.count).to eq(2)
          expect(result.map { |rec| rec['name'] }).to eq(%w[priority urgency])
        end
      end
    end

    context 'for old sandbox enabled cases' do
      before do
        allow(Account.current).to receive(:old_sandbox?).and_return(true)
        gl_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
        allow(Workspace).to(receive(:current).and_return(gl_ws))
      end

      it 'test reader choices in wf Automation definition for global workspace' do
        global_workspace = fetch_global_workspace
        global_workspace.make_current
        Account.current.features.cmdb.create
        wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
        result = wf_automation_obj.safe_send(:reader_choices)
        expect(result.present?).to eq(true)
        Workspace.reset_current
      end

      it 'test reader choices in wf Automation definition for global workspace' do
        global_workspace = fetch_global_workspace
        global_workspace.make_current
        wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
        Account.current.features.cmdb.destroy
        result = wf_automation_obj.safe_send(:reader_choices)
        expect(result.present?).to eq(false)
        Workspace.reset_current
      end
    end

    it 'test non_global_wf_data in wf Automation definition' do
      global_workspace = fetch_global_workspace
      global_workspace.make_current
      wf_automation_obj = Object.new.extend(Va::WfAutomationDefinition)
      allow(wf_automation_obj).to receive(:module_type).and_return(:ticket)
      result = wf_automation_obj.safe_send(:non_global_wf_data)
      expect(result.blank?).to eq(true)

      primary_workspace = fetch_primary_workspace
      primary_workspace.make_current

      result = wf_automation_obj.safe_send(:non_global_wf_data)
      expect(result.blank?).to eq(true)

      allow_any_instance_of(described_class).to receive(:module_type).and_return(:task)

      result = wf_automation_obj.safe_send(:non_global_wf_data)
      expect(result.blank?).to eq(true)

      Workspace.reset_current
    end

    context 'Trash workflow cases' do
      it 'should not allow activation for trashed workflows' do
        primary_workspace = fetch_primary_workspace
        primary_workspace.make_current
        workflow1 = create_workflow_with_description({ name: 'test1', description: 'abcd1', status: Workflow::STATES[:inactive], module_id: 1,
                                                       workspace_id: primary_workspace.display_id })
        workflow1.save
        workflow1.deleted = true
        workflow1.save!
        put :activate_deactivate, params: { wf_base: { status: Workflow::STATES[:active] }, id: workflow1.id }
        expect(response).to redirect_to(workspaces_admin_ticket_automator_path(workflow1.workspace_id))
        expect(workflow1.reload.status).to eq(Workflow::STATES[:inactive])
      ensure
        workflow1.destroy
      end

      it 'should allow activation if flag enabled and not trashed' do
        primary_workspace = fetch_primary_workspace
        primary_workspace.make_current
        workflow1 = create_workflow_with_description({ name: 'test1', description: 'abcd1', status: Workflow::STATES[:inactive], module_id: 1,
                                                       workspace_id: primary_workspace.display_id })
        workflow1.save!
        put :activate_deactivate, params: { wf_base: { status: Workflow::STATES[:active] }, id: workflow1.id }
        expect(workflow1.reload.status).to eq(Workflow::STATES[:active])
      ensure
        workflow1.destroy
      end

      it 'should not allow edit for trashed workflows' do
        primary_workspace = fetch_primary_workspace
        primary_workspace.make_current
        workflow1 = create_workflow_with_description({ name: 'test1', description: 'abcd1', status: Workflow::STATES[:draft], module_id: 1,
                                                       workspace_id: primary_workspace.display_id })
        workflow1.save
        workflow1.deleted = true
        workflow1.save!
        put :edit, params: { id: workflow1.id }
        expect(response).to redirect_to(workspaces_admin_ticket_automator_path(workflow1.workspace_id))
      ensure
        workflow1.destroy
      end

      it 'should build freshquery' do
        obj = Object.new.extend(Workflow::QueueWorkflow)
        obj.instance_variable_set(:@latest_workspace, Workspace.primary_workspace.make_current)
        res = obj.send(:build_freshquery, 'ticket')
        expect(res).to eq('workspace_id:2 AND (deleted: false OR deleted: null)')
      end
    end

    class Event
      def initialize(name)
        @name = name
      end

      def name
        @name
      end
    end

    it 'should test fetch_current_value in nested field' do
      event = Event.new('gf_string_01')
      nested_field_obj = Va::EventHandlers::NestedField.new(event, {}, :ticket)
      evaluate_on = create_ticket({workspace_id: fetch_primary_workspace.display_id})
      nested_field_obj.fetch_current_value(evaluate_on, event)

      event = Event.new('ffs_114')
      nested_field_obj = Va::EventHandlers::NestedField.new(event, {}, :ticket)
      nested_field_obj.fetch_current_value(evaluate_on, event)

      event = Event.new('gf_string_01')
      nested_field_obj = Va::EventHandlers::NestedField.new(event, {}, :change)
      evaluate_on = create_change({workspace_id: fetch_primary_workspace.display_id})
      nested_field_obj.fetch_current_value(evaluate_on, event)

      event = Event.new('string_ch_02')
      nested_field_obj = Va::EventHandlers::NestedField.new(event, {}, :change)
      nested_field_obj.fetch_current_value(evaluate_on, event)
      event = Event.new('string_ch_02')
      nested_field_obj = Va::EventHandlers::NestedField.new(event, {}, :change)
      nested_field_obj.fetch_current_value(evaluate_on, event)
    end
  end

  context 'Expression Node test App actions' do
    it 'should parse the json and validate the result' do
      workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      workflow = create_workflow
      params = {
        output_type: '1',
        eval_version: '2',
        exp_body: "if({{P10.root.agents}} == {{P21.root.agents}}, '{{P17.root.requesters.requesters_object.id}}', '{{P10.root.agents.agents_object.id}}')",
        test_value: '100',
        title: ' test validation',
        test_params: {
          '{{P10.root.agents}}': '{ "agents_object": { "id": 1 }}',
          '{{P21.root.agents}}': '{ "agents_object": { "id": 100 }}',
          '{{P17.root.requesters.requesters_object.id}}': '200',
          '{{P10.root.agents.agents_object.id}}': '100'
        },
        validate: 'false',
        workspace_id: workspace.id,
        id: workflow.id
      }
      captured_body = nil
      allow_any_instance_of(ActsAs::Form::EvalservHttpMethods).to receive(:evalserv_post_method).and_wrap_original do |_, _, body|
        captured_body = body
        OpenStruct.new(status: 200, body: '{"result":"200"}')
      end
      post :test_expr_action, format: :json, params: params
      expect(captured_body[:expr]).to eq(
        'if(#{P10.root.agents} == #{P21.root.agents}, #{P17.root.requesters.requesters_object.id}, #{P10.root.agents.agents_object.id})'
      )
      expect(captured_body[:operand_values].to_h).to eq(
        {
          'P10.root.agents' => '{"agents_object" => {"id" => 100}}',
          'P21.root.agents' => '{"agents_object" => {"id" => 100}}',
          'P17.root.requesters.requesters_object.id' => '200',
          'P10.root.agents.agents_object.id' => '100'
        }
      )
      expect(captured_body[:return_type]).to eq('text')
      expect(captured_body[:cast_operand_types]).to eq({ text: %w[number boolean] })
    end

    it 'checking for the fallback' do
      workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      workflow = create_workflow
      params = {
        output_type: '1',
        eval_version: '2',
        exp_body: "if({{P10.root.agents}} == {{P21.root.agents}}, '{{P17.root.requesters.requesters_object.id}}', '{{P10.root.agents.agents_object.id}}')",
        test_value: '100',
        title: ' test validation',
        test_params: {
          '{{P10.root.agents}}': '{ "agents_object": { "id": 1 }}',
          '{{P21.root.agents}}': '{ "agents_object": { "id": 2 }}',
          '{{P17.root.requesters.requesters_object.id}}': '200',
          '{{P10.root.agents.agents_object.id}}': '100'
        },
        validate: 'false',
        workspace_id: workspace.id,
        id: workflow.id
      }
      captured_body = nil
      allow_any_instance_of(ActsAs::Form::EvalservHttpMethods).to receive(:evalserv_post_method).and_wrap_original do |_, _, body|
        captured_body = body
        OpenStruct.new(status: 200, body: '{"result":"100"}')
      end
      post :test_expr_action, format: :json, params: params
      expect(captured_body[:expr]).to eq(
        'if(#{P10.root.agents} == #{P21.root.agents}, #{P17.root.requesters.requesters_object.id}, #{P10.root.agents.agents_object.id})'
      )
      expect(captured_body[:operand_values].to_h).to eq(
        {
          'P10.root.agents' => '{"agents_object" => {"id" => 100}}',
          'P21.root.agents' => '{"agents_object" => {"id" => 2}}',
          'P17.root.requesters.requesters_object.id' => '200',
          'P10.root.agents.agents_object.id' => '100'
        }
      )
      expect(captured_body[:return_type]).to eq('text')
      expect(captured_body[:cast_operand_types]).to eq({ text: %w[number boolean] })
    end

    it 'should throw error when the expression is invalid' do
      workspace = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:draft], account_id: @account.id, display_id: @account.workspaces.maximum(:display_id) + 1)
      workflow = create_workflow
      params = {
        output_type: '1',
        eval_version: '2',
        exp_body: "if({{P10.root.agents}} == {{P21.root.agents}}, '{{P17.root.requesters.requesters_object.id}}', '{{P10.root.agents.agents_object.id}}')",
        test_value: '100',
        title: ' test validation',
        test_params: {
          '{{P10.root.agents}}' => '1',
          '{{P21.root.agents}}' => '{ "agents_object": { "id": 2 }}',
          '{{P17.root.requesters.requesters_object.id}}' => '200',
          '{{P10.root.agents.agents_object.id}}' => '100'
        },
        validate: 'false',
        workspace_id: workspace.id,
        id: workflow.id
      }
      expect do
        post :test_expr_action, format: :json, params: params
      end.to raise_error(TypeError, /Integer does not have #dig method/)
    end
  end
  # cases written to cover lines ends here.
end
