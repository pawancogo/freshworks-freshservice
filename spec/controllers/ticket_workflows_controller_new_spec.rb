# frozen_string_literal: true
require 'spec_helper'
require 'securerandom'

RSpec.describe Admin::TicketWorkflowsController do
  include TicketHelper
  include WorkflowsHelper
  include Itil::Action
  include WorkspaceHelper
  include Itil::ChangeHelper
  include MarketplaceHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include Itil::BoLegoHelper
  include WorkspacesHelper
  setup :activate_authlogic

  before(:each) do
    ActsAsTenant.current_tenant = @account
    Account.current.features.workflow.create
  end

  before(:each) do
    login_admin
  end

  def create_email_notification
    Account.current.email_notifications.create!(
      notification_type: EmailNotification::NEW_TICKET,
      requester_notification: true,
      requester_subject_template: Faker::Lorem.sentence,
      requester_template: Faker::Lorem.paragraph,
      agent_notification: true,
      agent_subject_template: Faker::Lorem.sentence,
      agent_template: Faker::Lorem.paragraph,
      workspace_id: Workspace.primary_workspace_display_id
    )
  end

  context 'System trigger workflow' do
    it 'should trigger workflow when priority is updated' do
      @account.all_workflows.where(module_id: 1).destroy_all
      @account.features.system_trigger_workflow.create
      workflow_hash = {
        name: 'priority is changed from any to any', description: '',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        workspace_id: Workspace.primary_workspace_display_id,
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'create']},
                   flow: { 1 => 40001}, label: 'State impact',
                   workspace_id: Workspace.primary_workspace_display_id,
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
        }]
      }
      workflow = create_consolidated_workflow(workflow_hash)

      sys_workflow_hash = {
        name: 'Ticket is updated', description: '',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        workspace_id: Workspace.primary_workspace_display_id,
        events: [{
                   wf_node: 1,
                   data: {performer: {system_type: [RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]]}, events: [{name: 'ticket_action', value: 'update'}]} ,
                   flow: { 1 => 40001}, label: 'State impact',
                   workspace_id: Workspace.primary_workspace_display_id,
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:medium])
                   ]
        }]
      }
      sys_workflow = create_consolidated_workflow(sys_workflow_hash)
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        test_ticket = create_ticket({workspace_id: Workspace.primary_workspace_display_id})
        test_ticket.reload
        expect(test_ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:medium])
      end
    ensure
      Account.current.features.system_trigger_workflow.destroy
      workflow.destroy
      sys_workflow.destroy
    end

    it 'should trigger workflow when note is added' do
      Account.current.features.system_trigger_workflow.create
      @account.all_workflows.where(module_id: 1).destroy_all
      ticket = create_ticket

      workflow = create_workflow({ account_id: @account.id, module_id: Workflow::WF_MODULES_LIST['ticket'] })
      create_params = { performer: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone], target: 'ticket', event_label: 'ticket is updated', node_label: 'add note', event: { name: 'ticket_action', value: 'update' }, action: { name: 'add_note', body_html_add_note0: 'text is added', identity: 'add_note0'  }}
      update_workflow(workflow, create_params)
      workflow.reload

      sys_workflow_hash = {
        name: 'Note is added', description: '',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {system_type: [RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]]}, events: [{name: 'note_type', value: '--'}]} ,
                   flow: { 1 => 40001}, label: 'State impact',
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
        }]
      }
      sys_workflow = create_consolidated_workflow(sys_workflow_hash)
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        ticket.status = 3
        ticket.save!
      end
      ticket.reload
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      Account.current.features.system_trigger_workflow.destroy
      workflow.destroy
      sys_workflow.destroy
    end
  end

  context '#reorder_redirect_url' do
    let(:workflow_type) { Workflow::Constants::EVENT_BASED_WF_TYPE }
    let(:module_type) { 'some_module' } # Replace with a relevant module type
    test_instance = Admin::TicketWorkflowsController.new

    before do
      allow(test_instance).to receive(:module_type).and_return(module_type)
      allow(test_instance).to receive(:resource_locator).with('admin_automators', :index, workflow_type: workflow_type).and_return('/admin/automators')
    end

    it 'returns the correct redirect URL' do
      expected_url = "/admin/automators##{module_type}_automators"
      expect(test_instance.safe_send(:reorder_redirect_url)).to eq(expected_url)
    end
  end

  context 'Meta save' do
    it 'should print 0 action count when no action is performed' do
      @account.all_workflows.where(module_id: 1).destroy_all
      ticket = create_ticket
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: []
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow_any_instance_of(Helpdesk::Ticket).to(receive(:system_trigger?).and_return(true))
      allow_any_instance_of(Workflow::WorkflowEvent).to(receive(:check_events).and_return(ticket))
      Sidekiq::Testing.inline! do
        Current.wf_process_id = SecureRandom.uuid
        Current.wf_event_trigger_ids = nil
        ticket.priority = 4
        ticket.save!
      end
      ticket.reload
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
    ensure
      workflow.destroy
    end

    it 'should trigger workflow for saved changes' do
      @account.all_workflows.where(module_id: 1).destroy_all
      ticket = create_ticket
      workflow_hash = {
          name: 'priority is changed from any to any', description: '',
          status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
          events: [{
                       wf_node: 1,
                       data: { events: [{name: 'priority', from: '--', to: '--'}]},
                       flow: { 1 => 40001}, label: 'State impact',
                       nodes: [
                           action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                       ]
                   }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow(Current).to(receive(:wf_jid).and_return(SecureRandom.uuid))

      allow_any_instance_of(Helpdesk::Ticket).to(receive(:system_trigger?).and_return(true))
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        Current.wf_locked = true
        ticket.priority = 4
        ticket.save!
      end
      ticket.reload
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
    ensure
      workflow.destroy
    end
  end

  context 'Workflow approval' do

    before_all do
      @account.ticket_fields.all_custom_fields.destroy_all
      @account.all_workflows.ticket_workflows.destroy_all
      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        workspace_id: Workspace.primary_workspace_display_id,
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{ name: 'ticket_action', value: 'update' }]},
          flow: { 1 => 40001, 40001 => 2 } , label: 'Ticket Updated',
          workspace_id: Workspace.primary_workspace_display_id,
          nodes: [
            {
              label: 'Send approval mail', wf_node: 40001,
              data: { target: 'ticket', actions: [{name: 'send_approval_mail', value: ['0', '-3'], approval_type: '1'}]}
            }
          ]
        },
        { wf_node: 2,
          label:'Approval',
          data: {performer:{type:'3'}, events: [{name:'approval_status', from:'--', to:'--'}]},
          flow: {2 => {1 => 40002 } },
          workspace_id: Workspace.primary_workspace_display_id,
          additional_config: { visible: 0, type: 1 },
          nodes:[
            action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      @workflow = create_consolidated_workflow(workflow_hash)
    end

    before(:each) do
      @account.tickets.destroy_all
    end

    it 'should set wf_jid for approval' do
      ticket = create_ticket(ticket_type: 'Service Request')

      Sidekiq::Testing.inline! do
        Current.wf_jid = SecureRandom.uuid
        ticket.priority = 4
        ticket.save
      end
      ticket.reload
      expect(ticket.wf_event_id).to_not eq(nil)

      Sidekiq::Testing.inline! do
        ticket.itil_ticket.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved]
        ticket.itil_ticket.save
      end
      ticket.reload
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      ticket.destroy
    end

    it 'should set wf_event_id and blocked should be true' do
      ticket = create_ticket(ticket_type: 'Service Request')

      Sidekiq::Testing.inline! do
        Current.wf_jid = SecureRandom.uuid
        ticket.priority = 4
        ticket.save
      end
      ticket.reload
      expect(ticket.wf_event_id).to_not eq(nil)
      expect(ticket.blocked?).to eq(true)
    ensure
      ticket.destroy
    end

    it 'should set event context redis after webrequest call is sent to flint' do
      @account.all_workflows.ticket_workflows.destroy_all
      @account.enable_wf_seamless_exe!
      ticket = create_ticket

      workflow_hash = {
        name: 'Ticket Workflow', description: 'Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        workspace_id: Workspace.primary_workspace_display_id,
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{ name: 'ticket_action', value: 'update' }]},
          flow: { 1 => 55001, 55001 => 2 } , label: 'Ticket Updated',
          workspace_id: Workspace.primary_workspace_display_id,
          nodes: [
            {
              label: 'Fetch users', wf_node: 55001,
              data: {request_type: 1, url: 'https://reqres.in/api/users?page=2', title: 'test', authentication: { auth_type: 3 }, headers: {}, test_params: {}, label_id: '1'}
            }
          ]
        },
        { wf_node: 2,
          label:'Web Request Response',
          data: {performer:{type:'3'}, events: []},
          workspace_id: Workspace.primary_workspace_display_id,
          flow: {2 => 40002 },
          additional_config: { visible: 0, type: 3 },
          nodes:[
            action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:generate_api_webrequest).and_return(true)
      Sidekiq::Testing.inline! do
        ticket.priority = 4
        ticket.save
      end
      expect(Current.wf_locked).to_not eq(nil)
    ensure
      Current.wf_locked = nil
      workflow.destroy
      @account.clear_wf_seamless_exe!
    end
  end

  context '#sandbox special nodes' do
    it 'should create special node in between two action nodes #[event->action->special_node->action]' do
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)

      @account.all_workflows.where(module_id: 1).destroy_all
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:draft], position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [name: 'ticket_action', value: 'create']},
                   flow: { 1 => 40001, 40001 => 40002 }, label: 'State impact',
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]),
                     action_hash(40002, 'ticket', 'set impact as low', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
                   ]
        }]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      node = workflow.nodes.find_by(wf_node: 40002)
      put :create_special_node, format: :json, params: { label: 'Timer for 10 minutes', wf_node: 80001, c: 3, r: 1, token: workflow.updated_at.to_i,
        data: { based_on: { value: 1 }, title: 'Timer for 10 minutes', evaluate_on: 'ticket', name: 'time_node', time: { value: '10', format: '2' }, label_id: 1 }.to_json,
        stage_id: 1, prev_node: { id: 40001 }, type: 'timer', prev_stage_id: 'NaN', next_node: { id: 40002 }, m_nodes: { 40002 => { c: 4, r: 1 } },
        hidden_stage: { wf_node: 2, label:'Timer Node', flow: 'next', node_type: 'timer', data: { performer: { type: 3 }, events: [{ name: 'ticket_action', value: 'schedule'}] }.to_json },
        id: workflow.id
      }
      JSON.parse(response.body)['status'].should be true
      expect(node.reload.wf_event_id).to be_eql(workflow.events.collect(&:id).last)
    ensure
      allow_any_instance_of(Account).to receive(:is_sandbox?).and_call_original
    end
  end

  context '#Workflow Indexing at ES' do
    it 'should update event in es with #[event->action]' do
      @account.all_workflows.where(module_id: 1).destroy_all

      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1,
          data: {
            performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [name: 'ticket_action', value: 'create']},
            flow: { 1 => 40001, 40001 => 40002 }, label: 'State impact',
            nodes: [ action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]), ]
        }]
      }

      Sidekiq::Worker.clear_all
      workflow = create_consolidated_workflow(workflow_hash)

      put :event, format: :json, params: {
        id: workflow.id, wf_node: 1, label: 'First event', c: 1, r: 1,
        token: workflow.updated_at.to_i,
        data: {events: [{name: 'priority', from: '--', to: '--'}]}.to_json
      }
      Sidekiq::Worker.jobs.any? { |job| job['class'] == 'SearchV2::WorkflowEsv2Worker' }.should be_truthy
    end
  end

  context '#Workflow Seamless Execution case' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @global_ws = Account.current.workspaces.where({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}).first
      @primary_ws = Workspace.primary_workspace
      @primary_ws.make_current
      if Workspace.current.ticket_fields.blank?
        create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws.display_id })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
        Workspace.current.clear_ticket_fields_from_cache
      end
      @account.all_workflows.ticket_workflows.destroy_all
      @account.enable_wf_seamless_exe!
      create_local_workflows
    end

    after(:all) do
      @account.clear_wf_seamless_exe!
    end

    it 'should execute workflow when failed condition after web request node in globa ws' do
      priority_matrix = PriorityMatrix.create(priority_values: {'3_3' => '4', '2_3' => '3'}, enabled: true, workspace_id: @primary_ws.display_id)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(priority_matrix)
      global_workflow_hash = {
        name: 'Global Ticket Workflow', description: 'Global Ticket Workflow',
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 55001 => { c: '2', r: '1' }, 20001 => { c: '3', r: '1' }, 40001 => { c: '4', r: '1' }},
        workspace_id: @global_ws.display_id,
        events: [{
          wf_node: 1, data: {performer: {type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s}, events: [{ name: 'ticket_action', value: 'update' }]},
          flow: { 1 => 55001, 55001 => 2 } , label: 'Ticket Updated',
          nodes: [
            {
              label: 'Fetch users', wf_node: 55001,
              data: {request_type: 1, url: 'https://reqres.in/api/users?page=2', title: 'test', authentication: { auth_type: 3 }, headers: {}, test_params: {}, label_id: '1'}
            }
          ]
        }, {
          wf_node: 2,
          label:'Web Request Response',
          data: {performer:{type:'3'}, events: []},
          flow: {2 => 20001, 20001 => { 1 => 40001 } },
          additional_config: { visible: 0, type: 3 },
          nodes:[
            filter_hash(20001, :any, 'ticket', 'ticket_workflow_type', 'is_not_included', nil, 'Service Request'),
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
          ]
        }]
      }
      create_consolidated_workflow(global_workflow_hash)
      web_request_args = {}
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:consumer_request_call).and_wrap_original do |_method, *args|
        web_request_args = args[1][:input].as_json
        MockWebRequestResponse.new
      end
      ticket = create_ticket
      Sidekiq::Testing.inline! do
        ticket.priority = 4
        ticket.save
      end
      allow(Current).to receive(:wf_locked).and_return(nil)
      test_object = Object.new.extend(Workflow::ExecutionWorkerMethods)
      allow(test_object).to receive(:load_event_context).and_return({user: User.current.id, current_events: { priority: [1, 4], ticket_action: :update, incident: :update }, current_transaction: :update, matched_workflows: [@wf1.id, @wf2.id] }.as_json)
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:store_node_context).and_return(true)
      resume_web_request_execution(test_object, web_request_args)
      expect(ticket.reload.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    end

    def resume_web_request_execution(test_object, web_request_args)
      web_request_args['output'] = {'status_code' => 200, 'response_body' => '', 'response_headers' => '' }
      Current.wf_process_id = web_request_args['metadata']['wf_process_id']
      Current.wf_jid = web_request_args['metadata']['wf_jid']
      test_object.execute_special_event(web_request_args, web_request_args['output'], { web_request_response: :execute }, :webrequest, nil)
    end

    def create_local_workflows
      local_workflow_hash1 = {
        name: 'event-failed(condition)-action', description: 'should fail condition',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'update']},
          flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
          nodes: [
            filter_hash(20001, :any, 'ticket', 'ticket_workflow_type', 'is_not_included', nil, 'Service Request'),
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]},
        ]
      }

      local_workflow_hash2 = {
        name: 'event-action', description: 'should pass action',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1'}},
        events: [{
          wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: ["name": 'ticket_action', "value": 'update']},
          flow: { 1 => 40001 }, label: 'State changed',
          nodes: [
            action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
          ]},
        ]
      }
      @wf1 = create_consolidated_workflow(local_workflow_hash1)
      @wf2 = create_consolidated_workflow(local_workflow_hash2)
    end
    class MockWebRequestResponse
      def post
        Class.new { def status; 200; end }.new
      end
    end
  end

  context 'limit on child ticket executions' do
    it 'should not execute workflows if custom limit is reached' do
      @account.all_workflows.where(module_id: 1).destroy_all
      BaseRedis.remove_key(Itil::RedisKeys::NUMBER_OF_WORKFLOW_EXECUTIONS_ON_PARENT_ENTITY % {account_id: @account.id})
      key = Itil::RedisKeys::NUMBER_OF_WORKFLOW_EXECUTIONS_ON_PARENT_ENTITY % {account_id: @account.id}
      BaseRedis.set_key(key, 30)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'ticket_action', value: 'create'}] },
                   flow: { 1 => 40001 }, label: 'Ticket is created',
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 },
        ]
      }
      create_consolidated_workflow(workflow_hash)
      executed_wf_ids = []
      1.upto(31) do
        executed_wf_ids << rand(100000)
      end
      ticket = nil
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = executed_wf_ids
        ticket = create_ticket
        ticket.save!
      end
      ticket = @account.tickets.find(ticket.id)
      expect(ticket.impact).not_to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      BaseRedis.remove_key(Itil::RedisKeys::NUMBER_OF_WORKFLOW_EXECUTIONS_ON_PARENT_ENTITY % {account_id: @account.id})
    end
    it 'should execute workflows if custom limit not is reached' do
      @account.all_workflows.where(module_id: 1).destroy_all
      BaseRedis.remove_key(Itil::RedisKeys::NUMBER_OF_WORKFLOW_EXECUTIONS_ON_PARENT_ENTITY % {account_id: @account.id})
      key = Itil::RedisKeys::NUMBER_OF_WORKFLOW_EXECUTIONS_ON_PARENT_ENTITY % {account_id: @account.id}
      BaseRedis.set_key(key, 30)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'ticket_action', value: 'create'}] },
                   flow: { 1 => 40001 }, label: 'Ticket is created',
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 },
        ]
      }
      create_consolidated_workflow(workflow_hash)
      executed_wf_ids = []
      1.upto(20) do
        executed_wf_ids << rand(100000)
      end
      ticket = nil
      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = executed_wf_ids
        ticket = create_ticket
        ticket.save!
      end
      ticket = @account.tickets.find(ticket.id)
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
      BaseRedis.remove_key(Itil::RedisKeys::NUMBER_OF_WORKFLOW_EXECUTIONS_ON_PARENT_ENTITY % {account_id: @account.id})
    end
  end

  context 'Ticket waiting for event to occur' do
    it 'should clear event context when workflow resumes from an waiting event' do
      @account.all_workflows.where(module_id: 1).destroy_all
      @account.enable_wf_seamless_exe!
      ticket = create_ticket
      ticket.save
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{ name: 'ticket_action', value: 'create' } ] },
                   flow: { 1 => 40001, 40001 => 2 }, label: 'Ticket is raised',
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 },
                 {
                   wf_node: 2,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'ticket_action', value: 'update'}] },
                   flow: { 2 => 40002 }, label: 'Ticket is updated',
                   nodes: [
                     action_hash(40002, 'ticket', 'set impact as medium', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:medium])
                   ]
                 }
        ]
      }
      wf = create_consolidated_workflow(workflow_hash)
      ticket.wf_event_id = wf.events.find_by(wf_node: 2).id
      ticket.save!(validate: false)
      Sidekiq::Testing.inline! do
        Current.wf_jid = SecureRandom.uuid
        ticket.priority = 4
        ticket.save
      end
      ticket = @account.tickets.find(ticket.id)
      expect(ticket.wf_event_id).to eq(nil)
      expect(ticket.reload.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:medium])
    ensure
      @account.clear_wf_seamless_exe!
      ticket.destroy
      @account.all_workflows.where(module_id: 1).destroy_all
    end
  end

  context 'when checking next_nodes presence and event flow' do
    before do
      allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)

      @workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 70001 => {c: '2', r: '1'}} })
      @workflow.reload
      first_event = create_event({id:2330 , wf_node: 1, label: 'Priority is changed from any to any ',  flow: {1 => 20001, 20001 => {1 => 40003, 0 => 40002}}, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]}}, @workflow.id)
      web_args = { label: Faker::Name.name, wf_node: 20001,  data: {any: [{evaluate_on: 'ticket', name: 'subject', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Subject', operator: 'contains', value: 'cc'}]}}
      @node = create_node(web_args, first_event.id)
      allow_any_instance_of(Workflow::WorkflowNode).to receive(:next_nodes).and_return([40003])
      allow_any_instance_of(Workflow::WorkflowEvent).to receive(:flow).and_return({20001 => {0 => 40002, 1 => 40003}, 40002 => 40004 })
    end

    it 'logs workflow event if next_nodes are present and exist in event.flow' do

      allow_any_instance_of(Workflow::WorkflowEvent).to receive_message_chain(:flow, :delete).and_return(nil)
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:deletion_valid?).and_return(true)
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:next_nodes_until_block).and_return([40002])

      expect(Rails.logger).to receive(:info).at_least(:once)

      put :delete_node, format: :json, params: { id: @workflow.id, token: @workflow.updated_at.to_i, wf_node: 20001, stage_id: 1, prev_node: { id: 1 }, next_node: { id: 'NaN' } }
    end
  end

  context 'non blocking approvals' do
    it 'should override wf_event_id set by previous workflows' do
      @account.all_workflows.where(module_id: 1).destroy_all
      # fetch the initial settings
      additional_setting = @account.account_additional_settings.additional_settings
      # update the additional settings hash
      @account.account_additional_settings.update_additional_settings({ workflow_settings: { non_blocking_approval: true } })
      @account.enable_er_nonblocking_approvals!
      @account.enable_er_workflow_settings!
      user = add_test_agent(@account).make_current
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
                   nodes: [
                     action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', user.id.to_s)
                   ]
                 },
                 {
                   wf_node: 2,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'approval_status', from: '--', to: '--'}]},
                   flow: { 2 => { 1 => 40002 } }, label: 'Approval',
                   additional_config: { visible: 0, type: 1 },
                   nodes: [
                     action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      create_consolidated_workflow(workflow_hash)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 2, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
                   nodes: [
                     action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', user.id.to_s)
                   ]
                 },
                 {
                   wf_node: 2,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'approval_status', from: '--', to: '--'}]},
                   flow: { 2 => { 1 => 40002 } }, label: 'Approval',
                   additional_config: { visible: 0, type: 1 },
                   nodes: [
                     action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      workflow2 = create_consolidated_workflow(workflow_hash)
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket(ticket_type: 'Service Request')
        ticket.save!
      end
      ticket = @account.tickets.find(ticket.id)
      expect(ticket.wf_event_id).to eq(workflow2.events.find_by(label: 'Approval').id)
    ensure
      # reset the settings
      @account.account_additional_settings.update_additional_settings(additional_setting, false)
      @account.all_workflows.where(module_id: 1).destroy_all
      @account.clear_er_nonblocking_approvals!
      @account.clear_er_workflow_settings!
      user.destroy
    end

    it 'ticket updated workflows should be executed when ticket is waiting for approval event' do
      @account.all_workflows.where(module_id: 1).destroy_all
      # fetch the initial settings
      additional_setting = @account.account_additional_settings.additional_settings
      # update the additional settings hash
      @account.account_additional_settings.update_additional_settings({ workflow_settings: { non_blocking_approval: true } })
      @account.enable_er_nonblocking_approvals!
      @account.enable_er_workflow_settings!
      user = add_test_agent(@account).make_current
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
                   nodes: [
                     action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', user.id.to_s)
                   ]
                 },
                 {
                   wf_node: 2,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'approval_status', from: '--', to: '--'}]},
                   flow: { 2 => { 1 => 40002 } }, label: 'Approval',
                   additional_config: { visible: 0, type: 1 },
                   nodes: [
                     action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      approval_wf = create_consolidated_workflow(workflow_hash)

      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 2, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'ticket_action', value: 'update'}] },
                   flow: { 1 => 40001 }, label: 'Ticket is updated',
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 },
        ]
      }
      create_consolidated_workflow(workflow_hash)
      ticket = create_ticket
      ticket.wf_event_id = approval_wf.events.find_by(label: 'Approval').id
      ticket.save

      expect( ticket.reload.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
      Sidekiq::Testing.inline! do
        ticket.priority = 4
        ticket.save
      end

      ticket = @account.tickets.find(ticket.id)
      expect(ticket.wf_event_id).to eq(approval_wf.events.find_by(label: 'Approval').id)
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
    ensure
      # reset the settings
      @account.account_additional_settings.update_additional_settings(additional_setting, false)
      @account.all_workflows.where(module_id: 1).destroy_all
      @account.clear_er_nonblocking_approvals!
      @account.clear_er_workflow_settings!
      user.destroy
    end

    it 'ticket updated workflows should not be executed when ticket is waiting for approval event and er_nonblocking_approvals flag is not enabled' do
      @account.all_workflows.where(module_id: 1).destroy_all
      user = add_test_agent(@account).make_current
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
                   nodes: [
                     action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', user.id.to_s)
                   ]
                 },
                 {
                   wf_node: 2,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'approval_status', from: '--', to: '--'}]},
                   flow: { 2 => { 1 => 40002 } }, label: 'Approval',
                   additional_config: { visible: 0, type: 1 },
                   nodes: [
                     action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      approval_wf = create_consolidated_workflow(workflow_hash)

      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'ticket_action', value: 'update'}] },
                   flow: { 1 => 40001 }, label: 'Ticket is updated',
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 },
        ]
      }
      create_consolidated_workflow(workflow_hash)
      ticket = create_ticket
      ticket.wf_event_id = approval_wf.events.find_by(label: 'Approval').id
      ticket.save
      expect(ticket.reload.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
      Sidekiq::Testing.inline! do
        ticket.priority = 4
        ticket.save
      end

      ticket = @account.tickets.find(ticket.id)
      expect(ticket.wf_event_id).to eq(approval_wf.events.find_by(label: 'Approval').id)
      expect(ticket.reload.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
    ensure
      @account.all_workflows.where(module_id: 1).destroy_all
      user.destroy
    end
  end

  context 'Should evaluate to true on execution of condition node configured with When a service approval is Requested ' do
    it 'Should evaluate to true on execution of condition node configured with When a service approval is Requested in ticket workflows' do
      @account.all_workflows.where(module_id: 1).destroy_all
      user = add_test_agent(@account).make_current
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{ RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone] }" }, events: [{ name: 'service_request', value: 'create' } ] },
                   flow: { 1 => 40001 }, label: 'Service request is raised',
                   nodes: [
                     action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', user.id.to_s)
                   ]
                 }
        ]
      }
      create_consolidated_workflow(workflow_hash)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 2, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1' },
           40001 => { c: '3', r: '1' }, 40002 => { c: '2', r: '2' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{ RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone] }" }, events: [{ name: 'service_request', value: 'create' } ] },
                   flow: { 1 => 20001, 20001 => { 0 => 40001, 1 => 40002 } }, label: 'Service request is raised',
                   nodes: [
                     filter_hash(20001, :any, 'ticket', 'approval_status', 'is', '0', 'Ticket fields.when a service approval is requested', nil, nil, nil,
                                 { multilevel_key: 'Ticket Fields',  multilevel_label: 'Ticket Fields.When a service approval', parent_value: ''}),
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]),
                     action_hash(40002, 'ticket', 'set urgency as high', 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      create_consolidated_workflow(workflow_hash)
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket(ticket_type: 'Service Request')
        ticket.save!
      end
      ticket = @account.tickets.find(ticket.id)
      expect(ticket.itil_ticket.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      expect(ticket.urgency).to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
    ensure
      ticket.destroy
      @account.all_workflows.where(module_id: 1).destroy_all
      user.destroy
    end

    it 'Should evaluate to true on execution of condition node configured with When a service approval is Requested in ticket workflows if manual approval is configured' do
      @account.all_workflows.where(module_id: 1).destroy_all
      user = add_test_agent(@account).make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      ticket.save!
      approval = ticket.approvals.build(user_id: User.first.id, member_id: user.id, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      approval.save!
      ticket.reload
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{ RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone] }" }, events: [{ name: 'service_request', value: 'update' } ] },
                   flow: { 1 => 40001 }, label: 'Service request is updated',
                   nodes: [
                     action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', user.id.to_s)
                   ]
                 }
        ]
      }
      create_consolidated_workflow(workflow_hash)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 2, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1' },
                                                                                                                             40001 => { c: '3', r: '1' }, 40002 => { c: '2', r: '2' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{ RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone] }" }, events: [{ name: 'service_request', value: 'update' } ] },
                   flow: { 1 => 20001, 20001 => { 0 => 40001, 1 => 40002 } }, label: 'Service request is updated',
                   nodes: [
                     filter_hash(20001, :any, 'ticket', 'approval_status', 'is', '0', 'Ticket fields.when a service approval is requested', nil, nil, nil,
                                 { multilevel_key: 'Ticket Fields',  multilevel_label: 'Ticket Fields.When a service approval', parent_value: ''}),
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]),
                     action_hash(40002, 'ticket', 'set urgency as high', 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        ticket.priority = 4
        ticket.save!
      end
      ticket.reload
      expect(ticket.itil_ticket.approval_status).to eq(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      expect(ticket.urgency).to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
    ensure
      ticket.destroy
      @account.all_workflows.where(module_id: 1).destroy_all
      user.destroy
    end

    context 'test webrequest actions' do
      it 'should test test_app_action' do
        allow_any_instance_of(HttpRequestProxyForWf).to receive(:verify_url).and_return(true)
        params = {
          request_type: 1,
          url: Faker::Internet.url,
          credential_id: '-1',
          test_value: Faker::Internet.password,
          title: Faker::Lorem.sentence(word_count: 3),
          credential_display_name: 'Inline Credential',
          authentication: {
            auth_type: 2,
            auth_key: Faker::Internet.email,
            auth_value: '{{ticket.subject}}'
          },
          test_params: {
            '{{ticket.subject}}' => 'test1234'
          },
          preview_webreq_code:'ticket_778_55001',
          node_id: 55001,
          node_label_id: 1,
          node_type: 'webrequest',
          workspace_id: Workspace.current.display_id,
          id: 1
        }

        allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))

        post :test_app_action, params: params, format: :json

        resp_body = JSON.parse(response.body)
        resp_body['success'].should eql true
      end
    end

    context 'test reader preview actions' do
      it 'test reader_preview action for date and date time lego fields should return success' do
        params = {
          all: {
            '0' => { name: 'date', operator: 'is', value: '4 Apr, 2025' },
            '1' => { name: 'date_time', operator: 'is', value: '17 Apr, 2025', type: 'date_time' },
            '2' => { name: 'date', operator: 'atleast_ago', value: '4' },
            '3' => { name: 'date_time', operator: 'exactly_away', value: '3', type: 'date_time' }
          },
          evaluate_on: '3',
          order_by: 'ASC',
          sort_by: 'bo_created_at',
          evaluate_type: 'custom_objects',
          preview_code: 'ticket_284_60001',
          node_id: '60001',
          node_label_id: '1',
          id: 1
        }

        field_hash_stub = [
          {
            1 => {
              1 => %w(bo_created_by bo_updated_by)
            },
            'DATE_TIME' => %w(bo_created_at bo_updated_at date_time),
            'NUMBER' => %w(bo_display_id number),
            'TEXT' => %w(text),
            'PARAGRAPH' => %w(para),
            'DATE' => %w(date)
          },
          {
            'bo_created_by' => 'TEXT',
            'bo_updated_by' => 'TEXT',
            'bo_created_at' => 'DATE_TIME',
            'bo_updated_at' => 'DATE_TIME',
            'bo_display_id' => 'NUMBER',
            'text' => 'TEXT',
            'para' => 'PARAGRAPH',
            'number' => 'NUMBER',
            'date' => 'DATE',
            'date_time' => 'DATE_TIME'
          },
          2155973,
          lego_entity_object
        ]

        allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:field_hash).and_return(field_hash_stub)
        allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:load_bo).and_return(lego_entity_object)
        allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)

        # dummy lego enity
        local_entity = Lego::LegoEntity.new(dummy_lego_entity_data)
        local_entity_records = LegoRecords.new( { records: [] }, Lego::LegoRecord, local_entity.id.to_i )
        allow(Lego::LegoRecord).to receive(:where).and_return(local_entity_records)
        post :reader_preview, params: params, format: :json
        expect(response.status).to eq(200)
      end
    end
  end

  context 'Orchestration test App actions' do
    it 'should test test_app_action with Hagrid orch flow and app from ORCH_HAGRID_FLOW_APPS_MAP' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      config = Faker::Lorem.characters(number: 10)
      params = { name: 'ms_teams_-_orch', value: :getUser, orch_configs: config , osr_config: { name: Faker::Lorem.words(number: 10).join(' ')},
                 params: {user_key: Faker::Internet.email, view_type: :domain_public, custom_field_mask: ''},
                 preview_code: Faker::Lorem.characters(number: 10), node_id:  Faker::Lorem.characters(number: 5), node_label_id: 1, id: workflow.id }
      res = { installed_apps: { 'ms_teams_-_orch' => { 'id' => Faker::Lorem.characters(number: 3), 'app_id' => Faker::Lorem.characters(number: 3), 'version_id' => Faker::Lorem.characters(number: 5), 'configs' => [{ 'name': config, 'config_data': {'freshservice_domain':'fake.com'}}]} } }
      allow_any_instance_of(Marketplace::ApiActions).to receive(:load_orchestration_apps).and_return(res)
      allow_any_instance_of(Workflow::OrchestrationProxy).to receive(:call).and_return(FreshRequest::Response.new(app_status))
      @account.enable_itam_msteams_hagrid_orch!
      @account.enable_itam_orchestration_domain_name_check!
      post :test_app_action, params: params, format: :json
      resp_body = JSON.parse(response.body)
      resp_body['success'].should eql true
    end

    it 'should test test_app_action with Hagrid orch flow and app from HAGRID_ONLY_FLOW_APPS' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      config = Faker::Lorem.characters(number: 10)
      params = { name: 'automox_-_orch', value: :patchSystem, orch_configs: config, osr_config: { name: Faker::Lorem.words(number: 10).join(' ') },
                 params: { target: Faker::Internet.email },
                 preview_code: Faker::Lorem.characters(number: 10), node_id: Faker::Lorem.characters(number: 5), node_label_id: 1, id: workflow.id }
      res = { installed_apps: { 'automox_-_orch' => { 'id' => Faker::Lorem.characters(number: 3), 'app_id' => Faker::Lorem.characters(number: 3), 'version_id' => Faker::Lorem.characters(number: 5), 'configs' => [{ 'name' => config, 'config_data' => { 'connector_id' => 'fake-connector' } }] } } }
      allow_any_instance_of(Marketplace::ApiActions).to receive(:load_orchestration_apps).and_return(res)
      allow_any_instance_of(Workflow::OrchestrationProxy).to receive(:call).and_return(FreshRequest::Response.new(app_status))
      post :test_app_action, params: params, format: :json
      resp_body = JSON.parse(response.body)
      resp_body['success'].should eql true
    end

    it 'should test test_app_action with new hagrid orch flow and app from ORCH_HAGRID_FLOW_APPS_MAP' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1 })
      params = { name: 'ms_teams_-_orch', value: :getUser, orch_configs: Faker::Lorem.characters(number: 10), osr_config: { name: Faker::Lorem.words(number: 10).join(' ') },
                 params: { user_key: Faker::Internet.email, view_type: :domain_public, custom_field_mask: '' },
                 preview_code: Faker::Lorem.characters(number: 10), node_id: Faker::Lorem.characters(number: 5), node_label_id: 1, id: workflow.id }
      res = { installed_apps: { 'ms_teams_-_orch' => { 'id' => Faker::Lorem.characters(number: 3), 'app_id' => Faker::Lorem.characters(number: 3), 'version_id' => Faker::Lorem.characters(number: 5), 'configs' => [] } } }
      allow_any_instance_of(Marketplace::ApiActions).to receive(:load_orchestration_apps).and_return(res)
      allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
      post :test_app_action, params: params, format: :json
      resp_body = JSON.parse(response.body)
      resp_body['success'].should eql true
    end

    it 'should test test_app_action with new orch flow and app from ORCH_NEW_FLOW_APPS_MAP' do
      workflow = create_workflow({ account_id: @account.id, module_id: 1})
      params = { name: 'onelogin_-_orch', value: :getUser, orch_configs: Faker::Lorem.characters(number: 10), osr_config: { name: Faker::Lorem.words(number: 10).join(' ')},
                 params: {user_key: Faker::Internet.email, view_type: :domain_public, custom_field_mask: ''},
                 preview_code: Faker::Lorem.characters(number: 10), node_id:  Faker::Lorem.characters(number: 5), node_label_id: 1, id: workflow.id }
      res = { installed_apps: { 'onelogin_-_orch' => { 'id' => Faker::Lorem.characters(number: 3), 'app_id' => Faker::Lorem.characters(number: 3), 'version_id' => Faker::Lorem.characters(number: 5), 'configs' => []} } }
      allow_any_instance_of(Marketplace::ApiActions).to receive(:load_orchestration_apps).and_return(res)
      allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
      post :test_app_action, params: params, format: :json
      resp_body = JSON.parse(response.body)
      resp_body['success'].should eql true
    end
  end

  context 'update approval event proceed_when' do
    it 'should update proceed_when if parallel_approvals flag is enabled' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
                   nodes: [
                     {
                       label: 'Send approval mail', wf_node: 40001,
                       data: { target: 'ticket', actions: [{ name: 'send_approval_mail', value: [ { type: 'const_users', value: 0 } ], approval_type: '1', group_name: 'IT Approval group', meta: {} }], proceed_when: 1}
                     }
                   ]
                 },
                 {
                   wf_node: 2,
                   data: { performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{ name: 'approval_status', from: '--', to: '--'}], proceed_when: 1},
                   flow: { 2 => { 1 => 40002 } }, label: 'Approval',
                   additional_config: { visible: 0, type: 1 },
                   nodes: [
                     action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      data = { target: 'ticket', actions: [{ name: 'request_for_approval', group: [{ name: 'send_approval_mail', value: [{ type: 'const_users', value: 0 }], approval_type: '1', group_name: 'Group1', meta: {} }], proceed_when: 2 }] }
      controller_params = {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Request for approval',
        wf_node: 40001, stage_id: 1, prev_node: { id: 1 }, data: data.to_json, c: 2, r: 1
      }
      put :node, format: :json, params: controller_params
      workflow.reload

      hidden_event = workflow.events.find_by(wf_node: 2)

      expect(hidden_event.data[:proceed_when]).to eq(2)
      workflow.destroy!
    end

    it 'proceed_when should not be updated if parallel_approvals flag is disabled' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
      user = add_test_agent(@account).make_current
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
                   nodes: [
                     action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', user.id.to_s)
                   ]
                 },
                 {
                   wf_node: 2,
                   data: { performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{ name: 'approval_status', from: '--', to: '--'}]},
                   flow: { 2 => { 1 => 40002 } }, label: 'Approval',
                   additional_config: { visible: 0, type: 1 },
                   nodes: [
                     action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      data = { target: 'ticket', actions: [{ name: 'request_for_approval', group: [{ name: 'send_approval_mail', value: [{ type: 'const_users', value: 0 }], approval_type: '1', group_name: 'Group1', meta: {} }], proceed_when: 2 }] }
      controller_params = {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Request for approval',
        wf_node: 40001, stage_id: 1, prev_node: { id: 1 }, data: data.to_json, c: 2, r: 1
      }
      put :node, format: :json, params: controller_params
      workflow.reload

      hidden_event = workflow.events.find_by(wf_node: 2)

      expect(hidden_event.data[:proceed_when]).to be_nil
      user.destroy!
      workflow.destroy!
    end

    it 'should not update proceed_when as next event is not available' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001 }, label: 'Service request is raised',
                   nodes: [
                     {
                       label: 'Send approval mail', wf_node: 40001,
                       data: { target: 'ticket', actions: [{ name: 'send_approval_mail', value: [ { type: 'const_users', value: 0 } ], approval_type: '1', group_name: 'IT Approval group', meta: {} }], proceed_when: 1}
                     }
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      data = { target: 'ticket', actions: [{ name: 'request_for_approval', group: [{ name: 'send_approval_mail', value: [{ type: 'const_users', value: 0 }], approval_type: '1', group_name: 'Group1', meta: {} }], proceed_when: 2 }] }
      controller_params = {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Request for approval',
        wf_node: 40001, stage_id: 1, prev_node: { id: 1 }, data: data.to_json, c: 2, r: 1
      }
      put :node, format: :json, params: controller_params
      workflow.reload

      expect_any_instance_of(Workflow::WorkflowEvent).not_to receive(:save!)

      workflow.destroy!
    end

    it 'should not update proceed_when if next node is an action node' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001, 40001 => 40002 }, label: 'Service request is raised',
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]),
                     action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      controller_params = {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Request for approval',
        wf_node: 40001, stage_id: 1, prev_node: { id: 1 }, data: {'target': 'ticket', 'actions': [{'name':'priority', 'value':'1'}]}.to_json, c: 2, r: 1
      }
      put :node, format: :json, params: controller_params
      workflow.reload

      expect_any_instance_of(Workflow::WorkflowEvent).not_to receive(:save!)

      workflow.destroy!
    end

    it 'should not update proceed_when if next node is an green event node' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001, 40001 => 2 }, label: 'Service request is raised',
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 },
                 {
                   wf_node: 2,
                   data: {'performer': {'type':'3'}, 'events': [{'name':'ticket_action', 'value':'update'}]},
                   flow: { 2 => { 1 => 40002 } }, label: 'Ticket is updated',
                   nodes: [
                     action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      controller_params = {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Request for approval',
        wf_node: 40001, stage_id: 1, prev_node: { id: 1 }, data: {'target':'ticket', 'actions': [{'name':'priority', 'value':'1'}]}.to_json, c: 2, r: 1
      }
      put :node, format: :json, params: controller_params
      workflow.reload

      expect_any_instance_of(Workflow::WorkflowEvent).not_to receive(:save!)

      workflow.destroy!
    end

    it 'proceed_when should not be updated for condition node' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 20001 }, label: 'Service request is raised',
                   nodes: [
                     filter_hash(20001, :any, 'ticket', 'ticket_workflow_type', 'is_not_included', nil, 'Service Request')
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      data = {'any': [{'evaluate_on': 'ticket', 'name':' priority', 'parent_value': '', 'multilevel_key': 'Ticket Fields', 'multilevel_label': 'Ticket Fields.Priority', 'operator': 'is', 'value': '1'}]}
      controller_params = {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Ticket fields.priority is low',
        wf_node: 20001, stage_id: 1, prev_node: { id: 1 }, data: data.to_json, c: 2, r: 1
      }
      put :node, format: :json, params: controller_params
      workflow.reload

      expect_any_instance_of(Workflow::WorkflowEvent).not_to receive(:save!)

      workflow.destroy!
    end
  end

  context 'Set proceed_when for approval hidden event' do
    it 'should set proceed_when for hidden event if parallel_approvals flag is enabled' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:draft], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001 }, label: 'Service request is raised',
                   nodes: [
                     {
                       label: 'Send approval mail', wf_node: 40001,
                       data: { target: 'ticket', actions: [{ name: 'send_approval_mail', value: [ { type: 'const_users', value: 0 } ], approval_type: '1', group_name: 'IT Approval group', meta: {} }], proceed_when: 1}
                     }
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      controller_params = {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Set priority as low',
        wf_node: 40002, stage_id: 1, prev_node: { id: 40001, condition: 1 }, data: {'target':'ticket', 'actions': [{'name':'priority', 'value':'1'}]}.to_json, c: 3, r: 1,
        hidden_stage: { wf_node: 2, cond: 1, label: 'Approval', flow: 'prev', node_type: 'approval', data: {'performer': {'type':'3'}, 'events': [{'name':'approval_status', 'from':'--', 'to':'--'}]}.to_json }
      }
      put :create_special_node, format: :json, params: controller_params
      workflow.reload

      hidden_event = workflow.events.find_by(wf_node: 2)
      expect(hidden_event.data[:proceed_when]).to eq(1)

      workflow.destroy!
    end

    it 'should not set proceed_when for hidden if parallel_approvals flag is disabled' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(false)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:draft], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001 }, label: 'Service request is raised',
                   nodes: [
                     {
                       label: 'Send approval mail', wf_node: 40001,
                       data: { target: 'ticket', actions: [{ name: 'send_approval_mail', value: [ { type: 'const_users', value: 0 } ], approval_type: '1', group_name: 'IT Approval group', meta: {} }], proceed_when: 1}
                     }
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      controller_params = {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Set priority as low', type: 'approval',
        wf_node: 40002, stage_id: 1, prev_node: { id: 40001, condition: 1 }, data: {'target':'ticket', 'actions': [{'name':'priority', 'value':'1'}]}.to_json, c: 3, r: 1,
        hidden_stage: { wf_node: 2, cond: 1, label: 'Approval', flow: 'prev', node_type: 'approval', data: {'performer': {'type':'3'}, 'events': [{'name':'approval_status', 'from':'--', 'to':'--'}]}.to_json }
      }
      put :create_special_node, format: :json, params: controller_params
      workflow.reload

      hidden_event = workflow.events.find_by(wf_node: 2)

      expect(hidden_event.data[:proceed_when]).to be_nil
      workflow.destroy!
    end

    it 'should set proceed_when for hidden event if parallel_approvals flag is enabled and node is inserted in between' do
      allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:draft], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'service_request', value: 'create'}]},
                   flow: { 1 => 40001, 40001 => 40002 }, label: 'Service request is raised',
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]),
                     action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high]),
                   ]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      data = { target: 'ticket', actions: [{ name: 'request_for_approval', group: [{ name: 'send_approval_mail', value: [{ type: 'const_users', value: 0 }], approval_type: '1', group_name: 'Group1', meta: {} }], proceed_when: 2 }] }
      controller_params = {
        id: workflow.id, token: workflow.updated_at.to_i, label: 'Request for approval',
        wf_node: 40003, stage_id: 1, prev_node: { id: 40001 }, next_node: { id: 40002, condition: 1}, data: data.to_json, c: 3, r: 1,
        hidden_stage: { wf_node: 2, cond: 1, label: 'Approval', flow: 'next', node_type: 'approval', data: {'performer': {'type':'3'}, 'events': [{'name':'approval_status', 'from':'--', 'to':'--'}]}.to_json }
      }
      put :create_special_node, format: :json, params: controller_params
      workflow.reload

      hidden_event = workflow.events.find_by(wf_node: 2)

      expect(hidden_event.data[:proceed_when]).to eq(2)
      workflow.destroy!
    end
  end

  context 'Ticket workflows should not be enqueued on Approval status change if Approval sets are waiting for Approval event' do
    it 'skip execution' do
      user = add_test_agent(@account).make_current
      @account.all_workflows.where(module_id: 1).destroy_all
      ticket = create_ticket(ticket_type: 'Service Request')
      ticket.save!
      approval = ticket.approvals.build(user_id: User.first.id, member_id: user.id, level_id: 1, approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      approval.save!
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:draft], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'approval_status', from: '--', to: '--'}]},
                   flow: { 1 => 40001 }, label: 'Approval status changed from Any to Any',
                   nodes: [
                     action_hash(40001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      create_consolidated_workflow(workflow_hash)
      approval.update({ approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] })
      ticket.itil_ticket.skip_workflow_execution = true
      ticket.set_approval_status(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved], ticket)
      expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
    ensure
      ticket.destroy
      @account.all_workflows.where(module_id: 1).destroy_all
      user.destroy
    end
  end

  describe '#wf node_info' do
    context '#esm_mode' do
      before(:each) do
        @itsm_department1 = @account.departments.create(name: Faker::Name.name)
        @itsm_department2 = @account.departments.create(name: Faker::Name.name)
        @itsm_requester_group = add_requester_group(@account)
        @itsm_location = @account.cmdb_locations.create(name: Faker::Name.name)
        @workflow = create_workflow({ account_id: @account.id, module_id: 1 })
        @agent = add_agent(@account)
        @group1 = create_group(@account, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        @location_lookup_field = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 0, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        @test_bo, @local_entity = create_test_bo
        @ticket_custom_object_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{@test_bo.id}", bo_id: @test_bo.id })
      end

      it '#should get node_info for event node' do
        # creating event node with department_id_value
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Department name', c: 1, r: 1, token: @workflow.updated_at.to_i,
          data: { performer: { type: '3' }, events: [{ name: 'department_id_value', from: @itsm_department1.id, to: @itsm_department2.id }] }.to_json }

        # verify init_data in node_info response
        get :node_info, format: :json, params: { id: @workflow.id, wf_node: 1 }
        assert_response 200
        response_data = JSON.parse(response.body).deep_symbolize_keys
        expect(response_data[:item][:data][:events][0][:init_data]).to match_array([
          {
            id: @itsm_department1.id,
            name: @itsm_department1.name
          },
          {
            id: @itsm_department2.id,
            name: @itsm_department2.name
          }
        ])
      end

      it '#should get node_info for condition node' do
        # custom object for location lookup setup
        local_records_data = [
          dummy_entity_records_data(data: {bo_created_by: '20', bo_display_id: 1, location_lookup: @itsm_location.id, identity: 'Location1' })
        ]
        local_entity_records = LegoRecords.new(
          { records: local_records_data },
          Lego::LegoRecord,
          local_records_data.first['entity_id'].to_i
        )
        allow(Lego::LegoEntity).to receive(:find).and_return(@local_entity)
        allow(Lego::LegoRecord).to receive(:where).and_return(local_entity_records)
        allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)

        # creating event node
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
          token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }

        @workflow.reload
        # creating condition node with ticket_fields > department, requester_fields > department, location, requester_group
        put :node, format: :json, params: { id: @workflow.id, stage_id: 1, wf_node: 20001, prev_node:{id:1}, label: 'Test for node', c: 2, r: 1, token: @workflow.updated_at.to_i,
          data: { any: [
            { evaluate_on: 'ticket', name: 'department_name', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Department Name', operator: 'includes', value: [@itsm_department1.name] },
            { evaluate_on: 'requester', name: 'dept_ids', parent_value: '', multilevel_key: 'Requester Fields', multilevel_label: 'Requester Fields.Department Name', operator: 'includes_any', value: [@itsm_department1.id] },
            { evaluate_on: 'requester', name: 'wf_requester_groups', parent_value: '', multilevel_key: 'Requester Fields', multilevel_label: 'Requester Fields.Requester Group', operator: 'includes_any', value: [@itsm_requester_group.id] },
            { evaluate_on: 'requester', name: 'location', parent_value: '', multilevel_key: 'Requester Fields', multilevel_label: 'Requester Fields.Requester Location', operator: 'includes', value: [@itsm_location.id] },
            { evaluate_on: 'ticket', name: @location_lookup_field.prefered_ff_col, parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.GlobalLookupLocation', operator: 'includes_any', value: [@itsm_location.id], field_type: 'custom_lookup', getter: 'lookup_fields' },
            { evaluate_on: 'ticket', name: @ticket_custom_object_lookup_field.prefered_ff_col, parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.CustomObjectLookupLocation', operator: 'includes_any', value: [1], field_type: 'custom_lookup', getter: 'lookup_fields' }
          ]}.to_json
        }

        # verify init_data in node_info response
        get :node_info, format: :json, params: { id: @workflow.id, wf_node: 20001, stage_id: 1 }
        assert_response 200
        response_data = JSON.parse(response.body).deep_symbolize_keys

        # verify ticket_fields > department
        expect(response_data[:item][:data][:any][0][:init_data].blank?).to be_truthy

        # verify requester_fields > department
        expect(response_data[:item][:data][:any][1][:init_data]).to eq([
          {
            id: @itsm_department1.id,
            name: @itsm_department1.name
          }
        ])

        # verify requester_fields > wf_requester_group
        expect(response_data[:item][:data][:any][2][:init_data]).to eq([
          {
            id: @itsm_requester_group.id,
            name: @itsm_requester_group.name,
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          }
        ])

        # verify requester_fields > location
        expect(response_data[:item][:data][:any][3][:init_data]).to eq([
          {
            id: @itsm_location.id,
            name: @itsm_location.name
          }
        ])

        # verify location lookup init_data response
        expect(response_data[:item][:data][:any][4][:init_data]).to eq([
          {
            id: @itsm_location.id,
            name: @itsm_location.name
          }
        ])

        # verify custom object location lookup
        expect(response_data[:item][:data][:any][5][:init_data]).to eq([
          {
            id: 1,
            name: 'Location1'
          }
        ])
      end

      it '#should get node_info for action node' do
        @workflow.reload
        # creating event node
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
          token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        @workflow.reload

        # creating action node
        put :node, format: :json, params: { stage_id: 1, prev_node: {id:1}, label: 'Test for node', id: @workflow.id, wf_node: 40001, label: 'Action', c: 2, r: 1, token: @workflow.updated_at.to_i,
          data: {
            target: 'ticket',
            actions: [
            {
              name: 'department_id',
              value: @itsm_department1.id
            },
            {
              name: 'share_ticket_with',
              value: @agent.id
            },
            {
              name: 'send_email_to',
              email_to: {
                user: [@agent.id],
                rg_list: [@itsm_requester_group.id],
                sr_lookup_fields: {},
                external_emails: [],
                ag_list: [@group1.id],
                lookup_data: []
              },
              email_cc: {
                user: [],
                rg_list:[],
                sr_lookup_fields: {},
                external_emails: [],
                ag_list: [],
                lookup_data: []
              },
              email_bcc: {
                user: [],
                rg_list: [],
                sr_lookup_fields: {},
                external_emails: [],
                ag_list: [],
                lookup_data:[]
              },
              email_subject: 'Dummyubj',
              email_body: "<p>Dummyubj</p>\r\n"
            }]
          }.to_json
        }

        # verify init_data in node_info response
        get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40001, stage_id: 1 }
        assert_response 200
        response_data = JSON.parse(response.body).deep_symbolize_keys

        # verify department
        expect(response_data[:item][:data][:actions][0][:init_data]).to eq([
          {
            id: @itsm_department1.id,
            name: @itsm_department1.name
          }
        ])

        # verify share_ticket_with
        expect(response_data[:item][:data][:actions][1][:init_data]).to eq([
          {
            id: @agent.id,
            name: @agent.name,
            phone: @agent.phone,
            email: @agent.email,
            helpdesk_agent: true
          }
        ])

        # verify send_email_to user_info
        expect(response_data[:item][:data][:actions][2][:init_data][:user_info]).to eq([
          {
            id: @agent.id,
            name: @agent.name,
            phone: @agent.phone,
            email: @agent.email,
            helpdesk_agent: true
          }
        ])

        # verify send_email requester_group
        expect(response_data[:item][:data][:actions][2][:init_data][:rg_list_info]).to eq([
          {
            id: @itsm_requester_group.id,
            name: @itsm_requester_group.name,
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
            email: @itsm_requester_group.requesters.collect(&:email)
          }
        ])
        # verify send_email agent_group
        expect(response_data[:item][:data][:actions][2][:init_data][:ag_list_info]).to eq([
          {
            id: @group1.id,
            name: @group1.name,
            email: @group1.agents.collect(&:email)
          }
        ])
      end
    end

    context '#msp_mode', account_mode: :msp do
      before_all do
        Account.current.features.workflow.create
        @account.msp_client.make_current
        @msp_agent = add_agent(account)
        @msp_department1 = account.departments.create(name: Faker::Name.name, workspace_id: Client::MSP_CLIENT_DISPLAY_ID)
        @msp_department2 = account.departments.create(name: Faker::Name.name, workspace_id: Client::MSP_CLIENT_DISPLAY_ID)
        @msp_location = account.cmdb_locations.create(name: Faker::Name.name, workspace_id: Client::MSP_CLIENT_DISPLAY_ID)
        @msp_requester_group = add_requester_group(account)
        @agent_group1 = create_group(account, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        @workflow = create_workflow({ account_id: account.id, module_id: 1, workspace_id: Client::MSP_CLIENT_DISPLAY_ID })
        @primary_ws = account.workspaces.find_by(display_id: Client::MSP_CLIENT_DISPLAY_ID)
        @global_ws = account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        @expected_workspace = { id: @primary_ws.display_id, logo_url: @primary_ws.logo_url, name: @primary_ws.name, state: @primary_ws.state_name }
        @expected_global_ws = { id: @global_ws.display_id, logo_url: @global_ws.logo_url, name: @global_ws.name, state: @global_ws.state_name }
      end

      before(:each) do
        account.msp_client.make_current
        log_in(@msp_agent)
      end

      it '#should get node_info with workspace info for event node' do
        # creating event node with department_id_value
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Department name', c: 1, r: 1, token: @workflow.updated_at.to_i,
          data: { performer: { type: '3' }, events: [{ name: 'department_id_value', from: @msp_department1.id, to: @msp_department2.id }] }.to_json }
        # verify init_data in node_info response
        get :node_info, format: :json, params: { id: @workflow.id, wf_node: 1, workspace_id: Client::MSP_CLIENT_DISPLAY_ID }
        assert_response 200
        response_data = JSON.parse(response.body).deep_symbolize_keys
        expect(response_data[:item][:data][:events][0][:init_data]).to match_array([
          {
            id: @msp_department1.id,
            name: @msp_department1.name,
            workspace: @expected_workspace
          },
          {
            id: @msp_department2.id,
            name: @msp_department2.name,
            workspace: @expected_workspace
          }
        ])
      end

      it '#should get node_info for condition node' do
        msp_location_lookup_field = create_ticket_lookup_field({ field_alias: Faker::Lorem.word, data_source: 0, workspace_id: Client::MSP_CLIENT_DISPLAY_ID })
        # creating event node
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
          token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }

        @workflow.reload
        # creating condition node with ticket_fields > department, requester_fields > department, location, requester_group
        put :node, format: :json, params: {stage_id: 1, prev_node: {id:1}, label: 'Test for node', id: @workflow.id, wf_node: 20001, c: 2, r: 1, token: @workflow.updated_at.to_i,
          data: { any: [
            { evaluate_on: 'ticket', name: 'dept_ids', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Department Name', operator: 'includes_any', value: [@msp_department1.id] },
            { evaluate_on: 'requester', name: 'dept_ids', parent_value: '', multilevel_key: 'Contact Fields', multilevel_label: 'Contact Fields.Department Name', operator: 'includes_any', value: [@msp_department1.id] },
            { evaluate_on: 'requester', name: 'wf_requester_groups', parent_value: '', multilevel_key: 'Contact Fields', multilevel_label: 'Contact Fields.Contact Group', operator: 'includes_any', value: [@msp_requester_group.id] },
            { evaluate_on: 'requester', name: 'location', parent_value: '', multilevel_key: 'Contact Fields', multilevel_label: 'Contact Fields.Contact Location', operator: 'includes_any', value: [@msp_location.id] },
            { evaluate_on: 'ticket', name: msp_location_lookup_field.prefered_ff_col, parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.GlobalLookupLocation', operator: 'includes_any', value: [@msp_location.id], field_type: 'custom_lookup', getter: 'lookup_fields' },
            { evaluate_on: 'workspace', name: 'client_display_id', parent_value: '', multilevel_key: 'Client Fields', multilevel_label: 'Client Fields.Client Name', operator: 'includes', value: [Client::MSP_CLIENT_DISPLAY_ID.to_s, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s] }
          ]}.to_json, workspace_id: Client::MSP_CLIENT_DISPLAY_ID
        }

        get :node_info, format: :json, params: { id: @workflow.id, wf_node: 20001, stage_id: 1 }
        assert_response 200
        response_data = JSON.parse(response.body).deep_symbolize_keys

        # verify ticket_fields > department
        expect(response_data[:item][:data][:any][0][:init_data]).to eq([
          {
            id: @msp_department1.id,
            name: @msp_department1.name,
            workspace: @expected_workspace
          }
        ])

        # verify requester_fields > department
        expect(response_data[:item][:data][:any][1][:init_data]).to eq([
          {
            id: @msp_department1.id,
            name: @msp_department1.name,
            workspace: @expected_workspace
          }
        ])

        # verify requester_fields > wf_requester_group
        expect(response_data[:item][:data][:any][2][:init_data]).to eq([
          {
            id: @msp_requester_group.id,
            name: @msp_requester_group.name,
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
            workspace: @expected_global_ws
          }
        ])

        # verify requester_fields > location
        expect(response_data[:item][:data][:any][3][:init_data]).to eq([
          {
            id: @msp_location.id,
            name: @msp_location.name,
            workspace: @expected_workspace
          }
        ])

        # verify location lookup init_data
        expect(response_data[:item][:data][:any][4][:init_data]).to eq([
          {
            id: @msp_location.id,
            name: @msp_location.name,
            workspace: @expected_workspace
          }
        ])

        # verify workspace init_data
        expect(response_data[:item][:data][:any][5][:init_data]).to match_array([@expected_workspace, @expected_global_ws])
      end

      it '#should get node_info for action node' do
        @workflow.reload
        # creating event node
        put :event, format: :json, params: { id: @workflow.id, wf_node: 1, label: 'Test for task', c: 1, r: 1,
          token: @workflow.updated_at.to_i, data: { performer: { type: '3' }, events: [{ name: 'ticket_action', value: 'create' }]}.to_json }
        @workflow.reload

        # creating action node
        put :node, format: :json, params: {stage_id: 1, prev_node: {id:1}, label: 'Test for node', id: @workflow.id, wf_node: 40001, label: 'Action', c: 2, r: 1, token: @workflow.updated_at.to_i,
          data: {
            target: 'ticket',
            actions: [
            {
              name: 'department_id',
              value: @msp_department1.id
            },
            {
              name: 'share_ticket_with',
              value: @msp_agent.id
            },
            {
              name: 'send_email_to',
              email_to: {
                user: [@msp_agent.id],
                rg_list: [@msp_requester_group.id],
                sr_lookup_fields: {},
                external_emails: [],
                ag_list: [@agent_group1.id],
                lookup_data: []
              },
              email_cc: {
                user: [],
                rg_list:[],
                sr_lookup_fields: {},
                external_emails: [],
                ag_list: [],
                lookup_data: []
              },
              email_bcc: {
                user: [],
                rg_list: [],
                sr_lookup_fields: {},
                external_emails: [],
                ag_list: [],
                lookup_data:[]
              },
              email_subject: 'Dummyubj',
              email_body: "<p>Dummyubj</p>\r\n"
            }]
          }.to_json
        }

        # verify init_data in node_info response
        get :node_info, format: :json, params: { id: @workflow.id, wf_node: 40001, stage_id: 1 }
        assert_response 200
        response_data = JSON.parse(response.body).deep_symbolize_keys

        # verify department
        expect(response_data[:item][:data][:actions][0][:init_data]).to eq([
          {
            id: @msp_department1.id,
            name: @msp_department1.name,
            workspace: @expected_workspace
          }
        ])

        # verify share_ticket_with
        expect(response_data[:item][:data][:actions][1][:init_data]).to eq([
          {
            id: @msp_agent.id,
            name: @msp_agent.name,
            phone: @msp_agent.phone,
            email: @msp_agent.email,
            helpdesk_agent: true,
            belongs_to_workspaces: []
          }
        ])

        # verify send_email_to user_info
        expect(response_data[:item][:data][:actions][2][:init_data][:user_info]).to eq([
          {
            id: @msp_agent.id,
            name: @msp_agent.name,
            phone: @msp_agent.phone,
            email: @msp_agent.email,
            helpdesk_agent: true,
            belongs_to_workspaces: []
          }
        ])

        # verify send_email requester_group
        expect(response_data[:item][:data][:actions][2][:init_data][:rg_list_info]).to eq([
          {
            id: @msp_requester_group.id,
            name: @msp_requester_group.name,
            workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
            email: @msp_requester_group.requesters.collect(&:email),
            workspace: @expected_global_ws
          }
        ])
        # verify send_email agent_group
        expect(response_data[:item][:data][:actions][2][:init_data][:ag_list_info]).to eq([
          {
            id: @agent_group1.id,
            name: @agent_group1.name,
            email: @agent_group1.agents.collect(&:email)
          }
        ])
      end
    end
  end

  describe '#edit', account_mode: :msp do
    before do
      login_admin
    end
    it '#should return ticket workflow for msp account' do
      @account.features.workflow.create
      @account.reload
      Account.current.ticket_task_form.destroy if Account.current.ticket_task_form
      ticket_task_form = Account.current.build_ticket_task_form(name: 'Ticket Task Form'.freeze, fields: FormService::ItTaskFields.get_default_fields)
      ticket_task_form.save!
      @account.msp_client.make_current
      ticket_workflow = create_workflow({ account_id: @account.id, module_id: 1, name: 'Ticket MSP Wf testing'})
      put :edit, params: { id: ticket_workflow.id, workspace_id: Client::MSP_CLIENT_DISPLAY_ID }
      expect(response.status).to eq(200)
    end
  end

  describe '#client_fields_execution', account_mode: :msp do
    before do
      login_admin
    end

    it '#should execute the action if client field in conditions node matches' do
      Account.current.features.system_trigger_workflow.create
      @account.features.workflow.create
      @account.reload

      workflow_hash = {
        name: 'Client Field > Name validation', description: '',
        status: Workflow::STATES[:active], position: 1, module_id: 1, additional_config: { 1 => { c: '1', r: '1'}, 20001 => { c: '2', r: '1'}, 40001 => { c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{ name: 'ticket_action', value: 'create' }]},
          flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: 'State changed',
          nodes: [
            filter_hash(20001, :any, 'workspace', 'client_display_id', 'includes_any', [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID.to_s, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s], 'Client Name is'),
            action_hash(40001, 'ticket', 'set priority as urgent', 'priority', 4)
          ]},
        ]
      }

      create_consolidated_workflow(workflow_hash)

      Sidekiq::Testing.inline! do
        Current.wf_event_trigger_ids = nil
        test_ticket = create_ticket({workspace_id: Workspace.primary_workspace_display_id})
        test_ticket.reload
        expect(test_ticket.priority).to eq(4)
      end
    end
  end

  context 'System trigger workflow execution' do
    before(:each) do
      @user = add_test_agent(@account, system_user: true).make_current
      @account.all_workflows.where(module_id: 1).destroy_all
      @account.features.system_trigger_workflow.create

      # Create a common workflow for all tests
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1' }, 40_001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1,
          data: { performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s }, events: [{ name: 'ticket_action', value: 'update' }] },
          flow: { 1 => 40_001 }, label: 'Ticket is updated',
          nodes: [
            {
              wf_node: 40_001,
              target: 'ticket',
              label: 'set impact as high',
              data: { actions: [{ name: 'impact', value: TicketConstants::IMPACT_KEYS_BY_TOKEN[:high] }] }
            }
          ]
        }]
      }
      @workflow = create_consolidated_workflow(workflow_hash)

      @ticket = create_ticket(ticket_type: 'Service Request')
    end

  end

  context 'Execute timer flow' do
    before_all do
      @account.ticket_fields.all_custom_fields.destroy_all
      workflow_hash = {
          name: 'Ticket timer automation', description: 'Based on calendar hours',
          status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 80001 => {c: '2', r: '2'}, 40002 => {c: '3', r: '2'}} ,
          events: [{
                       wf_node: 1, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}]},
                       flow: {1 => 40001, 40001 => 80001, 80001 => 2} , label: 'tkt raised',
                       nodes: [
                         {
                               label: 'Set priority as medium', wf_node: 40001,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}
                           },
                           {
                               label: 'based on clendar hours', wf_node: 80001,
                               data: {based_on: {'value' => '1'}, title: 'based on calendar hours', evaluate_on: 'ticket', name: 'time_node', time: {'value' => 5, 'format' => '1'}, label_id: '1'}
                           }
                       ]
                   },
                   {
                       wf_node: 2, data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'schedule'}]},
                       flow: {2 => 40002} , label: 'Timer Node', additional_config: {visible: 0, type: 4},
                       nodes: [
                         {
                               label: 'Set priority as high', wf_node: 40002,
                               data: {target: 'ticket', actions: [{name: 'priority', value: '3'}]}
                           }
                       ]
                   }
               ]
      }
      @account.make_current
      @test_wf = create_consolidated_workflow(workflow_hash)
    end

    it 'should fail if evaluate on not present' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        initial_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        ticket = create_ticket
        first_event = @test_wf.events.first
        last_event = @test_wf.events.last
        timer_node = first_event.nodes.find_by(wf_node: 80001)
        args = {id: "#{ticket.id}_#{first_event.id}", mod_id: '15661063', mod_human_display_id: ticket.human_display_id, mod_class: 'Helpdesk::Ticket', workflow_id: @test_wf.id, workflow_details: { name: @test_wf.name, workspace_id: @test_wf.workspace_id, module_type: @test_wf.module_type },  event_id: last_event.id, node_type: 'timer', wf_event_trigger_ids: [], observer_doer_id: User.first.id, observer_type: '', to_invoke: 'execute_timer_workflow', wf_process_id: 'fac96691-26cd-4e6d-be55-b87e8d90c79b', wf_jid: '6d91bf7230d9004b08632751', exec_wf_count: '2', node_id: timer_node.id, node_label: timer_node.label, time_delay: '1', time_delay_format: 'minutes', central_log_job_id: 'a4a1a177-d029-46c4-bf97-ddb0f61a8a0e', digest: '29a918fc142733185fc34bb5eec73998ba8badf531184ab5b701bda2ca2700aa', name_prefix: 'fdadmin_', path_prefix: nil, controller: 'fdadmin/scheduled_jobs', action: 'execute_timer_workflow', scheduled_job: {}, acts_as_tenant: true, portal_id: nil}
        Workflow::ScheduleEventExecution.new.perform(args)
        current_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        expect(current_queue_size).to be > initial_queue_size
      end
    end

    it 'should fail if workflow not present' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        initial_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        ticket = create_ticket
        first_event = @test_wf.events.first
        last_event = @test_wf.events.last
        timer_node = first_event.nodes.find_by(wf_node: 80001)
        args = {id: "#{ticket.id}_#{first_event.id}", mod_id: ticket.id, mod_human_display_id: ticket.human_display_id, mod_class: 'Helpdesk::Ticket', workflow_id: 15661063, workflow_details: { name: @test_wf.name, workspace_id: @test_wf.workspace_id, module_type: @test_wf.module_type }, event_id: last_event.id, node_type: 'timer', wf_event_trigger_ids: [], observer_doer_id: User.first.id, observer_type: '', to_invoke: 'execute_timer_workflow', wf_process_id: 'fac96691-26cd-4e6d-be55-b87e8d90c79b', wf_jid: '6d91bf7230d9004b08632751', exec_wf_count: '2', node_id: timer_node.id, node_label: timer_node.label, time_delay: '1', time_delay_format: 'minutes', central_log_job_id: 'a4a1a177-d029-46c4-bf97-ddb0f61a8a0e', digest: '29a918fc142733185fc34bb5eec73998ba8badf531184ab5b701bda2ca2700aa', name_prefix: 'fdadmin_', path_prefix: nil, controller: 'fdadmin/scheduled_jobs', action: 'execute_timer_workflow', scheduled_job: {}, acts_as_tenant: true, portal_id: nil}
        Workflow::ScheduleEventExecution.new.perform(args)
        current_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        expect(current_queue_size).to be > initial_queue_size
      end
    end

    it 'should fail if workflow node not present' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        initial_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        ticket = create_ticket
        first_event = @test_wf.events.first
        last_event = @test_wf.events.last
        timer_node = first_event.nodes.find_by(wf_node: 80001)
        args = {id: "#{ticket.id}_#{first_event.id}", mod_id: ticket.id, mod_human_display_id: ticket.human_display_id, mod_class: 'Helpdesk::Ticket', workflow_id: @test_wf.id, workflow_details: { name: @test_wf.name, workspace_id: @test_wf.workspace_id, module_type: @test_wf.module_type }, event_id: last_event.id, node_type: 'timer', wf_event_trigger_ids: [], observer_doer_id: User.first.id, observer_type: '', to_invoke: 'execute_timer_workflow', wf_process_id: 'fac96691-26cd-4e6d-be55-b87e8d90c79b', wf_jid: '6d91bf7230d9004b08632751', exec_wf_count: '2', node_id: 15661063, node_label: timer_node.label, time_delay: '1', time_delay_format: 'minutes', central_log_job_id: 'a4a1a177-d029-46c4-bf97-ddb0f61a8a0e', digest: '29a918fc142733185fc34bb5eec73998ba8badf531184ab5b701bda2ca2700aa', name_prefix: 'fdadmin_', path_prefix: nil, controller: 'fdadmin/scheduled_jobs', action: 'execute_timer_workflow', scheduled_job: {}, acts_as_tenant: true, portal_id: nil}
        Workflow::ScheduleEventExecution.new.perform(args)
        current_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        expect(current_queue_size).to be > initial_queue_size
      end
    end

    it 'should fail if workflow event not present' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        initial_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        ticket = create_ticket
        first_event = @test_wf.events.first
        @test_wf.events.last
        timer_node = first_event.nodes.find_by(wf_node: 80001)
        args = {id: "#{ticket.id}_#{first_event.id}", mod_id: ticket.id, mod_human_display_id: ticket.human_display_id, mod_class: 'Helpdesk::Ticket', workflow_id: @test_wf.id, workflow_details: { name: @test_wf.name, workspace_id: @test_wf.workspace_id, module_type: @test_wf.module_type }, event_id: 15661063, node_type: 'timer', wf_event_trigger_ids: [], observer_doer_id: User.first.id, observer_type: '', to_invoke: 'execute_timer_workflow', wf_process_id: 'fac96691-26cd-4e6d-be55-b87e8d90c79b', wf_jid: '6d91bf7230d9004b08632751', exec_wf_count: '2', node_id: timer_node.id, node_label: timer_node.label, time_delay: '1', time_delay_format: 'minutes', central_log_job_id: 'a4a1a177-d029-46c4-bf97-ddb0f61a8a0e', digest: '29a918fc142733185fc34bb5eec73998ba8badf531184ab5b701bda2ca2700aa', name_prefix: 'fdadmin_', path_prefix: nil, controller: 'fdadmin/scheduled_jobs', action: 'execute_timer_workflow', scheduled_job: {}, acts_as_tenant: true, portal_id: nil}
        Workflow::ScheduleEventExecution.new.perform(args)
        current_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        expect(current_queue_size).to be > initial_queue_size
      end
    end

    it 'should fail if workflow deactivated in waiting period' do
      Sidekiq::Worker.clear_all
      @test_wf.status = Workflow::STATES[:inactive]
      @test_wf.save!
      @test_wf.reload
      Sidekiq::Testing.fake! do
        initial_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        @test_wf.status = 2
        @test_wf.save(validate: false)
        @test_wf.reload
        ticket = create_ticket
        first_event = @test_wf.events.first
        last_event = @test_wf.events.last
        timer_node = first_event.nodes.find_by(wf_node: 80001)
        args = {id: "#{ticket.id}_#{first_event.id}", mod_id: ticket.id, mod_human_display_id: ticket.human_display_id, mod_class: 'Helpdesk::Ticket', workflow_id: @test_wf.id, workflow_details: { name: @test_wf.name, workspace_id: @test_wf.workspace_id, module_type: @test_wf.module_type }, event_id: last_event.id, node_type: 'timer', wf_event_trigger_ids: [], observer_doer_id: User.first.id, observer_type: '', to_invoke: 'execute_timer_workflow', wf_process_id: 'fac96691-26cd-4e6d-be55-b87e8d90c79b', wf_jid: '6d91bf7230d9004b08632751', exec_wf_count: '2', node_id: timer_node.id, node_label: timer_node.label, time_delay: '1', time_delay_format: 'minutes', central_log_job_id: 'a4a1a177-d029-46c4-bf97-ddb0f61a8a0e', digest: '29a918fc142733185fc34bb5eec73998ba8badf531184ab5b701bda2ca2700aa', name_prefix: 'fdadmin_', path_prefix: nil, controller: 'fdadmin/scheduled_jobs', action: 'execute_timer_workflow', scheduled_job: {}, acts_as_tenant: true, portal_id: nil}
        Workflow::ScheduleEventExecution.new.perform(args)
        current_queue_size = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].size
        expect(current_queue_size).to be > initial_queue_size
      end
    end
  end

  context 'Workflow context' do
    before(:each) do
      allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
      @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
      @account.ticket_fields.all_custom_fields.destroy_all
      Workflow::ProcessExecution.clear
      @account.all_workflows.reload
      @account.tags.destroy_all
    end

    it 'should not raise when workflow_run_id is nil for clear_context_data and workflow completes' do
      workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
          nodes: [
            filter_hash(20001, :any, 'ticket', 'tag_names', 'includes_any', ['sample'], Faker::Lorem.sentence(word_count: 1)),
            action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
          ]
        }]
      }
      create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(nil)
        ticket = create_ticket
        tags = ticket.tags.new({name: 'sample'})
        tags.save!
        ticket.update(status: 4)
        ticket.reload
        expect(ticket.urgency).to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
      end
    end

    it 'should raise exception when workflow_run_id is nil for store_context_data' do
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'ticket_action', value: 'update'}]},
                   flow: { 1 => 40001, 40001 => 2 }, label: 'Ticket is updated',
                   nodes: [
                     action_hash(40001, 'ticket', 'Send approval mail', 'send_approval_mail', Account.current.users.first.id.to_s)
                   ]
                 },
                 {
                   wf_node: 2,
                   data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'approval_status', from: '--', to: '--'}]},
                   flow: { 2 => { 1 => 40002 } }, label: 'Approval',
                   additional_config: { visible: 0, type: 1 },
                   nodes: [
                     action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
                   ]
                 }
        ]
      }
      create_consolidated_workflow(workflow_hash)
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Workflow::ExecutionJobTracker).to receive(:load_job_id).and_return(nil)
        ticket = create_ticket
        old_urgency = ticket.urgency
        ticket.update(status: 4)
        ticket.reload
        expect(ticket.urgency).to eq(old_urgency)
      end
    end
  end

  it 'parser placeholders configured in add task should not resolved if output data is blank' do
    p_subject = Faker::Lorem.sentence(word_count: 1)
    requester_name = Faker::Lorem.sentence(word_count: 1)
    @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
    sample_data = { helpdesk_ticket:{ subject: p_subject, description: Faker::Lorem.sentence(word_count: 1), email: Faker::Internet.email, phone: Faker::PhoneNumber.phone_number, name: requester_name}}.to_json
    # output_data = [{n: 'Root', t: 1, p: '$', id: 0, c: [{n: 'helpdesk_ticket', t: 1, p: '$.helpdesk_ticket',
    #                                                           id: 1, c: [{n: 'subject', t: 0, p: '$.helpdesk_ticket.subject', id: 2, c: []}, {n: 'description', t: 0, p: '$.helpdesk_ticket.description', id: 3, c: []},
    #                                                                        {n: 'email', t: 0, p: '$.helpdesk_ticket.email', id: 4, c: []}, {n: 'phone', t: 0, p: '$.helpdesk_ticket.phone', id: 5, c: []},
    #                                                                        {n: 'name', t: 0, p: '$.helpdesk_ticket.name', id: 6, c: []}]}]}]
    workflow_hash = {
      name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 50001 => {c: '2', r: '1'}, 40001 => {c: '2', r: '1' } },
      events: [{
                 wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'create' }] }, flow: { 1 => 50001}, label: Faker::Lorem.sentence(word_count: 1),
                 nodes: [
                   parser_hash(50001, sample_data, Faker::Lorem.sentence(word_count: 1), 1, [])
                 ]
      }]
    }
    p_workflow1 = create_consolidated_workflow(workflow_hash)
    put :node, format: :json, params: { id: p_workflow1.id, token: p_workflow1.updated_at.to_i, label: 'Add task', wf_node: 40001 , stage_id: 1, prev_node:{id:50001},
                                        data: { target: 'ticket',  actions: [{name: 'add_task', title: '{{ticket.id}}', note: 'ticket subject: {{ticket.subject}} Requester: {{P1.Root.helpdesk_ticket.name}}',
                                                                              group_belongs:'', assign_to:'', due_in:'1800', notify_before: '0', add_task0: '{{ticket.id}}', identity: 'add_task0'}]}.to_json, c: 3, r: 1 }
    p_workflow1.reload
    ticket = nil
    Sidekiq::Testing.inline! do
      ticket = create_ticket
    end
    ticket.reload
    ticket.itil_tasks.reload
    ticket.itil_tasks.size.should eql(1)
    ticket.itil_tasks.detect { |task| task.title =~ /#{ticket.display_id}/ && task.description =~ /#{ticket.subject}/ && task.description =~ /#{requester_name}/ }.should be_nil
    p_workflow1.destroy
    ticket.destroy
  end

  it 'should allow to save evaluate on when default value is set to nil' do
    workflow_hash = {
        name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
        status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
        events: [{
          wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
          nodes: [
            filter_hash(20001, :any, 'ticket', 'tag_names', 'includes_any', ['sample'], Faker::Lorem.sentence(word_count: 1)),
            action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', nil )
          ]
        }]
      }
    create_consolidated_workflow(workflow_hash)
    Sidekiq::Testing.inline! do
      ticket = create_ticket
      old_urgency = ticket.urgency
      tags = ticket.tags.new({name: 'sample'})
      tags.save!
      ticket.update(status: 4)
      ticket.reload
      expect(ticket.urgency).to eq(old_urgency)
    end
  end

  it 'should not raise exception when tags are present in ticket and workspace is changed' do
    @account.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
    @account.ticket_fields.all_custom_fields.destroy_all
    Workflow::ProcessExecution.clear
    @account.all_workflows.reload
    @account.tags.destroy_all
    new_workspace = create_workspace
    workflow_hash = {
      name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2), workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
      status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
      events: [{
        wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
        nodes: [
          filter_hash(20001, :any, 'ticket', 'tag_names', 'includes_any', ['sample'], Faker::Lorem.sentence(word_count: 1)),
          action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'workspace_id', new_workspace.display_id )
        ]
      }]
    }
    create_consolidated_workflow(workflow_hash)
    Sidekiq::Testing.inline! do
      ticket = create_ticket(workspace_id: Account.current.workspaces.primary_workspace.display_id
        )
      tags = ticket.tags.new({name: 'sample'})
      tags.save!
      ticket.update(status: 4)
      ticket.reload
      expect(ticket.tag_uses.first.workspace_id).to eq(new_workspace.display_id)
    end
  end

  context 'validate_delete_node_flow and should_use_delete_special_node?' do
    before do
      allow_any_instance_of(Account).to receive(:wf_exp_node?).and_return(true)
      allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)
    end

    context 'when testing should_use_delete_special_node? method' do
      before do
        @workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} })
        @workflow.reload
      end

      it 'should return true for invisible approval event with single node' do
        event = create_event({id: 2330, wf_node: 2, label: 'Approval Event', flow: {2 => 40001}, data: {performer: {'type' => '3'}, events: [{name: 'approval_status', value: '--'}]}, additional_config: {visible: 0, type: 1}}, @workflow.id)
        create_node({label: 'Approval Action', wf_node: 40001, data: {target: 'ticket', actions: [{name: 'priority', value: '1'}]}}, event.id)

        controller = Admin::TicketWorkflowsController.new
        controller.instance_variable_set(:@block, event)

        expect(controller.send(:should_use_delete_special_node?)).to be_truthy
      end

      it 'should return true for invisible orchestration event with single node' do
        event = create_event({id: 2331, wf_node: 3, label: 'Orchestration Event', flow: {3 => 40002}, data: {performer: {'type' => '3'}, events: [{name: 'orchestration_status', value: '--'}]}, additional_config: {visible: 0, type: 2}}, @workflow.id)
        create_node({label: 'Orchestration Action', wf_node: 40002, data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}}, event.id)

        controller = Admin::TicketWorkflowsController.new
        controller.instance_variable_set(:@block, event)

        expect(controller.send(:should_use_delete_special_node?)).to be_truthy
      end

      it 'should return true for invisible webrequest event with single node' do
        event = create_event({id: 2332, wf_node: 4, label: 'Webrequest Event', flow: {4 => 40003}, data: {performer: {'type' => '3'}, events: [{name: 'webrequest_status', value: '--'}]}, additional_config: {visible: 0, type: 3}}, @workflow.id)
        create_node({label: 'Webrequest Action', wf_node: 40003, data: {target: 'ticket', actions: [{name: 'priority', value: '3'}]}}, event.id)

        controller = Admin::TicketWorkflowsController.new
        controller.instance_variable_set(:@block, event)

        expect(controller.send(:should_use_delete_special_node?)).to be_truthy
      end

      it 'should return true for invisible timer event with single node' do
        event = create_event({id: 2333, wf_node: 5, label: 'Timer Event', flow: {5 => 40004}, data: {performer: {'type' => '3'}, events: [{name: 'timer_status', value: '--'}]}, additional_config: {visible: 0, type: 4}}, @workflow.id)
        create_node({label: 'Timer Action', wf_node: 40004, data: {target: 'ticket', actions: [{name: 'priority', value: '4'}]}}, event.id)

        controller = Admin::TicketWorkflowsController.new
        controller.instance_variable_set(:@block, event)

        expect(controller.send(:should_use_delete_special_node?)).to be_truthy
      end

      it 'should return false for visible event' do
        event = create_event({id: 2334, wf_node: 6, label: 'Visible Event', flow: {6 => 40005}, data: {performer: {'type' => '3'}, events: [{name: 'status', value: '--'}]}, additional_config: {visible: 1, type: 1}}, @workflow.id)
        create_node({label: 'Action', wf_node: 40005, data: {target: 'ticket', actions: [{name: 'priority', value: '1'}]}}, event.id)

        controller = Admin::TicketWorkflowsController.new
        controller.instance_variable_set(:@block, event)

        expect(controller.send(:should_use_delete_special_node?)).to be_falsey
      end

      it 'should return false for event with multiple nodes' do
        event = create_event({id: 2335, wf_node: 7, label: 'Multi Node Event', flow: {7 => [40006, 40007]}, data: {performer: {'type' => '3'}, events: [{name: 'status', value: '--'}]}, additional_config: {visible: 0, type: 1}}, @workflow.id)
        create_node({label: 'Action 1', wf_node: 40006, data: {target: 'ticket', actions: [{name: 'priority', value: '1'}]}}, event.id)
        create_node({label: 'Action 2', wf_node: 40007, data: {target: 'ticket', actions: [{name: 'priority', value: '2'}]}}, event.id)

        controller = Admin::TicketWorkflowsController.new
        controller.instance_variable_set(:@block, event)

        expect(controller.send(:should_use_delete_special_node?)).to be_falsey
      end

      it 'should return false for event without type' do
        event = create_event({id: 2336, wf_node: 8, label: 'No Type Event', flow: {8 => 40008}, data: {performer: {'type' => '3'}, events: [{name: 'status', value: '--'}]}, additional_config: {visible: 0}}, @workflow.id)
        create_node({label: 'Action', wf_node: 40008, data: {target: 'ticket', actions: [{name: 'priority', value: '1'}]}}, event.id)

        controller = Admin::TicketWorkflowsController.new
        controller.instance_variable_set(:@block, event)

        expect(controller.send(:should_use_delete_special_node?)).to be_falsey
      end

      it 'should return true for event with invalid type (method does not validate type value)' do
        event = create_event({id: 2337, wf_node: 9, label: 'Invalid Type Event', flow: {9 => 40009}, data: {performer: {'type' => '3'}, events: [{name: 'status', value: '--'}]}, additional_config: {visible: 0, type: 999}}, @workflow.id)
        create_node({label: 'Action', wf_node: 40009, data: {target: 'ticket', actions: [{name: 'priority', value: '1'}]}}, event.id)

        controller = Admin::TicketWorkflowsController.new
        controller.instance_variable_set(:@block, event)

        expect(controller.send(:should_use_delete_special_node?)).to be_truthy
      end

      it 'should return false for event with nil additional_config' do
        event = create_event({id: 2338, wf_node: 10, label: 'Nil Config Event', flow: {10 => 40010}, data: {performer: {'type' => '3'}, events: [{name: 'status', value: '--'}]}}, @workflow.id)
        create_node({label: 'Action', wf_node: 40010, data: {target: 'ticket', actions: [{name: 'priority', value: '1'}]}}, event.id)
        # Explicitly set additional_config to nil to test this edge case
        event.update!(additional_config: nil)

        controller = Admin::TicketWorkflowsController.new
        controller.instance_variable_set(:@block, event)

        expect(controller.send(:should_use_delete_special_node?)).to be_falsey
      end
    end

    context 'when testing validate_delete_node_flow method directly' do
      before do
        @workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'}} })
        @workflow.reload
        @event = create_event({id: 2330, wf_node: 2, label: 'Approval Event', flow: {2 => 40001}, data: {performer: {'type' => '3'}, events: [{name: 'approval_status', value: '--'}]}, additional_config: {visible: 0, type: 1}}, @workflow.id)
        @node = create_node({label: 'Approval Action', wf_node: 40001, data: {target: 'ticket', actions: [{name: 'priority', value: '1'}]}}, @event.id)
      end

      it 'should log error when should_use_delete_special_node? returns true' do
        controller = Admin::TicketWorkflowsController.new
        controller.instance_variable_set(:@block, @event)
        controller.instance_variable_set(:@workflow, @workflow)
        controller.instance_variable_set(:@node, @node)
        allow(controller).to receive(:should_use_delete_special_node?).and_return(true)

        expect(Rails.logger).to receive(:error).with(include('[WORKFLOW_FLOW_MISMATCH]'))

        controller.send(:validate_delete_node_flow)
      end

      it 'should not log error when should_use_delete_special_node? returns false' do
        controller = Admin::TicketWorkflowsController.new
        controller.instance_variable_set(:@block, @event)
        controller.instance_variable_set(:@workflow, @workflow)
        controller.instance_variable_set(:@node, @node)
        allow(controller).to receive(:should_use_delete_special_node?).and_return(false)

        expect(Rails.logger).not_to receive(:error)

        controller.send(:validate_delete_node_flow)
      end
    end
  end

  context 'pubish workflow having orch node' do
    it 'load_rochestration_apps returns empty result' do
      @account.all_workflows.where(module_id: 1).destroy_all

      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 70001 => {c: '2', r: '1'}} })
      workflow.reload
      first_event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                                  flow: {1 => 70001, 70001 => 2 }, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      web_args = { label: Faker::Name.name, wf_node: 55002, data: { request_type: 1, url: Faker::Internet.url, osr_config: {'name' => Faker::Name.name }, title: 'web1' }, additional_config: '--' }
      create_node(web_args, first_event.id)
      second_event = create_event({wf_node: 2, label: 'Priority is changed from any to any ',
                                   flow: {2 => 70001}, data: {events: []}}, workflow.id)
      args = { label: Faker::Name.name, wf_node: 70001 }
      args[:data] = { name: 'trigger_app', value: 'getUser', orch_configs: 'qwerty',
                      params: { 'user_key' => 'rwr', 'view_type' => 'as' }, app_name: 'zoom_-_orch', label_id: '1', osr_config: {} }
      @node = create_node(args, second_event.id)
      workflow.reload
      allow(controller).to receive(:load_orchestration_apps).and_return({})

      put :publish , format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i}
      workflow.reload
      assert workflow.status == Workflow::STATES[:active]
    end

    it 'publish fails' do
      @account.all_workflows.where(module_id: 1).destroy_all

      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 70001 => {c: '2', r: '1'}} })
      workflow.reload
      first_event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                                  flow: {1 => 70001, 70001 => 2 }, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      web_args = { label: Faker::Name.name, wf_node: 55002, data: { request_type: 1, url: Faker::Internet.url, osr_config: {'name' => Faker::Name.name }, title: 'web1' }, additional_config: '--' }
      create_node(web_args, first_event.id)
      second_event = create_event({wf_node: 2, label: 'Priority is changed from any to any ',
                                   flow: {2 => 70001}, data: {events: []}}, workflow.id)
      args = { label: Faker::Name.name, wf_node: 70001 }
      args[:data] = { name: 'trigger_app', value: 'getUser', orch_configs: 'qwerty',
                      params: { 'user_key' => 'rwr', 'view_type' => 'as' }, app_name: 'zoom_-_orch', label_id: '1', osr_config: {} }
      @node = create_node(args, second_event.id)
      workflow.reload

      mock_response = {
        installed_apps: {'gsuite_-_orch' => { id:'134', app_id:'133', version_id:'11341' }},
        non_installed_apps: {'zoom_-_orch' => { id: '8941', name: 'zoom_-_orch', type: 'marketplace', subscription_type: 'free', state: ['live'], categories: [{id: '136', name: 'Orchestration Apps', type: 'product', product: 'freshservice', global_category: {id: '94', name: 'Bots & Workflows'}}], locale: {texts: {display_name: 'Zoom - Orch'}} } }
      }
      allow(controller).to receive(:load_orchestration_apps).and_return(mock_response)

      put :publish , format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i}
      workflow.reload
      assert workflow.status == Workflow::STATES[:draft]
    end

    it 'publish succeeds' do
      @account.all_workflows.where(module_id: 1).destroy_all

      workflow = create_workflow({account_id: @account.id, module_id: 1, additional_config: {1 => {c: '1', r: '1'}, 70001 => {c: '2', r: '1'}} })
      workflow.reload
      first_event = create_event({wf_node: 1, label: 'Priority is changed from any to any ',
                                  flow: {1 => 70001, 70001 => 2 }, data: {events: [{name: 'priority', from: '--', to: '--'}]}}, workflow.id)
      web_args = { label: Faker::Name.name, wf_node: 55002, data: { request_type: 1, url: Faker::Internet.url, osr_config: {'name' => Faker::Name.name }, title: 'web1' }, additional_config: '--' }
      create_node(web_args, first_event.id)
      second_event = create_event({wf_node: 2, label: 'Priority is changed from any to any ',
                                   flow: {2 => 70001}, data: {events: []}}, workflow.id)
      args = { label: Faker::Name.name, wf_node: 70001 }
      args[:data] = { name: 'trigger_app', value: 'getUser', orch_configs: 'qwerty',
                      params: { 'user_key' => 'rwr', 'view_type' => 'as' }, app_name: 'zoom_-_orch', label_id: '1', osr_config: {} }
      @node = create_node(args, second_event.id)
      workflow.reload

      mock_response = {
        installed_apps: {'gsuite_-_orch' => { id:'134', app_id:'133', version_id:'11341' }},
        non_installed_apps: {'zoom_-_orchv2' => { id: '8941', name: 'zoom_-_orch', type: 'marketplace', subscription_type: 'free', state: ['live'], categories: [{id: '136', name: 'Orchestration Apps', type: 'product', product: 'freshservice', global_category: {id: '94', name: 'Bots & Workflows'}}], locale: {texts: {display_name: 'Zoom - Orch'}} } }
      }
      allow(controller).to receive(:load_orchestration_apps).and_return(mock_response)

      put :publish , format: :json, params: { id: workflow.id, token: workflow.updated_at.to_i}
      workflow.reload
      assert workflow.status == Workflow::STATES[:active]
    end
  end

  context 'workflow execution should start from main event and not from intermediate event' do
    it 'should execute only on main events' do
      @account.all_workflows.where(module_id: 1).destroy_all
      workflow_hash = {
        name: "#{Faker::Lorem.words(number: 2).join(' ')} #{SecureRandom.hex(4)}", description: '',
        status: Workflow::STATES[:active], position: 1, module_id: Workflow::WF_MODULES_LIST['ticket'], additional_config: { 1 => { c: '1', r: '1'}, 40001 => { c: '2', r: '1' }, 40002 => { c: '3', r: '1' } },
        events: [{
                   wf_node: 1, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'ticket_action', value: 'create'}]},
                   flow: { 1 => 40001, 40001 => 2 }, label: 'Ticket is created',
                   nodes: [action_hash(40001, 'ticket', 'set impact as medium', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:medium])]
                 },
                 {
                   wf_node: 2, data: {performer: {type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}"}, events: [{name: 'ticket_action', value: 'create'}]},
                   flow: { 2 => 40002 }, label: 'Ticket is created',
                   nodes: [action_hash(40002, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])]
                 }
        ]
      }
      workflow = create_consolidated_workflow(workflow_hash)
      events = workflow.events
      workflow_events = [events[0], events[1]]
      allow_any_instance_of(Workflow::ProcessExecution).to receive(:workflow_events_list_from_esv2).and_return(workflow_events)

      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
      end
      expect(ticket.reload.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:medium])
    end
  end
end
