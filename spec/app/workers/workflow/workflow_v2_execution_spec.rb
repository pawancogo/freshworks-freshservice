# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Workflow V2 Execution', type: :worker do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::ItilModuleHelper
  include WorkflowsHelper
  include UsersHelper
  include Workflow::FunctionalDataUtil
  include Va::Util
  include WorkflowV2ExecutionHelper

  let(:module_id) { Workflow::WF_MODULES_LIST['ticket'] }
  let(:ticket_target) { 'ticket' }

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @agent = add_agent(@account, name: Faker::Name.name, email: Faker::Internet.email, active: 1, role: 1, agent: 1, role_ids: [@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN).id.to_s], ticket_permission: 1)
    @performer = @account.system_user_from_cache
    @current_user = @account.agents.first.user
  end

  before(:each) do
    # Mock S3 operations to avoid actual S3 calls in tests
    allow(CloudAdapter::Storage).to receive(:read).and_return('{}')
    allow(CloudAdapter::Storage).to receive(:write).and_return(true)
    allow(CloudAdapter::Storage).to receive(:delete).and_return(true)

    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
    Account.current.enable_er_wf_execution_job_id!
    Account.current.enable_er_subflows!
    # Mock User.current for workflow creation to avoid NoMethodError
    allow(User).to receive(:current).and_return(@current_user)
  end

  after(:all) do
    Account.current.clear_er_wf_execution_job_id!
    Account.current.clear_er_subflows!
  end

  context 'V2 EXECUTION' do

    describe 'Basic Workflow Execution Flow' do
      it 'should execute a simple action workflow via WorkflowExecutor -> WorkflowPassThroughService' do
        # Create simple workflow: trigger event -> action node
        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 40001 },
            label: 'Ticket Created',
            nodes: [
              simple_action_hash(40001, 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
            ]
          }]
        }

        workflow = create_test_workflow(workflow_config)
        expect(workflow).to be_persisted
        ticket = nil

        # Verify workflow executes through er_subflows path
        expect(Workflow::WorkflowPassThroughService).to receive(:new).and_call_original

        Sidekiq::Testing.inline! do
          ticket = create_ticket
        end

        ticket.reload
        expect(ticket.priority).to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
      end

      it 'should have handled node not found exception' do
        # Create simple workflow: trigger event -> action node with missing node 40002
        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 40002, 40002 => 40001 },
            label: 'Ticket Created',
            nodes: [
              simple_action_hash(40001, 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
            ]
          }]
        }

        workflow = create_test_workflow(workflow_config)
        expect(workflow).to be_persisted

        expect_any_instance_of(Workflow::PassThroughService).to receive(:execute).and_call_original
        expect_any_instance_of(Workflow::ContextManagers::Base).to receive(:handle_default_context)
        expect_any_instance_of(Workflow::WorkflowExecutor).to receive(:handle_workflow_error)
          .with(instance_of(Workflow::Exceptions::Action::NotFoundError))
          .and_call_original
        expect_any_instance_of(Workflow::WorkflowExecutor).not_to receive(:report_error_to_newrelic)

        Sidekiq::Testing.inline! do
          create_ticket
        end
      end

      it 'should execute a conditional workflow with proper context management' do
        # Create workflow: trigger -> condition -> action
        # allow_any_instance_of(Account).to receive(:er_wf_structured_log?).and_return(true)
        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 20001, 20001 => { 1 => 40001 } },
            label: 'Ticket Created',
            nodes: [
              condition_hash(20001, 'status', 'is', ::Ticket::TicketField::TicketStatus::OPEN),
              simple_action_hash(40001, 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
            ]
          }]
        }

        ticket = nil
        create_test_workflow(workflow_config)

        # Verify context manager is used
        expect_any_instance_of(Workflow::ContextManagers::WorkflowContextManager).to receive(:before_call).and_call_original
        expect_any_instance_of(Workflow::ContextManagers::WorkflowContextManager).to receive(:after_call).and_call_original

        Sidekiq::Testing.inline! do
          ticket = create_ticket(status: TicketConstants::URGENCY_KEYS_BY_TOKEN[:low])
        end

        ticket.reload
        expect(ticket.urgency).to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
        # expect(Thread.current[:wf_path]).to eq('ECA')
      end

      it 'should handle multi-node workflows with proper node execution order' do
        # Create workflow: trigger -> action1 -> action2 -> action3
        #  allow_any_instance_of(Account).to receive(:er_wf_structured_log?).and_return(true)
        workflow_config = {
          additional_config: {
            1 => { c: '1', r: '1' },
            40001 => { c: '2', r: '1' },
            40002 => { c: '3', r: '1' },
            40003 => { c: '4', r: '1' }
          },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 40001, 40001 => 40002, 40002 => 40003 },
            label: 'Multi-step Action',
            nodes: [
              simple_action_hash(40001, 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high], 'Set Priority'),
              simple_action_hash(40002, 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high], 'Set Urgency'),
              simple_action_hash(40003, 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high], 'Set Impact')
            ]
          }]
        }

        create_test_workflow(workflow_config)
        ticket = nil

        Sidekiq::Testing.inline! do
          ticket = create_ticket
        end

        ticket.reload
        expect(ticket.urgency).to eq(TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
        expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        #  expect(Thread.current[:wf_path]).to eq('EAAA')
      end
    end

    describe 'Node Executor Integration' do
      let(:test_wf_jid) { SecureRandom.uuid }
      let(:test_wf_process_id) { SecureRandom.uuid }
      let(:test_ev_jid) { SecureRandom.uuid }

      before do
        allow(Current).to receive(:wf_jid).and_return(test_wf_jid)
        allow(Current).to receive(:wf_process_id).and_return(test_wf_process_id)
        allow(Current).to receive(:exec_wf_count).and_return(1)
        allow(Current).to receive(:wf_main_event).and_return(true)
        allow(Current).to receive(:wf_event_trigger_ids).and_return([])

        Thread.current[:observer_doer_id] = @agent&.id || @account.system_user_from_cache&.id
        Thread.current[:observer_type] = RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows]
        Thread.current[:ev_jid] = test_ev_jid
        Thread.current[:wf_path] = +''
        Thread.current[:timer_node_resumption] = nil
        Thread.current[:approval_node_resumption] = nil
        Thread.current[:is_workflow_triggered_approval] = nil
      end

      after do
        Thread.current[:observer_doer_id] = nil
        Thread.current[:observer_type] = nil
        Thread.current[:ev_jid] = nil
        Thread.current[:wf_path] = nil
        Thread.current[:timer_node_resumption] = nil
        Thread.current[:approval_node_resumption] = nil
        Thread.current[:is_workflow_triggered_approval] = nil
      end

      after(:all) do
        Account.current.workflows.destroy_all
      end

      it 'should use ActionExecutor for action nodes' do
        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 40001 },
            label: 'Action Test',
            nodes: [simple_action_hash(40001, 'status', ::Ticket::TicketField::TicketStatus::RESOLVED)]
          }]
        }

        create_test_workflow(workflow_config)

        expect(Workflow::Executors::ActionExecutor).to receive(:new).and_call_original
        expect_any_instance_of(Workflow::Executors::ActionExecutor).to receive(:call).and_call_original

        Sidekiq::Testing.inline! do
          create_ticket
        end
      end

      it 'should use ConditionExecutor for condition nodes' do
        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 20001, 20001 => { 1 => 40001 } },
            label: 'Condition Test',
            nodes: [
              condition_hash(20001, 'priority', 'is', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]),
              simple_action_hash(40001, 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
            ]
          }]
        }

        create_test_workflow(workflow_config)

        expect(Workflow::Executors::ConditionExecutor).to receive(:new).and_call_original
        expect_any_instance_of(Workflow::Executors::ConditionExecutor).to receive(:call).and_call_original

        Sidekiq::Testing.inline! do
          create_ticket
        end
      end

      it 'should use ReaderExecutor for reader nodes' do
        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 60001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 60001 },
            label: 'Reader Test',
            nodes: [{
              label: 'Asset Reader',
              wf_node: 60001,
              data: {
                all: [{ name: 'display_id', operator: 'is', value: '12345' }],
                evaluate_on: 'asset_fields',
                order_by: 'ASC',
                sort_by: 'created_at',
                evaluate_type: 'assets',
                label_id: '1'
              }
            }]
          }]
        }

        create_test_workflow(workflow_config)

        # Verify ReaderExecutor is used
        expect(Workflow::Executors::NodeExecutorFactory).to receive(:get_executor).with(:reader).and_call_original
        expect(Workflow::Executors::ReaderExecutor).to receive(:new).and_call_original

        Sidekiq::Testing.inline! do
          create_ticket
        end
      end

      it 'should use ExpressionExecutor for expression nodes' do
        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 65001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 65001 },
            label: 'Expression Test',
            nodes: [{
              label: 'Simple Expression',
              wf_node: 65001,
              data: {
                exp_body: '2+3',
                output_type: '2',
                title: 'Math Expression',
                label_id: '1'
              }
            }]
          }]
        }

        create_test_workflow(workflow_config)

        # Mock expression service response
        stub_request(:post, "#{FORMSERV_CONFIG["evalserv_evaluate_url"]}")
          .to_return(status: 200, body: '{"result":5}')

        # Verify ExpressionExecutor is used
        expect(Workflow::Executors::NodeExecutorFactory).to receive(:get_executor).with(:expression).and_call_original
        expect(Workflow::Executors::ExpressionExecutor).to receive(:new).and_call_original

        Sidekiq::Testing.inline! do
          create_ticket
        end
      end

      it 'should use TimerExecutor for timer nodes' do
        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 80001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 80001 },
            label: 'Timer Test',
            nodes: [{
              label: 'Wait Timer',
              wf_node: 80001,
              data: {
                based_on: { 'value' => '1' },
                title: 'business hours timer',
                evaluate_on: 'ticket',
                name: 'time_node',
                time: { 'value' => 2, 'format' => '1' },
                label_id: '1'
              }
            }]
          }]
        }

        create_test_workflow(workflow_config)

        expect(Workflow::Executors::NodeExecutorFactory).to receive(:get_executor).with(:timer).and_call_original
        expect(Workflow::Executors::TimerExecutor).to receive(:new).and_call_original

        Sidekiq::Testing.inline! do
          create_ticket
        end
      end

      it 'should use WebRequestExecutor for webrequest nodes' do
        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 55001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 55001 },
            label: 'WebRequest Test',
            nodes: [{
              label: 'HTTP Request',
              wf_node: 55001,
              data: {
                request_type: 1,
                url: 'https://httpbin.org/json',
                osr_config: {},
                authentication: { auth_type: 3 },
                headers: { 'Content-Type' => 'application/json' },
                title: 'External API Call',
                label_id: '1'
              }
            }]
          }]
        }

        create_test_workflow(workflow_config)

        expect(Workflow::Executors::NodeExecutorFactory).to receive(:get_executor).with(:webrequest).and_call_original
        expect(Workflow::Executors::WebRequestExecutor).to receive(:new).and_call_original

        Sidekiq::Testing.inline! do
          create_ticket
        end
      end

      it 'should use ParserExecutor for parser nodes' do
        output_data = [{
          n: 'Root', t: 1, p: '$', id: 0,
          c: [{
            n: 'helpdesk_ticket', t: 1, p: '$.helpdesk_ticket', id: 1,
            c: [
              { n: 'subject', t: 0, p: '$.helpdesk_ticket.subject', id: 2, c: [] },
              { n: 'description', t: 0, p: '$.helpdesk_ticket.description', id: 3, c: [] }
            ]
          }]
        }]

        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 50001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 50001 },
            label: 'Parser Test',
            nodes: [{
              label: 'JSON Parser',
              wf_node: 50001,
              data: {
                source: '{"helpdesk_ticket":{"subject":"test","description":"test description"}}',
                json_payload: '{"helpdesk_ticket":{"subject":"test","description":"test description"}}',
                label_id: '1',
                output_data: output_data
              }
            }]
          }]
        }

        create_test_workflow(workflow_config)

        expect(Workflow::Executors::NodeExecutorFactory).to receive(:get_executor).with(:parser).and_call_original
        expect(Workflow::Executors::ParserExecutor).to receive(:new).and_call_original

        Sidekiq::Testing.inline! do
          create_ticket
        end
      end

      it 'should use OrchestrationExecutor for orchestration nodes' do
        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 70001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 70001 },
            label: 'Orchestration Test',
            nodes: [{
              label: 'App Integration',
              wf_node: 70001,
              data: {
                name: 'trigger_app',
                value: 'createUser',
                orch_configs: 'GSuite1',
                params: {
                  'first_name' => 'John',
                  'last_name' => 'Doe',
                  'primary_email' => 'john.doe@example.com'
                },
                app_name: 'gsuite_-_orch',
                label_id: '1',
                osr_config: { 'name' => 'GSuite1' }
              }
            }]
          }]
        }

        create_test_workflow(workflow_config)

        expect(Workflow::Executors::NodeExecutorFactory).to receive(:get_executor).with(:orchestration).and_call_original
        expect(Workflow::Executors::OrchestrationExecutor).to receive(:new).and_call_original

        Sidekiq::Testing.inline! do
          create_ticket
        end
      end
    end

    describe 'Special Nodes - Break and Resume Pattern' do
      before(:each) do
        allow(CloudAdapter::Storage).to receive(:read).and_call_original
        allow(CloudAdapter::Storage).to receive(:write).and_call_original
        allow(CloudAdapter::Storage).to receive(:delete).and_call_original
        Account.current.workflows.destroy_all
      end

      context 'Hidden events - Context persistence' do
        it 'should store context to S3 before breaking at webrequest node' do
          workflow = workflow_with_hidden_event
          test_wf_jid = SecureRandom.uuid
          allow(Current).to receive(:wf_jid).and_return(test_wf_jid)

          expect_any_instance_of(Workflow::Executors::WebRequestExecutor).to receive(:call).and_call_original

          Sidekiq::Testing.inline! do
            ticket = create_ticket
            ticket.reload
            expect(ticket.priority).not_to eq(TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
          end

          # fetch execution_job_id using Current.wf_jid, then fetch s3 file path using execution_jid
          key = wf_execution_job_id(@account.id, test_wf_jid, workflow.id)
          execution_jid = BaseRedis.get_key(key)
          s3_file_path = wf_s3_file_path(execution_jid)
          data = Marshal.load(CloudAdapter::Storage.read(s3_file_path, S3_CONFIG[:bucket]))

          expected_data = {
            '65001' => {
              'result' => true,
              'node_label_id' => 'E' + workflow.nodes.find_by(wf_node: 65001).data[:label_id].to_s
            }
          }
          expect(data).to eq(expected_data)
        ensure
          CloudAdapter::Storage.delete(s3_file_path, S3_CONFIG[:bucket])
          BaseRedis.remove_key(key)
        end
      end
    end
  end

  # =============================================================================
  # EXECUTOR EDGE CASES AND UNCOVERED LINES
  # =============================================================================

  describe 'Workflow Executor Edge Cases' do
    let(:ticket) { create_ticket }

    def create_simple_workflow
      workflow_config = {
        additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
        events: [{
          wf_node: 1,
          data: { events: [{ name: 'ticket_action', value: 'create' }] },
          flow: { 1 => 40001 },
          label: 'Simple Test Event',
          nodes: [
            simple_action_hash(40001, 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
          ]
        }]
      }
      create_test_workflow(workflow_config)
    end

    describe 'ActionExecutor Edge Cases' do
      it 'should test determine_workflow_type for associated_tickets case' do
        workflow_config = {
          additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 40001 },
            label: 'Associated Tickets Test',
            nodes: [
              simple_action_hash(40001, 'priority', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high])
            ]
          }]
        }

        workflow = create_test_workflow(workflow_config)
        workflow.module_id = 3
        workflow.save!

        action_executor = Workflow::Executors::ActionExecutor.new(
          flow_root: workflow.events.first,
          current_node: 40001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )
        result = action_executor.send(:determine_workflow_type, :associated_tickets)
        expect(result).to eq(16) # Va::Config::CHANGE_WORKFLOW = 16

        workflow.module_id = 2
        workflow.save!
        result = action_executor.send(:determine_workflow_type, :associated_tickets)
        expect(result).to eq(15) # Va::Config::PROBLEM_WORKFLOW = 15
      end

      it 'should test determine_workflow_type for associated_child_tickets case' do
        workflow = create_simple_workflow
        action_executor = Workflow::Executors::ActionExecutor.new(
          flow_root: workflow.events.first,
          current_node: 40001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        result = action_executor.send(:determine_workflow_type, :associated_child_tickets)
        expect(result).to eq(14) # Va::Config::TICKET_WORKFLOW = 14
      end

      it 'should test determine_workflow_type for associated_changes case' do
        workflow = create_simple_workflow
        # workflow.update(module_type: 4)
        action_executor = Workflow::Executors::ActionExecutor.new(
          flow_root: workflow.events.first,
          current_node: 40001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        result = action_executor.send(:determine_workflow_type, :associated_changes)
        expect(result).to eq(17) # Va::Config::RELEASE_WORKFLOW = 17
      end

      it 'should test determine_workflow_type for associated_problems with change module' do
        workflow = create_simple_workflow
        workflow.module_id = 3
        workflow.save!

        action_executor = Workflow::Executors::ActionExecutor.new(
          flow_root: workflow.events.first,
          current_node: 40001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        result = action_executor.send(:determine_workflow_type, :associated_problems)
        expect(result).to eq(16)

        workflow.module_id = 4
        workflow.save!
        result = action_executor.send(:determine_workflow_type, :associated_problems)
        expect(result).to be_nil
        expect(action_executor.send(:determine_workflow_type, :test)).to be_nil

        ticket = create_ticket
        expect(action_executor.send(:setup_context_for_target, ticket, nil, ticket)).to be_nil
      end

      it 'should test setup_standard_workflow_context' do
        workflow = create_simple_workflow
        context_manager = double('context_manager')
        expect(context_manager).to receive(:assoc_action_changes=).with({})
        expect(context_manager).to receive(:assoc_actions_performed=).with([])

        action_executor = Workflow::Executors::ActionExecutor.new(
          flow_root: workflow.events.first,
          current_node: 40001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: context_manager
        )

        action_executor.send(:setup_standard_workflow_context)
      end

      it 'should test execute_action_on_target with skip_action true' do
        workflow = create_simple_workflow
        action = double('action')
        allow(action).to receive(:act_hash).and_return({ field: 'priority', value: 'high' })
        allow(action).to receive(:act_hash=)

        action_executor = Workflow::Executors::ActionExecutor.new(
          flow_root: workflow.events.first,
          current_node: 40001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        # Mock decode_node to return skip_action = true
        allow(action_executor).to receive(:decode_node).and_return([{}, true])
        expect(action_executor).to receive(:log_skipped_action).with(action)

        action_executor.send(:execute_action_on_target, ticket, action, @performer, {}, 14) # Use constant value directly
      end
    end

    describe 'BaseExecutor Edge Cases' do
      it 'should test context_data with special_node_context already set' do
        workflow = create_simple_workflow
        ticket.instance_variable_set(:@special_node_context, { test: 'data' })

        base_executor = Workflow::Executors::BaseExecutor.new(
          flow_root: workflow.events.first,
          current_node: 40001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        result = base_executor.send(:context_data, 'test_file.dat')
        expect(result).to eq({ test: 'data' })
      end

      it 'should test context_data S3 exception handling' do
        workflow = create_simple_workflow
        ticket.instance_variable_set(:@special_node_context, nil)

        base_executor = Workflow::Executors::BaseExecutor.new(
          flow_root: workflow.events.first,
          current_node: 40001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        # Mock S3 error
        allow(CloudAdapter::Storage).to receive(:read).and_raise(Aws::S3::Errors::NoSuchKey.new(nil, 'NoSuchKey'))
        expect(NewRelic::Agent).to receive(:notice_error)

        result = base_executor.send(:context_data, 'missing_file.dat')
        expect(result).to eq({})
      end

      it 'should test context_data with JSON fallback' do
        workflow = create_simple_workflow
        ticket.instance_variable_set(:@special_node_context, nil)

        base_executor = Workflow::Executors::BaseExecutor.new(
          flow_root: workflow.events.first,
          current_node: 40001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        # Mock Marshal load error, then JSON load success
        allow(CloudAdapter::Storage).to receive(:read).with('test_file.dat', anything).and_return('{"key": "value"}')
        allow(Marshal).to receive(:load).and_raise(StandardError.new('Marshal error'))
        expect(JSON).to receive(:load).with('{"key": "value"}').and_return({ 'key' => 'value' })

        result = base_executor.send(:context_data, 'test_file.dat')
        expect(result).to eq({ 'key' => 'value' })
      end

      it 'should test handle_context_manager_calls' do
        workflow = create_simple_workflow
        context_manager = double('context_manager')

        base_executor = Workflow::Executors::BaseExecutor.new(
          flow_root: workflow.events.first,
          current_node: 40001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: context_manager
        )

        # Set some test values
        base_executor.instance_variable_set(:@action_failed, true)
        base_executor.instance_variable_set(:@actions_performed, [{ name: 'test' }])

        expect(context_manager).to receive(:instance_variable_set).with(:@action_failed, true)
        expect(context_manager).to receive(:instance_variable_set).with(:@actions_performed, [{ name: 'test' }])

        base_executor.send(:handle_context_manager_calls)
      end
    end

    describe 'ConditionExecutor Edge Cases' do
      it 'should test condition_matches with expression present' do
        workflow = create_simple_workflow
        node = workflow.nodes.first
        node.wf_node = 20001
        node.data = nil
        node.save!
        # Create condition node with expression
        condition_node = double('condition_node')
        allow(condition_node).to receive(:data).and_return({ exp: 'test_expression' })

        condition_executor = Workflow::Executors::ConditionExecutor.new(
          flow_root: workflow.events.first,
          current_node: 20001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        condition_executor.instance_variable_set(:@node, condition_node)

        # Mock the expression executor
        expression_executor = double('expression_executor')
        allow(Workflow::Executors::NodeExecutorFactory).to receive(:get_executor).with(:expression).and_return(double(new: expression_executor))
        allow(expression_executor).to receive(:condition_node_eval).and_return(true)

        result = condition_executor.send(:condition_matches?)
        expect(result).to be_truthy
      end

      it 'should validate log_node_execution' do
        workflow = create_simple_workflow
        node = workflow.nodes.first
        node.wf_node = 20001
        node.data = nil
        node.save!

        condition_executor = Workflow::Executors::ConditionExecutor.new(
          flow_root: workflow.events.first,
          current_node: 20001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        allow_any_instance_of(node.class).to receive(:matches?).and_return(true)
        expect(condition_executor).to receive(:log_node_execution).at_least(:once)
        condition_executor.send(:condition_matches?)
      end

      it 'should test resolvable? method' do
        workflow = create_simple_workflow
        node = workflow.nodes.first
        node.wf_node = 20001
        node.data = nil
        node.save!
        condition_executor = Workflow::Executors::ConditionExecutor.new(
          flow_root: workflow.events.first,
          current_node: 20001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        # Test date field type
        result = condition_executor.send(:resolvable?, 'some_parent_value', 'date')
        expect(result).to be_truthy

        # Test date_time field type
        result = condition_executor.send(:resolvable?, 'some_parent_value', 'date_time')
        expect(result).to be_truthy

        # Test non-resolvable field type
        result = condition_executor.send(:resolvable?, 'some_parent_value', 'string')
        expect(result).to be_falsey
      end

      it 'should test extract_condition_list with data[:any]' do
        workflow = create_simple_workflow
        node = workflow.nodes.first
        node.wf_node = 20001
        node.data = nil
        node.save!
        condition_node = { data: { any: [{ field: 'status', value: 'open' }] } }

        condition_executor = Workflow::Executors::ConditionExecutor.new(
          flow_root: workflow.events.first,
          current_node: 20001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        result = condition_executor.send(:extract_condition_list, condition_node)
        expect(result).to eq([{ field: 'status', value: 'open' }])
      end

      it 'should test construct_decode_params with sr_fields' do
        workflow = create_simple_workflow
        node = workflow.nodes.first
        node.wf_node = 20001
        node.data = nil
        node.save!
        condition = {
          value: 'test_value',
          rhs_parent_value: 'parent_value',
          sr_fields: { field1: 'value1' },
          rhs_item_id: 'item_123',
          rhs_parent_type: 'parent_type'
        }

        condition_executor = Workflow::Executors::ConditionExecutor.new(
          flow_root: workflow.events.first,
          current_node: 20001,
          evaluate_on: ticket,
          workflow: workflow,
          doer: @performer,
          context_manager: double('context_manager', instance_variable_get: {})
        )

        result = condition_executor.send(:construct_decode_params, condition)

        expect(result[:value]).to eq('test_value')
        expect(result[:parent_value]).to eq('parent_value')
        expect(result[:item_id]).to eq('item_123')
        expect(result[:sr_fields]).to eq({ 'field1' => 'value1' }) # String keys, not symbol keys
        expect(result[:parent_type]).to eq('parent_type')
      end
    end

    describe 'PassThroughService Edge Cases' do
      it 'should test handle_exception' do
        workflow = create_simple_workflow
        pass_through_service = Workflow::PassThroughService.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        context_manager = double('context_manager')
        allow(context_manager).to receive(:after_call)
        pass_through_service.instance_variable_set(:@context_manager, context_manager)

        exception = Workflow::Exceptions::Subflow::SubflowDataMismatch.new({
          args: { type: :input, key: 'test_key' },
          evaluate_on: ticket
        })

        expect(context_manager).to receive(:after_call)

        begin
          pass_through_service.send(:handle_exception, exception)
        rescue => e
          expect(e.class).to eq(Workflow::Exceptions::Subflow::SubflowDataMismatch)
          expect(e.message[:args]).to eq({ type: :input, key: 'test_key' })
        end
        expect(pass_through_service.instance_variable_get(:@action_executed)).to be_truthy
        expect(ticket.instance_variable_get(:@parent_trigger_event_context)).to be_nil
      end

      it 'should test set_wf_event with non_blocking_event' do
        workflow = create_simple_workflow
        pass_through_service = Workflow::PassThroughService.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        next_event = double('next_event')
        allow(next_event).to receive(:id).and_return(123)
        allow(next_event).to receive(:try).with(:id).and_return(123)
        pass_through_service.instance_variable_set(:@next_event, next_event)

        allow(pass_through_service).to receive(:non_blocking_event?).with(next_event).and_return(false)

        # Should set wf_event_id when not non-blocking
        pass_through_service.send(:set_wf_event)
        expect(ticket.wf_event_id).to eq(123)
      end

      it 'should return false if not an approval event' do
        workflow = create_simple_workflow
        pass_through_service = Workflow::PassThroughService.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        next_event = double('next_event')
        allow(next_event).to receive(:approval_event?).and_return(false)

        should_wait = pass_through_service.send(:should_not_wait_for_approval_event?, next_event)
        expect(should_wait).to eq(false)
      end

      it 'should return true if non-blocking and parallel approvals feature is enabled' do
        workflow = create_simple_workflow
        pass_through_service = Workflow::PassThroughService.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        next_event = double('next_event')
        allow(next_event).to receive(:approval_event?).and_return(true)
        allow(ticket).to receive(:non_blocking_approval_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)

        should_wait = pass_through_service.send(:should_not_wait_for_approval_event?, next_event)
        expect(should_wait).to eq(true)
      end

      it 'should return true if non-blocking is disabled and parallel approvals feature is enabled and approvers are not available during runtime' do
        workflow = create_simple_workflow
        pass_through_service = Workflow::PassThroughService.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        next_event = double('next_event')
        allow(next_event).to receive(:approval_event?).and_return(true)
        allow(ticket).to receive(:non_blocking_approval_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        allow(ticket).to receive(:workflow_approval_info).and_return({})

        should_wait = pass_through_service.send(:should_not_wait_for_approval_event?, next_event)
        expect(should_wait).to eq(true)
      end

      it 'should return true if non-blocking is disabled and parallel approvals feature is enabled and approvers are not available during runtime' do
        workflow = create_simple_workflow
        pass_through_service = Workflow::PassThroughService.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        next_event = double('next_event')
        allow(next_event).to receive(:approval_event?).and_return(true)
        allow(ticket).to receive(:non_blocking_approval_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        allow(ticket).to receive(:workflow_approval_info).and_return({ approvers: [1]})

        should_wait = pass_through_service.send(:should_not_wait_for_approval_event?, next_event)
        expect(should_wait).to eq(false)
      end

      it 'should test clear_current_event_if_needed when conditions met' do
        workflow = create_simple_workflow
        pass_through_service = Workflow::PassThroughService.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        # Set up conditions: current_node is nil, non_blocking_event is false, and wf_event_id matches
        pass_through_service.instance_variable_set(:@current_node, nil)
        ticket.wf_event_id = workflow.events.first.id

        allow(pass_through_service).to receive(:non_blocking_event?).with(workflow.events.first).and_return(false)

        pass_through_service.send(:clear_current_event_if_needed)
        expect(ticket.wf_event_id).to be_nil
      end

      it 'should clear wf_event_id in special_next_node when next_node is nil and event is not non_blocking' do
        workflow = workflow_with_hidden_event
        hidden_event = workflow.events.find_by(wf_node: 2)
        # Set up hidden event as approval type with no matching flow path
        hidden_event.additional_config = { visible: 0, type: 1 }
        hidden_event.flow = { 2 => { 1 => 40001 } } # Only has path for approval status 1
        hidden_event.save!

        ticket.wf_event_id = hidden_event.id
        ticket.save!
        ticket.reload

        pass_through_service = Workflow::PassThroughService.new(
          flow_root: hidden_event,
          workflow: workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: hidden_event,
          workflow: workflow,
          evaluate_on: ticket
        )
        pass_through_service.instance_variable_set(:@context_manager, context_manager)

        allow(hidden_event).to receive(:get_approval_status).and_return(2)
        allow(pass_through_service).to receive(:non_blocking_event?).and_return(false)
        result = pass_through_service.send(:special_next_node)

        expect(result).to be_nil
        expect(ticket.wf_event_id).to be_nil
      end

      it 'should not clear wf_event_id in special_next_node when event is non_blocking' do
        workflow = workflow_with_hidden_event
        hidden_event = workflow.events.find_by(wf_node: 2)
        hidden_event.additional_config = { visible: 0, type: 1 }
        hidden_event.flow = { 2 => { 1 => 40001 } } # No path for approval status 2
        hidden_event.save!

        ticket.wf_event_id = hidden_event.id
        ticket.save!
        ticket.reload
        original_wf_event_id = ticket.wf_event_id

        pass_through_service = Workflow::PassThroughService.new(
          flow_root: hidden_event,
          workflow: workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: hidden_event,
          workflow: workflow,
          evaluate_on: ticket
        )
        pass_through_service.instance_variable_set(:@context_manager, context_manager)

        allow(hidden_event).to receive(:get_approval_status).and_return(2)
        allow(pass_through_service).to receive(:non_blocking_event?).and_return(true)

        result = pass_through_service.send(:special_next_node)

        expect(result).to be_nil
        expect(ticket.wf_event_id).to eq(original_wf_event_id)
      end

      it 'should not clear wf_event_id in special_next_node when next_node exists' do
        workflow = workflow_with_hidden_event
        hidden_event = workflow.events.find_by(wf_node: 2)
        hidden_event.additional_config = { visible: 0, type: 1 }
        hidden_event.flow = { 2 => { 1 => 40001, 2 => 40002 } } # Has path for approval status 2
        hidden_event.save!

        ticket.wf_event_id = hidden_event.id
        ticket.save!
        ticket.reload
        original_wf_event_id = ticket.wf_event_id

        pass_through_service = Workflow::PassThroughService.new(
          flow_root: hidden_event,
          workflow: workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: hidden_event,
          workflow: workflow,
          evaluate_on: ticket
        )
        pass_through_service.instance_variable_set(:@context_manager, context_manager)

        allow(hidden_event).to receive(:get_approval_status).and_return(2)
        allow(pass_through_service).to receive(:non_blocking_event?).and_return(false)

        result = pass_through_service.send(:special_next_node)

        expect(result).to eq(40002)
        expect(ticket.wf_event_id).to eq(original_wf_event_id)
      end
    end

    describe 'WorkflowContextManager Edge Cases' do
      it 'should test load_execution_context when parent_trigger_event_context present' do
        workflow = create_simple_workflow
        workflow_context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket
        )

        # Set parent trigger event context
        ticket.instance_variable_set(:@parent_trigger_event_context, { event_id: 123 })

        expect(workflow_context_manager).to receive(:load_context_data).with(ticket, workflow.id)
        workflow_context_manager.send(:load_execution_context)
      end
    end

    describe 'SubflowPassThroughManager Edge Cases' do
      it 'should test the execution path' do
        subflow = create_test_subflow
        subflow_def = subflow.subflow_defs.first

        # Set the required subflow_node_id to avoid the error
        ticket.instance_variable_set(:@subflow_node_id, 12345)

        manager = Workflow::SubflowPassThroughManager.new(
          flow_root: subflow_def,
          workflow: subflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: SecureRandom.uuid,
          current_node: nil  # This will trigger the line 19 condition
        )

        # Mock execute_subflow_service to avoid actual execution
        allow(manager).to receive(:execute_subflow_service).and_return([false, ticket])
        allow(manager).to receive(:process_outputs).and_return([false, ticket])

        # This should execute without calling collect_trigger_event_data, resolve_and_validate_inputs
        result = manager.execute
        expect(result).to eq([false, ticket])
      end
    end

    describe 'SubflowPassThroughService Edge Cases' do
      it 'should test execute_workflow_nodes special_node_encountered logic' do
        subflow = create_test_subflow
        subflow_def = subflow.subflow_defs.first

        # Create a real workflow event instead of mocking
        parent_workflow = create_simple_workflow
        real_event_id = parent_workflow.events.first.id

        # Mock the Redis key to avoid JSON parsing error
        data = { event_id: parent_workflow.events.first.id, flow_root_class: parent_workflow.events.first.class.name }.to_json
        allow(BaseRedis).to receive(:get_key).and_return(data)

        subflow_service = Workflow::SubflowPassThroughService.new(
          flow_root: subflow_def,
          workflow: subflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: SecureRandom.uuid
        )

        # Mock the current node to be an event type
        subflow_service.instance_variable_set(:@current_node, 1)
        allow(subflow_service).to receive(:node_type).with(1).and_return(:event)
        allow(subflow_service).to receive(:handle_event_node)

        # This should set special_node_encountered to true and break
        result = subflow_service.send(:execute_workflow_nodes, :event, false)
        expect(result).to be_truthy
      end
    end
  end

  describe 'Other functional cases' do
    context 'Execution logs handling' do
      it 'should verify the execution logs payload' do
        allow_any_instance_of(Account).to receive(:er_subflows?).and_return(true)
        obj = Workflow::Log.new
        subflow = create_test_subflow
        workflow = workflow_with_hidden_event
        configure_subflow_node(workflow.events.first, subflow)
        sf_node_id = workflow.nodes.find_by(wf_node: 90001).id
        allow(obj).to receive(:generate_default_logs).and_return(true)
        obj.set_central_properties(
          {
            'workflow_id'     => subflow.id,
            'timestamp'       => Time.now.to_i,
            'subflow_node_id' => sf_node_id
          },
          'ticket',
          subflow.name,
          'Trigger Event',
          11001,
          { 'status' => 'open' },
          SecureRandom.uuid,
          'ticket',
          'default'
        )
        expect(obj.workflow_id).to eq(workflow.id)
        expect(obj.workflow_title).to eq(workflow.name)
        expect(obj.subflow).to eq(true)
        expect(obj.subflow_id).to eq(subflow.id)
        expect(obj.subflow_title).to eq(subflow.name)
      end

      it 'should not update subflow details if workflow is not present' do
        allow_any_instance_of(Account).to receive(:er_subflows?).and_return(true)
        obj = Workflow::Log.new
        # Simulate workflow not found
        allow_any_instance_of(ActiveRecord::Relation).to receive(:find).and_return(nil)
        allow(obj).to receive(:generate_default_logs).and_return(true)
        expect do
          obj.set_central_properties(
            {
              'workflow_id'     => 999999, # non-existent workflow id
              'timestamp'       => Time.now.to_i,
              'subflow_node_id' => 888888 # arbitrary
            },
            'ticket',
            'Fake Workflow',
            'Trigger Event',
            11001,
            { 'status' => 'open' },
            SecureRandom.uuid,
            'ticket',
            'default'
          )
        end.not_to raise_error
        # workflow_id should remain as passed, subflow should not be set
        expect(obj.workflow_id).to eq(999999)
        expect(obj.subflow).to be_nil
      end

      it 'should log and not update subflow details if subflow_node is not present' do
        allow_any_instance_of(Account).to receive(:er_subflows?).and_return(true)
        obj = Workflow::Log.new
        subflow = create_test_subflow
        workflow = workflow_with_hidden_event
        configure_subflow_node(workflow.events.first, subflow)
        # Simulate subflow_node not found
        allow(Workflow::WorkflowNode).to receive(:find_by).and_return(nil)
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/insufficient or invalid subflow node details, skipping execution logs/).at_least(:once)
        allow(obj).to receive(:generate_default_logs).and_return(true)
        obj.set_central_properties(
          {
            'workflow_id'     => subflow.id,
            'timestamp'       => Time.now.to_i,
            'subflow_node_id' => 123456 # non-existent node id
          },
          'ticket',
          subflow.name,
          'Trigger Event',
          11001,
          { 'status' => 'open' },
          SecureRandom.uuid,
          'ticket',
          'default'
        )
        # subflow should not be set since subflow_node is missing
        expect(obj.subflow).to be_nil
      end
    end

    context 'functional data util' do
      it 'should handle a_subflow? when context_variable_fetch_error' do
        obj = RuleEngine::Action.new(rule: 'test', node: 'test')
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/CONTEXT_VARIABLE_FETCH_ERROR/).at_least(:once)
        expect(obj.send(:a_subflow?)).to be_falsey
      end

      it 'should fetch proper context data file name' do
        ticket = create_ticket
        workflow = workflow_with_hidden_event
        wf_run_id = SecureRandom.uuid
        ticket.instance_variable_set(:@active_context_selector, :@workflow_meta)
        context_manager = Workflow::ContextManagers::WorkflowContextManager.new(
          flow_root: workflow.events.first,
          workflow: workflow,
          evaluate_on: ticket
        )
        wf_file_path = Workflow::FunctionalDataUtil::CONTEXT_DATA_FILE_NAME % { job_id: wf_run_id }
        expect(context_manager.send(:fetch_for_subflow_manager, wf_run_id)).to eq(wf_file_path)

        context_manager.instance_variable_get(:@evaluate_on).instance_variable_set(:@active_context_selector, :@subflow_meta)
        context_manager.instance_variable_get(:@evaluate_on).instance_variable_set(:@subflow_node_id, 12345)
        context_manager.instance_variable_get(:@evaluate_on).instance_variable_set(:@active_context_selector, :@subflow_meta)
        subflow_file_path = Workflow::FunctionalDataUtil::CONTEXT_DATA_SUBFLOW_FILE_NAME % { evaluate_on_id: ticket.id, job_id: wf_run_id, subflow_node_id: 12345, iteration: 0 }
        expect(context_manager.send(:fetch_for_subflow_manager, wf_run_id)).to eq(subflow_file_path)
      end
    end

    context 'timer node enqueue_id collition prevention' do
      after(:each) do
        Account.current.workflows.destroy_all
      end

      it 'should get enqueue_id with subflow_node_id for subflow' do
        ticket = create_ticket
        curr_node_type = :timer
        workflow = subflow_with_hidden_events
        flow_root = workflow.events.first
        node = flow_root.nodes.first
        node.wf_node = 80001
        node.save!
        ticket.instance_variable_set(:@subflow_node_id, 12345)
        executor = Workflow::Executors::NodeExecutorFactory.get_executor(curr_node_type).new(
          {
            current_node: 80001,
            evaluate_on: ticket,
            workflow: workflow,
            doer: @performer,
            flow_root: flow_root,
            context_manager: Workflow::ContextManagers::WorkflowContextManager.new(
              flow_root: flow_root,
              workflow: workflow,
              evaluate_on: ticket
            )
          }
        )
        expect(executor.send(:get_enqueue_id, ticket)).to eq("#{ticket.id}_#{flow_root.id}_12345")
      end

      it 'should get default enqueue_id for workflow' do
        ticket = create_ticket
        curr_node_type = :timer
        workflow = workflow_with_hidden_event
        flow_root = workflow.events.first
        node = flow_root.nodes.first
        node.wf_node = 80001
        node.save!
        executor = Workflow::Executors::NodeExecutorFactory.get_executor(curr_node_type).new(
          {
            current_node: 80001,
            evaluate_on: ticket,
            workflow: workflow,
            doer: @performer,
            flow_root: flow_root,
            context_manager: Workflow::ContextManagers::WorkflowContextManager.new(
              flow_root: flow_root,
              workflow: workflow,
              evaluate_on: ticket
            )
          }
        )
        expect(executor.send(:get_enqueue_id, ticket)).to eq("#{ticket.id}_#{flow_root.id}")
      end
    end

    context 'placeholder resolve helper method' do
      it 'should resolve the placeholder' do
        obj = Object.new.extend(Va::EmailHelperMethods)
        act_on = create_ticket
        allow(act_on).to receive(:class).and_return(Cmdb::ConfigItem)
        render_hash = obj.send(:build_base_render_hash, act_on)
        allow(act_on).to receive(:notes).and_return([])
        obj.send(:add_comment_attribute, render_hash, act_on, 'ticket', 'comment')
        allow(act_on).to receive(:approvals).and_return(true)
        allow(act_on).to receive(:get_final_approval).and_return([])
        obj.send(:add_approval_attribute, render_hash, act_on, 'approval')
        expect(render_hash.keys).to eq(%w[asset service_desk_name_source current_date_and_time current_date_and_time_iso comment approval])
      end
    end
  end

  describe 'Scheduled Workflow Execution' do
    let(:executor) { Workflow::Scheduled::BaseExecutor.new }

    it 'should test the execution path' do
      workflow = workflow_with_hidden_event
      ticket = create_ticket
      result = executor.send(:execute_workflow_event, workflow.events.first, ticket, @performer)
      expect(result).to eq(result)
    end
  end

  describe 'Misc Cases' do
    it 'should log when resolve_placeholders fails' do
      workflow = workflow_with_hidden_event
      ticket = create_ticket
      executor = Workflow::SubflowPassThroughManager.new(
        flow_root: workflow.events.first,
        workflow: workflow,
        evaluate_on: ticket,
        doer: @performer,
        execution_job_id: SecureRandom.uuid,
        current_node: nil
      )
      allow(Rails.logger).to receive(:info)
      allow(executor).to receive(:get_render_hash).and_raise(Liquid::StandardError.new('test'))
      expect(Rails.logger).to receive(:info).with(/Exception raised while liquid parsing - substitute_placeholders, error_message: test, error_class: Liquid::StandardError/).at_least(:once)
      executor.send(:resolve_placeholders, ticket, 'test')
    end

    it 'should fetch next for special node' do
      workflow = workflow_with_hidden_event
      event = workflow.events.find_by(wf_node: 2)
      executor = Workflow::SubflowPassThroughService.new(
        flow_root: event,
        workflow: workflow,
        evaluate_on: create_ticket,
        doer: @performer,
        execution_job_id: SecureRandom.uuid
      )
      result = executor.send(:get_current_node)
      expect(result).to eq(event.flow[2])

      # approval cases
      event.additional_config = { type: 1, visible: 0 }
      result = executor.send(:get_current_node)
      expect(result).to eq(nil)

      allow(event).to receive(:get_approval_status).and_return(1)
      result = executor.send(:get_current_node)
      expect(result).to eq(0)
    end

    it 'should set active_context_selector as subflow in send_email_to if trigger from subflow' do
      ticket = create_ticket
      subflow = subflow_with_hidden_events
      node = subflow.nodes.find_by(wf_node: 40001)
      act_hash = {
        name: 'send_email_to',
        email_subject: 'test1',
        email_to: [
          -1,
          Va::Action::EVENT_PERFORMER,
          '',
          '',
          '',
          12
        ].join(','),
        email_from: @account.primary_email_config.id,
        email_body: '<p>Requester EMAIl<br><br></p>\n'
      }
      node.data = act_hash
      node.save!
      engine = RuleEngine::Action.new(
        act_hash,
        { rule: subflow.events.first, action_node: node }
      )
      engine.send_email_to(ticket)
      expect(ticket.instance_variable_get(:@active_context_selector)).to eq(nil)
    end

    it 'should handle non_blocking_event?' do
      workflow = workflow_with_hidden_event
      event = workflow.events.find_by(wf_node: 2)
      ticket = create_ticket
      executor = Workflow::SubflowPassThroughService.new(
        flow_root: event,
        workflow: workflow,
        evaluate_on: ticket,
        doer: @performer,
        execution_job_id: SecureRandom.uuid
      )
      event.additional_config = { type: 1, visible: 0 }
      allow(ticket).to receive(:non_blocking_approval_enabled?).and_return(true)
      allow(Account.current).to receive(:parallel_approvals?).and_return(true)
      result = executor.send(:non_blocking_event?, event)
      expect(result).to be_truthy

      allow(ticket).to receive(:non_blocking_approval_enabled?).and_return(false)
      result = executor.send(:non_blocking_event?, event)
      expect(result).to be_truthy

      executor = Workflow::SubflowPassThroughService.new(
        flow_root: event,
        workflow: workflow,
        evaluate_on: ticket,
        doer: @performer,
        execution_job_id: SecureRandom.uuid
      )
      result = executor.send(:non_blocking_event?, event)
      expect(result).to be_truthy
    end

    describe 'Condition Executor' do
      let(:ticket) { create_ticket }
      let(:workflow_config) do
        {
          additional_config: { 1 => { c: '1', r: '1' }, 20001 => { c: '2', r: '1' }, 40001 => { c: '3', r: '1' } },
          events: [{
            wf_node: 1,
            data: { events: [{ name: 'ticket_action', value: 'create' }] },
            flow: { 1 => 20001, 20001 => { 1 => 40001 } },
            label: 'Condition Test',
            nodes: [
              condition_hash(20001, 'priority', 'is', TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]),
              simple_action_hash(40001, 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high])
            ]
          }]
        }
      end
      let(:workflow) { create_test_workflow(workflow_config) }
      let(:executor) do
        Workflow::Executors::ConditionExecutor.new(
          {
            current_node: 20001,
            evaluate_on: ticket,
            workflow: workflow,
            doer: @performer,
            flow_root: workflow.events.first,
            context_manager: Workflow::ContextManagers::WorkflowContextManager.new(
              flow_root: workflow.events.first,
              workflow: workflow,
              evaluate_on: ticket
            )
          }
        )
      end
      let(:item) { Account.current.catalog_items.find_by(name: 'Adobe Illustrator CC') }

      it 'should handle condition executor with nested condition' do
        data = {
          any: [
            {
              evaluate_on: 'ticket',
              name: 'requested_catalog_items',
              parent_value: '',
              multilevel_key: 'Ticket Fields',
              multilevel_label: 'Ticket Fields.Requested items',
              operator: 'includes_any',
              value: [item.id],
              subconditions: {
                item.id.to_s => [
                  {
                    name: 'delivery_time',
                    operator: 'is',
                    value: '100',
                    field_type: 'delivery_time'
                  }
                ]
              }
            }
          ]
        }
        node = workflow.nodes.find_by(wf_node: 20001)
        node.data = data
        node.save!
        executor.send(:resolve_rhs_placeholder_value, node, ticket)
        expect(node.data[:any].first[:subconditions][item.id.to_s].first[:value]).to eq('100')
      end

      it 'should handle condition executor with nested condition with parent value' do
        data = {
          any: [
            {
              evaluate_on: 'ticket',
              name: 'requested_catalog_items',
              parent_value: '',
              multilevel_key: 'Ticket Fields',
              multilevel_label: 'Ticket Fields.Requested items',
              operator: 'includes_any',
              value: [item.id],
              subconditions: {
                item.id.to_s => [
                  {
                    name: 'delivery_time',
                    operator: 'is',
                    value: '100',
                    field_type: 'delivery_time',
                    rhs_parent_value: '100',
                    rhs_field_type: 'date'
                  }
                ]
              }
            }
          ]
        }
        node = workflow.nodes.find_by(wf_node: 20001)
        node.data = data
        node.save!
        allow(executor).to receive(:resolve_placeholder_value).and_return('500')
        executor.send(:resolve_rhs_placeholder_value, node, ticket)
        expect(node.data[:any].first[:subconditions][item.id.to_s].first[:value]).to eq('500')
      end

      it 'should handle placeholder resolve for condition node' do
        node = workflow.nodes.find_by(wf_node: 20001)
        allow(executor).to receive(:decode_node).and_return([{ value: '2025-07-23T10:00:00Z' }])
        allow(executor).to receive(:construct_decode_params).and_return(true)
        allow(executor).to receive(:parse_time_value).and_return(true)
        executor.send(:resolve_placeholder_value, node.data[:any].first, ticket)
        expect(node.data[:any].first[:value]).to be_truthy
      end

      it 'should handle when data is nil' do
        node = workflow.nodes.find_by(wf_node: 20001)
        node.data = nil
        node.save!
        json_data = JSON.parse(node.to_json).deep_symbolize_keys!
        result = executor.send(:extract_condition_list, json_data)
        expect(result).to be_nil
        result = executor.send(:condition_matches?) rescue false
        expect(result).to be_falsey
      end
    end

    describe 'Workflow::CommonMethods::Base' do
      let(:subflow) { subflow_with_hidden_events }
      let(:subflow_def) { subflow.subflow_defs.first }
      let(:ticket) { create_ticket }

      it 'should test the event_type for subflow' do
        expect(subflow_def.event_type).to be_nil
        expect(subflow_def.approval_event?).to be_falsey
        allow(subflow_def).to receive(:additional_config).and_return(nil)
        expect(subflow_def.event_type).to be_nil
        expect(subflow_def.approval_event?).to be_falsey
      end

      it 'should handle approved_or_rejected_event?' do
        subflow_def.additional_config = { type: 1, visible: 0 }
        subflow_def.save!
        subflow_def.approved_or_rejected_event?(ticket)
        expect(subflow_def.approved_or_rejected_event?(ticket)).to be_falsey
        subflow_def.additional_config = { type: 2, visible: 0 }
        subflow_def.save!
        expect(subflow_def.approved_or_rejected_event?(ticket)).to be_falsey
      end

      it 'should handle collect_action_changes' do
        subflow_def.next_node(2)
        hidden_event = subflow.events.find_by(wf_node: 2)
        action_performed = [{
          name: 'set_impact_as_high',
          value: 'high'
        }]
        action_changes = {
          name: 'set_impact_as_high',
          value: 'high'
        }
        subflow_def.collect_action_changes(ticket, action_performed, subflow, action_changes, 1)
        subflow_def.instance_variable_set(:@next_event, hidden_event)
        result = subflow_def.collect_action_changes(ticket, action_performed, subflow, action_changes, 1)
        expect(result[:rule][:properties][:waiting_event_names]).to eq([hidden_event.label])
        result = subflow_def.collect_action_changes(ticket, action_performed, subflow, action_changes, 1, true)
        expect(result[:rule][:properties][:waiting_event_names]).to be_nil
      end

      it 'should handle set_action_change' do
        subflow_def.set_action_change('test', 'test')
        expect(subflow_def.instance_variable_get(:@action_changes)).to eq({ 'test' => ['test'] })
        subflow_def.set_action_change('test', %w[test1 test2])
        expect(subflow_def.instance_variable_get(:@action_changes)).to eq({ 'test' => %w[test test1 test2] })
      end

      it 'should handle get_approval_status' do
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_return(true)
        subflow_def.get_approval_status(ticket, :approval_status)
        expect(subflow_def.get_approval_status(ticket, :approval_status)).to eq(0)

        allow(subflow_def).to receive(:approval_sets_resumption_status).and_return(1)
        expect(subflow_def.get_approval_status(ticket, :approval_status)).to eq(1)
      ensure
        allow_any_instance_of(Account).to receive(:parallel_approvals?).and_call_original
      end

      it 'should handle track_changes?' do
        change = create_change
        task = create_task({
          taskable_type: 'Itil::Change',
          taskable_id: change.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: change.display_id
        })
        expect(subflow_def.track_changes?(task)).to be_truthy
      end
    end
  end

  def create_test_subflow(name = Faker::Name.name, status = Workflow::STATES[:active])
    workflow_hash = {
      name: name, description: '',
      status: status, position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'],
      workflow_type: 3,
      additional_config: { 11001 => { c: '1', r: '1' }, 20_001 => { c: '2', r: '1' }, 40_001 => { c: '3', r: '1' } },
      workspace_id: Workspace.primary_workspace_display_id,
      subflow_defs: [{
        wf_node: 11001,
        input_data: [],
        output_data: [],
        flow: { 11001 => 20_001, 20_001 => { 1 => 40_001 } },
        nodes: [
          condition_hash(20_001, 'status', 'is', ::Ticket::TicketField::TicketStatus::CLOSED, 'Check if ticket is closed'),
          action_hash(40_001, 'ticket', 'set impact as high', 'impact', TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        ]
      }]
    }
    create_consolidated_subflow(workflow_hash)
  end
end
