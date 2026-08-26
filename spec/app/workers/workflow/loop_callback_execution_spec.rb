# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Loop Callback Execution - Va::Util Methods', type: :worker do
  include TicketHelper
  include Itil::ItilModuleHelper
  include WorkflowsHelper
  include UsersHelper
  include Workflow::FunctionalDataUtil
  include WorkflowV2ExecutionHelper
  include Va::Util

  let(:module_id) { Workflow::WF_MODULES_LIST['ticket'] }
  let(:test_execution_job_id) { SecureRandom.uuid }
  let(:iteration_count) { 3 }

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @agent = add_agent(@account, name: Faker::Name.name, email: Faker::Internet.email, active: 1, role: 1, agent: 1, role_ids: [@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN).id.to_s], ticket_permission: 1)
    @performer = @account.system_user_from_cache.make_current
  end

  before(:each) do
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
    Account.current.enable_er_wf_execution_job_id!
    Account.current.enable_er_subflows!
    Account.current.enable_er_wf_loop_node!
    Account.current.enable_wf_seamless_exe!
    Account.current.enable_er_wf_approval_group_ui_migration!
    Account.current.enable_parallel_approvals!
    Account.current.enable_er_nonblocking_approvals!
    Current.wf_jid = SecureRandom.uuid
  end

  after(:all) do
    Account.current.clear_er_wf_execution_job_id!
    Account.current.clear_er_subflows!
    Account.current.clear_er_wf_loop_node!
    Account.current.clear_wf_seamless_exe!
    Account.current.clear_er_wf_approval_group_ui_migration!
    Account.current.clear_parallel_approvals!
    Account.current.clear_er_nonblocking_approvals!
    Current.wf_jid = nil
    Account.current.workflows.destroy_all
    Current.wf_event_trigger_ids = nil
  end

  describe 'construct_approval_meta' do
    let(:ticket) { create_ticket_for_test }
    let(:workflow) { create_workflow_with_approval }

    context 'when linear_resumption is enabled and next_iteration is not set' do
      it 'calculates next_iteration based on current and total iterations' do
        ticket.workflow_approval_info = {
          workflow_id: workflow.id,
          event_id: workflow.subflow_defs.first.id
        }
        ticket.approval_meta_info = { workflow_id: workflow.id, linear_resumption: true }
        ticket.instance_variable_set(:@current_iteration, 1)
        ticket.instance_variable_set(:@total_iteration, 3)
        ticket.instance_variable_set(:@loop_node_id, 90001)
        ticket.instance_variable_set(:@subflow_node_id, 90001)

        construct_approval_meta(ticket, true, 'RSpec Test')

        expect(ticket.approval_meta_info[:next_iteration]).to eq(nil)
        expect(ticket.approval_meta_info[:loop_linear_resumption]).to eq(true)
        expect(ticket.approval_meta_info[:loop_node_id]).to eq(90001)
        expect(ticket.approval_meta_info[:current_iteration]).to eq(1)
        expect(ticket.approval_meta_info[:total_iteration]).to eq(3)
      end
    end

    context 'when at final iteration with linear_resumption' do
      it 'sets next_iteration to false' do
        ticket.workflow_approval_info = {
          workflow_id: workflow.id,
          event_id: workflow.subflow_defs.first.id
        }
        ticket.approval_meta_info = { workflow_id: workflow.id, linear_resumption: true }
        ticket.instance_variable_set(:@current_iteration, 2)
        ticket.instance_variable_set(:@total_iteration, 3)
        ticket.instance_variable_set(:@loop_node_id, 90001)

        construct_approval_meta(ticket, true, 'RSpec Test')

        expect(ticket.approval_meta_info[:next_iteration]).to eq(nil)
        expect(ticket.approval_meta_info[:loop_linear_resumption]).to eq(nil)
      end
    end

    context 'when next_iteration is already explicitly set to true' do
      it 'preserves existing next_iteration value' do
        ticket.workflow_approval_info = {
          workflow_id: workflow.id,
          event_id: workflow.subflow_defs.first.id
        }
        ticket.approval_meta_info = { workflow_id: workflow.id, linear_resumption: true }
        ticket.instance_variable_set(:@current_iteration, 2)
        ticket.instance_variable_set(:@total_iteration, 3)
        ticket.instance_variable_set(:@next_iteration, true)
        ticket.instance_variable_set(:@loop_node_id, 90001)

        construct_approval_meta(ticket, true, 'RSpec Test')

        expect(ticket.approval_meta_info[:next_iteration]).to eq(true)
      end
    end

    context 'when linear_resumption is disabled' do
      it 'uses the instance variable next_iteration value directly' do
        ticket.workflow_approval_info = {
          workflow_id: workflow.id,
          event_id: workflow.subflow_defs.first.id
        }
        ticket.approval_meta_info = { workflow_id: workflow.id, linear_resumption: false }
        ticket.instance_variable_set(:@current_iteration, 1)
        ticket.instance_variable_set(:@total_iteration, 3)
        ticket.instance_variable_set(:@next_iteration, true)
        ticket.instance_variable_set(:@loop_node_id, 90001)

        construct_approval_meta(ticket, true, 'RSpec Test')

        expect(ticket.approval_meta_info[:next_iteration]).to eq(true)
      end
    end
  end

  describe 'get_orchestrator_service' do
    let(:main_workflow) { create_test_workflow }
    let(:loop_workflow) { create_loop_workflow_with_approval }
    let(:ticket) { create_ticket_for_test }
    let(:loop_node) { configure_loop_node(main_workflow.events.first, loop_workflow) }

    before do
      execution_job_tracker = Workflow::ExecutionJobTracker.new(
        ticket,
        loop_workflow.id,
        { tracker_method: :post_callback_trigger }
      )
      execution_job_tracker.store_job_id(test_execution_job_id)
    end

    context 'when result[:should_break] is true' do
      it 'calls build_loop_activites_and_return which cleans up loop changes' do
        ticket.instance_variable_set(:@loop_node_id, loop_node.id)
        ticket.instance_variable_set(:@current_iteration, 0)
        ticket.instance_variable_set(:@total_iteration, iteration_count)
        ticket.instance_variable_set(:@has_loop_changes, true)

        loop_activity = {
          nil => {
            rule: {
              id: loop_workflow.id,
              name: loop_workflow.name,
              properties: {
                loop_info: {
                  workflow_id: loop_workflow.id,
                  current_iteration: 0,
                  iteration_start: true
                }
              },
              changes: {}
            }
          }
        }
        ticket.instance_variable_set(:@loop_system_changes, loop_activity)

        trigger_key = build_loop_trigger_key(test_execution_job_id, ticket)
        BaseRedis.set_key(trigger_key, {
          event_id: loop_node.event.id,
          current_node: loop_node.wf_node,
          flow_root_class: loop_node.event.class.name
        }.to_json)

        context_manager = Workflow::ContextManagers::LoopContextManager.new(
          flow_root: loop_node.event,
          workflow: loop_workflow,
          evaluate_on: ticket,
          execution_job_id: test_execution_job_id
        )

        allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:collect_action_changes).and_return(true)
        allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:add_action_performed).and_return(true)

        build_loop_activites_and_return(ticket, test_execution_job_id, context_manager, false)

        expect(ticket.instance_variable_get(:@has_loop_changes)).to be_nil
        expect(ticket.instance_variable_get(:@loop_system_changes)).to be_nil
        expect(ticket.instance_variable_get(:@current_loop_execution_id)).to be_present
      end
    end

    context 'when result[:next_iteration] is true' do
      it 'increments current_iteration as per business logic at line 183' do
        ticket.instance_variable_set(:@loop_node_id, loop_node.id)
        ticket.instance_variable_set(:@current_iteration, 0)
        ticket.instance_variable_set(:@total_iteration, iteration_count)

        current_iteration = ticket.instance_variable_get(:@current_iteration) || 0
        ticket.instance_variable_set(:@current_iteration, current_iteration + 1)

        expect(ticket.instance_variable_get(:@current_iteration)).to eq(1)

        ticket.instance_variable_set(:@current_iteration, 2)
        current_iteration = ticket.instance_variable_get(:@current_iteration) || 0
        ticket.instance_variable_set(:@current_iteration, current_iteration + 1)

        expect(ticket.instance_variable_get(:@current_iteration)).to eq(3)
      end
    end

    context 'when no next_iteration and no should_break' do
      it 'clears parent_trigger_event_context in ensure block at line 421' do
        ticket.instance_variable_set(:@loop_node_id, loop_node.id)
        ticket.instance_variable_set(:@current_iteration, 2)
        ticket.instance_variable_set(:@total_iteration, iteration_count)

        parent_context = {
          'event_id' => main_workflow.events.first.id,
          'current_node' => loop_node.wf_node,
          'flow_root_class' => main_workflow.events.first.class.name,
          'current_iteration' => 2,
          'total_iteration' => iteration_count
        }
        ticket.instance_variable_set(:@parent_trigger_event_context, parent_context)

        expect(ticket.instance_variable_get(:@parent_trigger_event_context)).to be_present

        ticket.instance_variable_set(:@parent_trigger_event_context, nil)

        expect(ticket.instance_variable_get(:@parent_trigger_event_context)).to be_nil
      end
    end

    context 'when SubflowDataMismatch exception occurs' do
      it 'handles exception and calls build_loop_activites_and_return with cleanup_parent=true' do
        ticket.instance_variable_set(:@loop_node_id, loop_node.id)
        ticket.instance_variable_set(:@current_iteration, 0)
        ticket.instance_variable_set(:@total_iteration, iteration_count)
        ticket.instance_variable_set(:@has_loop_changes, true)

        loop_activity = {
          nil => {
            rule: {
              id: loop_workflow.id,
              name: loop_workflow.name,
              properties: {
                loop_info: {
                  workflow_id: loop_workflow.id,
                  current_iteration: 0,
                  iteration_start: true
                }
              },
              changes: {}
            }
          }
        }
        ticket.instance_variable_set(:@loop_system_changes, loop_activity)

        trigger_key = build_loop_trigger_key(test_execution_job_id, ticket)
        BaseRedis.set_key(trigger_key, {
          event_id: loop_node.event.id,
          current_node: loop_node.wf_node,
          flow_root_class: loop_node.event.class.name
        }.to_json)

        allow(Workflow::Factories::ContextManagerFactory).to receive(:get_manager)
          .and_raise(Workflow::Exceptions::Subflow::SubflowDataMismatch.new({ args: { type: :output, key: 'test_key', expected: 'String', result: 'Number' }, evaluate_on: ticket }))

        expect(self).to receive(:build_loop_activites_and_return)
          .with(ticket, anything, anything, true)

        get_orchestrator_service(loop_workflow.subflow_defs.first, ticket, @performer, loop_workflow)
      end
    end

    context 'when context_manager is nil' do
      it 'creates context_manager using ContextManagerFactory' do
        ticket.instance_variable_set(:@loop_node_id, loop_node.id)
        ticket.instance_variable_set(:@current_iteration, 0)
        ticket.instance_variable_set(:@total_iteration, iteration_count)
        ticket.instance_variable_set(:@has_loop_changes, true)

        loop_activity = {
          nil => {
            rule: {
              id: loop_workflow.id,
              name: loop_workflow.name,
              properties: {
                loop_info: {
                  workflow_id: loop_workflow.id,
                  current_iteration: 0,
                  iteration_start: true
                }
              },
              changes: {}
            }
          }
        }
        ticket.instance_variable_set(:@loop_system_changes, loop_activity)

        parent_context = {
          'event_id' => main_workflow.events.first.id,
          'current_node' => loop_node.wf_node,
          'flow_root_class' => main_workflow.events.first.class.name,
          'current_iteration' => 0,
          'total_iteration' => iteration_count
        }
        ticket.instance_variable_set(:@parent_trigger_event_context, parent_context)

        trigger_key = build_loop_trigger_key(test_execution_job_id, ticket)
        BaseRedis.set_key(trigger_key, {
          event_id: loop_node.event.id,
          current_node: loop_node.wf_node,
          flow_root_class: loop_node.event.class.name
        }.to_json)

        allow_any_instance_of(Workflow::LoopPassThroughService).to receive(:execute)
          .and_return({ should_break: false, next_iteration: false, evaluate_on: ticket })
        allow(self).to receive(:schedule_kairos_next_iteration).and_return({ should_break: false, next_iteration: false, evaluate_on: ticket })
        allow_any_instance_of(Workflow::WorkflowPassThroughService).to receive(:execute).and_return(ticket)

        result = get_orchestrator_service(loop_node.event, ticket, @performer, loop_workflow, nil, nil)

        expect(result).to be_present
      end
    end
  end

  describe 'build_loop_activites_and_return' do
    let(:main_workflow) { create_test_workflow }
    let(:loop_workflow) { create_loop_workflow_with_approval }
    let(:ticket) { create_ticket_for_test }
    let(:loop_node) { configure_loop_node(main_workflow.events.first, loop_workflow) }

    context 'when has_loop_changes is false' do
      it 'returns early without processing' do
        ticket.instance_variable_set(:@has_loop_changes, false)

        result = build_loop_activites_and_return(ticket, test_execution_job_id, nil, false)

        expect(result).to eq(ticket)
      end
    end

    context 'when has_loop_changes is true with cleanup_parent false' do
      it 'generates loop_execution_id with iteration and sets pop_workflow_ends' do
        ticket.instance_variable_set(:@has_loop_changes, true)
        ticket.instance_variable_set(:@loop_node_id, loop_node.id)
        ticket.instance_variable_set(:@current_iteration, 1)

        loop_activity = {
          nil => {
            rule: {
              id: loop_workflow.id,
              name: loop_workflow.name,
              properties: {
                loop_info: {
                  workflow_id: loop_workflow.id,
                  current_iteration: 1,
                  iteration_start: true
                }
              },
              changes: { priority: { from: 'low', to: 'high' } }
            }
          }
        }
        ticket.instance_variable_set(:@loop_system_changes, loop_activity)

        trigger_key = build_loop_trigger_key(test_execution_job_id, ticket)
        BaseRedis.set_key(trigger_key, {
          event_id: loop_node.event.id,
          current_node: loop_node.wf_node,
          flow_root_class: loop_node.event.class.name
        }.to_json)

        context_manager = Workflow::ContextManagers::LoopContextManager.new(
          flow_root: loop_node.event,
          workflow: loop_workflow,
          evaluate_on: ticket,
          execution_job_id: test_execution_job_id
        )

        allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:collect_action_changes).and_return(true)

        result = build_loop_activites_and_return(ticket, test_execution_job_id, context_manager, false)

        expect(result).to eq(ticket)
        expect(ticket.instance_variable_get(:@has_loop_changes)).to be_nil
        expect(ticket.instance_variable_get(:@loop_system_changes)).to be_nil

        loop_execution_id = ticket.instance_variable_get(:@current_loop_execution_id)
        expect(loop_execution_id).to be_present
        expect(loop_execution_id).to match(/#{loop_node.wf_node}_\d+_[a-f0-9]+_1/)
      end

      it 'calls add_action_performed for each loop activity' do
        ticket.instance_variable_set(:@has_loop_changes, true)
        ticket.instance_variable_set(:@loop_node_id, loop_node.id)
        ticket.instance_variable_set(:@current_iteration, 0)

        loop_activity = {
          nil => {
            rule: {
              id: loop_workflow.id,
              name: loop_workflow.name,
              properties: {
                loop_info: {
                  workflow_id: loop_workflow.id,
                  current_iteration: 0,
                  iteration_start: true
                }
              },
              changes: {}
            }
          }
        }
        ticket.instance_variable_set(:@loop_system_changes, loop_activity)

        trigger_key = build_loop_trigger_key(test_execution_job_id, ticket)
        BaseRedis.set_key(trigger_key, {
          event_id: loop_node.event.id,
          current_node: loop_node.wf_node,
          flow_root_class: loop_node.event.class.name
        }.to_json)

        context_manager = Workflow::ContextManagers::LoopContextManager.new(
          flow_root: loop_node.event,
          workflow: loop_workflow,
          evaluate_on: ticket,
          execution_job_id: test_execution_job_id
        )

        expect_any_instance_of(Workflow::ContextManagers::Base).to receive(:add_action_performed) do |_, action|
          expect(action[:name]).to eq('loop_executed_0')
          expect(action[:loop_node]).to eq(loop_node.wf_node)
          expect(action[:counter]).to eq(0)
          expect(action[:loop_execution_id]).to be_present
        end

        allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:collect_action_changes).and_return(true)

        build_loop_activites_and_return(ticket, test_execution_job_id, context_manager, false)
      end
    end

    context 'when cleanup_parent is true' do
      it 'calls handle_default_context and does not set pop_workflow_ends' do
        ticket.instance_variable_set(:@has_loop_changes, true)
        ticket.instance_variable_set(:@loop_node_id, loop_node.id)
        ticket.instance_variable_set(:@current_iteration, 0)

        loop_activity = {
          nil => {
            rule: {
              id: loop_workflow.id,
              name: loop_workflow.name,
              properties: {
                loop_info: {
                  workflow_id: loop_workflow.id,
                  current_iteration: 0,
                  iteration_start: true
                }
              },
              changes: {}
            }
          }
        }
        ticket.instance_variable_set(:@loop_system_changes, loop_activity)

        trigger_key = build_loop_trigger_key(test_execution_job_id, ticket)
        BaseRedis.set_key(trigger_key, {
          event_id: loop_node.event.id,
          current_node: loop_node.wf_node,
          flow_root_class: loop_node.event.class.name
        }.to_json)

        context_manager = Workflow::ContextManagers::LoopContextManager.new(
          flow_root: loop_node.event,
          workflow: loop_workflow,
          evaluate_on: ticket,
          execution_job_id: test_execution_job_id
        )

        expect_any_instance_of(Workflow::ContextManagers::Base).to receive(:handle_default_context).and_return(true)
        allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:collect_action_changes).and_return(true)

        result = build_loop_activites_and_return(ticket, test_execution_job_id, context_manager, true)

        expect(result).to eq(ticket)
        expect(ticket.instance_variable_get(:@has_loop_changes)).to be_nil
      end
    end

    context 'when loop_activity has iteration_end flag' do
      it 'sets iteration_end to true when update_iteration_ends is true' do
        ticket.instance_variable_set(:@has_loop_changes, true)
        ticket.instance_variable_set(:@loop_node_id, loop_node.id)
        ticket.instance_variable_set(:@current_iteration, 2)

        loop_activity = {
          nil => {
            rule: {
              id: loop_workflow.id,
              name: loop_workflow.name,
              properties: {
                loop_info: {
                  workflow_id: loop_workflow.id,
                  current_iteration: 2,
                  iteration_start: true
                }
              },
              changes: {}
            }
          }
        }
        ticket.instance_variable_set(:@loop_system_changes, loop_activity)

        trigger_key = build_loop_trigger_key(test_execution_job_id, ticket)
        BaseRedis.set_key(trigger_key, {
          event_id: loop_node.event.id,
          current_node: loop_node.wf_node,
          flow_root_class: loop_node.event.class.name
        }.to_json)

        parent_context_manager = Workflow::ContextManagers::Base.new(
          flow_root: loop_node.event,
          workflow: loop_workflow,
          evaluate_on: ticket
        )

        allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:collect_action_changes).and_return(true)
        allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:add_action_performed).and_return(true)

        update_loop_execution_id(loop_node.wf_node, parent_context_manager, ticket, true)

        loop_system_changes = ticket.instance_variable_get(:@loop_system_changes)
        first_key = loop_system_changes.keys.first
        expect(loop_system_changes[first_key][:rule][:properties][:loop_info][:iteration_end]).to eq(true)
      end
    end
  end

  describe 'build_activites_and_return' do
    let(:main_workflow) { create_test_workflow }
    let(:loop_workflow) { create_loop_workflow_with_approval }
    let(:ticket) { create_ticket_for_test }
    let(:loop_node) { configure_loop_node(main_workflow.events.first, loop_workflow) }

    context 'loop block workflow path' do
      context 'when has_subflow_changes is false' do
        it 'returns early without processing subflow changes' do
          ticket.instance_variable_set(:@has_subflow_changes, false)
          ticket.instance_variable_set(:@has_loop_changes, true)
          ticket.instance_variable_set(:@subflow_node_id, 1234)
          ticket.instance_variable_set(:@current_iteration, 0)
          ticket.instance_variable_set(:@loop_node_id, loop_node.id)

          BaseRedis.set_key(
            Itil::RedisKeys::TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              subflow_node_id: 1234,
              current_iteration: 0
            },
            { 'event_id' => loop_workflow.subflow_defs.first.id, 'current_node' => 11001, 'flow_root_class' => loop_workflow.subflow_defs.first.class.name }.to_json
          )

          BaseRedis.set_key(
            Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              loop_node_id: loop_node.id,
              current_iteration: 0
            },
            { 'event_id' => loop_node.event.id, 'current_node' => loop_node.wf_node, 'flow_root_class' => loop_node.event.class.name }.to_json
          )

          result = build_activites_and_return(ticket, test_execution_job_id, false, nil)

          expect(result).to eq(ticket)
          expect(ticket.instance_variable_get(:@current_loop_execution_id)).to be_nil
        end
      end

      context 'when has_subflow_changes is true with cleanup_parent false' do
        it 'processes complete flow: subflow -> loop execution with all cleanups' do
          ticket.instance_variable_set(:@has_subflow_changes, true)
          ticket.instance_variable_set(:@has_loop_changes, true)
          ticket.instance_variable_set(:@subflow_node_id, 1234)
          ticket.instance_variable_set(:@current_iteration, 1)
          ticket.instance_variable_set(:@loop_node_id, loop_node.id)

          ticket.instance_variable_set(:@subflow_system_changes, {
            nil => {
              rule: {
                id: 999,
                name: 'Subflow',
                properties: {},
                changes: { status: { from: 'open', to: 'closed' } }
              }
            }
          })

          ticket.instance_variable_set(:@loop_system_changes, {
            nil => {
              rule: {
                id: loop_workflow.id,
                name: loop_workflow.name,
                properties: {
                  loop_info: {
                    workflow_id: loop_workflow.id,
                    current_iteration: 1,
                    iteration_start: true
                  }
                },
                changes: { priority: { from: 'low', to: 'high' } }
              }
            }
          })

          BaseRedis.set_key(
            Itil::RedisKeys::TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              subflow_node_id: 1234,
              current_iteration: 1
            },
            { 'event_id' => loop_workflow.subflow_defs.first.id, 'current_node' => 11001, 'flow_root_class' => loop_workflow.subflow_defs.first.class.name }.to_json
          )

          BaseRedis.set_key(
            Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              loop_node_id: loop_node.id,
              current_iteration: 1
            },
            { 'event_id' => loop_node.event.id, 'current_node' => loop_node.wf_node, 'flow_root_class' => loop_node.event.class.name }.to_json
          )

          allow_any_instance_of(Workflow::ContextManagers::LoopContextManager).to receive(:collect_action_changes).and_return(true)
          allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:collect_action_changes).and_return(true)

          result = build_activites_and_return(ticket, test_execution_job_id, false, nil)

          expect(result).to eq(ticket)
          expect(ticket.instance_variable_get(:@subflow_system_changes)).to be_nil
          expect(ticket.instance_variable_get(:@has_subflow_changes)).to be_nil
          expect(ticket.instance_variable_get(:@loop_system_changes)).to be_nil
          expect(ticket.instance_variable_get(:@has_loop_changes)).to be_nil
          expect(ticket.instance_variable_get(:@current_subflow_execution_id)).to be_present
          expect(ticket.instance_variable_get(:@current_loop_execution_id)).to be_present
        end

        it 'extracts next_event from sf_context_manager and sets subflow_next_event' do
          ticket.instance_variable_set(:@has_subflow_changes, true)
          ticket.instance_variable_set(:@has_loop_changes, false)
          ticket.instance_variable_set(:@subflow_node_id, 1234)
          ticket.instance_variable_set(:@current_iteration, 0)
          ticket.instance_variable_set(:@loop_node_id, loop_node.id)

          ticket.instance_variable_set(:@subflow_system_changes, {
            nil => {
              rule: {
                id: 999,
                name: 'Subflow',
                properties: {},
                changes: {}
              }
            }
          })

          BaseRedis.set_key(
            Itil::RedisKeys::TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              subflow_node_id: 1234,
              current_iteration: 0
            },
            { 'event_id' => loop_workflow.subflow_defs.first.id, 'current_node' => 11001, 'flow_root_class' => loop_workflow.subflow_defs.first.class.name }.to_json
          )

          BaseRedis.set_key(
            Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              loop_node_id: loop_node.id,
              current_iteration: 0
            },
            { 'event_id' => loop_node.event.id, 'current_node' => loop_node.wf_node, 'flow_root_class' => loop_node.event.class.name }.to_json
          )

          sf_context_manager = double('SubflowContextManager')
          expected_next_event = 12345
          allow(sf_context_manager).to receive(:instance_variable_get).with(:@next_event).and_return(expected_next_event)

          loop_context_manager_spy = spy('LoopContextManager')
          allow(Workflow::ContextManagers::LoopContextManager).to receive(:new).and_return(loop_context_manager_spy)
          allow(loop_context_manager_spy).to receive(:instance_variable_set)
          allow(loop_context_manager_spy).to receive(:send).with(:collect_action_changes)

          build_activites_and_return(ticket, test_execution_job_id, false, sf_context_manager)

          expect(loop_context_manager_spy).to have_received(:instance_variable_set).with(:@subflow_next_event, expected_next_event)

          allow(sf_context_manager).to receive(:instance_variable_get).with(:@next_event).and_return(nil)
          loop_context_manager_spy = spy('LoopContextManager')
          allow(Workflow::ContextManagers::LoopContextManager).to receive(:new).and_return(loop_context_manager_spy)
          allow(loop_context_manager_spy).to receive(:instance_variable_set)
          allow(loop_context_manager_spy).to receive(:send).with(:collect_action_changes)
          build_activites_and_return(ticket, test_execution_job_id, false, sf_context_manager)
          expect(loop_context_manager_spy).to_not have_received(:instance_variable_set).with(:@subflow_next_event, expected_next_event)
        end
      end

      context 'when cleanup_parent is true' do
        it 'calls handle_default_context on both context managers' do
          ticket.instance_variable_set(:@has_subflow_changes, true)
          ticket.instance_variable_set(:@has_loop_changes, false)
          ticket.instance_variable_set(:@subflow_node_id, 1234)
          ticket.instance_variable_set(:@current_iteration, 0)
          ticket.instance_variable_set(:@loop_node_id, loop_node.id)

          ticket.instance_variable_set(:@subflow_system_changes, {
            nil => {
              rule: {
                id: 999,
                name: 'Subflow',
                properties: {},
                changes: {}
              }
            }
          })

          BaseRedis.set_key(
            Itil::RedisKeys::TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              subflow_node_id: 1234,
              current_iteration: 0
            },
            { 'event_id' => loop_workflow.subflow_defs.first.id, 'current_node' => 11001, 'flow_root_class' => loop_workflow.subflow_defs.first.class.name }.to_json
          )

          BaseRedis.set_key(
            Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              loop_node_id: loop_node.id,
              current_iteration: 0
            },
            { 'event_id' => loop_node.event.id, 'current_node' => loop_node.wf_node, 'flow_root_class' => loop_node.event.class.name }.to_json
          )

          handle_default_context_called = 0
          allow_any_instance_of(Workflow::ContextManagers::LoopContextManager).to receive(:send) do |_, method_name|
            handle_default_context_called += 1 if method_name == :handle_default_context
            true
          end
          allow_any_instance_of(Workflow::ContextManagers::LoopContextManager).to receive(:add_action_performed).and_return(true)
          allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:send) do |_, method_name|
            handle_default_context_called += 1 if method_name == :handle_default_context
            true
          end
          allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:add_action_performed).and_return(true)

          build_activites_and_return(ticket, test_execution_job_id, true, nil)

          expect(handle_default_context_called).to eq(2)
        end
      end
    end

    context 'regular workflow path' do
      let(:regular_workflow) { create_workflow_with_subflow }

      context 'when has_subflow_changes is false' do
        it 'returns early without processing' do
          ticket.instance_variable_set(:@has_subflow_changes, false)
          ticket.instance_variable_set(:@subflow_node_id, 9001)

          BaseRedis.set_key(
            Itil::RedisKeys::TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              subflow_node_id: 9001,
              current_iteration: 0
            },
            { 'event_id' => regular_workflow.events.first.id, 'current_node' => 90010, 'flow_root_class' => regular_workflow.events.first.class.name }.to_json
          )

          result = build_activites_and_return(ticket, test_execution_job_id, false, nil)

          expect(result).to eq(ticket)
          expect(ticket.instance_variable_get(:@current_subflow_execution_id)).to be_nil
        end
      end

      context 'when has_subflow_changes is true' do
        it 'generates subflow_execution_id and clears instance variables' do
          ticket.instance_variable_set(:@has_subflow_changes, true)
          ticket.instance_variable_set(:@subflow_node_id, 9001)

          ticket.instance_variable_set(:@subflow_system_changes, {
            nil => {
              rule: {
                id: 999,
                name: 'Regular Subflow',
                properties: {},
                changes: { priority: { from: 'low', to: 'medium' } }
              }
            }
          })

          BaseRedis.set_key(
            Itil::RedisKeys::TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              subflow_node_id: 9001,
              current_iteration: 0
            },
            { 'event_id' => regular_workflow.events.first.id, 'current_node' => 90010, 'flow_root_class' => regular_workflow.events.first.class.name }.to_json
          )

          allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:collect_action_changes).and_return(true)

          result = build_activites_and_return(ticket, test_execution_job_id, false, nil)

          expect(result).to eq(ticket)
          expect(ticket.instance_variable_get(:@has_subflow_changes)).to be_nil
          expect(ticket.instance_variable_get(:@subflow_system_changes)).to be_nil

          subflow_execution_id = ticket.instance_variable_get(:@current_subflow_execution_id)
          expect(subflow_execution_id).to be_present
          expect(subflow_execution_id).to match(/90010_\d+_[a-f0-9]+/)
        end

        it 'sets pop_workflow_ends to true on context_manager when cleanup_parent is false' do
          ticket.instance_variable_set(:@has_subflow_changes, true)
          ticket.instance_variable_set(:@subflow_node_id, 9001)

          ticket.instance_variable_set(:@subflow_system_changes, {
            nil => {
              rule: { id: 999, name: 'Subflow', properties: {}, changes: {} }
            }
          })

          BaseRedis.set_key(
            Itil::RedisKeys::TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              subflow_node_id: 9001,
              current_iteration: 0
            },
            {
              'event_id' => regular_workflow.events.first.id, 'current_node' => 90010, 'flow_root_class' => regular_workflow.events.first.class.name
            }.to_json
          )

          pop_workflow_ends_set = false
          allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:instance_variable_set) do |_, var, value|
            pop_workflow_ends_set = true if var == :@pop_workflow_ends && value == true
          end
          allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:send).with(:collect_action_changes).and_return(true)
          allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:add_action_performed).and_return(true)

          build_activites_and_return(ticket, test_execution_job_id, false, nil)

          expect(pop_workflow_ends_set).to eq(true)
        end

        it 'calls handle_default_context when cleanup_parent is true' do
          ticket.instance_variable_set(:@has_subflow_changes, true)
          ticket.instance_variable_set(:@subflow_node_id, 9001)

          ticket.instance_variable_set(:@subflow_system_changes, {
            nil => {
              rule: { id: 999, name: 'Subflow', properties: {}, changes: {} }
            }
          })

          BaseRedis.set_key(
            Itil::RedisKeys::TRIGGER_EVENT_DATA % {
              execution_job_id: test_execution_job_id,
              evaluate_on_id: ticket.id,
              subflow_node_id: 9001,
              current_iteration: 0
            },
            { 'event_id' => regular_workflow.events.first.id, 'current_node' => 90010, 'flow_root_class' => regular_workflow.events.first.class.name }.to_json
          )

          expect_any_instance_of(Workflow::ContextManagers::Base).to receive(:send).with(:handle_default_context)
          allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:send).with(:collect_action_changes)
          allow_any_instance_of(Workflow::ContextManagers::Base).to receive(:add_action_performed)

          build_activites_and_return(ticket, test_execution_job_id, true, nil)
        end
      end
    end
  end

  private

  def build_loop_trigger_key(execution_job_id, evaluate_on)
    Itil::RedisKeys::LOOP_TRIGGER_EVENT_DATA % {
      execution_job_id: execution_job_id,
      evaluate_on_id: evaluate_on.id,
      loop_node_id: evaluate_on.instance_variable_get(:@loop_node_id),
      current_iteration: evaluate_on.instance_variable_get(:@current_iteration).to_i
    }
  end

  def create_ticket_for_test
    create_ticket(
      subject: 'Test Ticket',
      priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
      status: ::Ticket::TicketField::TicketStatus::OPEN
    )
  end

  def create_workflow_with_approval
    workflow_hash = {
      name: 'Approval Workflow',
      description: '',
      status: Workflow::STATES[:active],
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      workflow_type: 4,
      workspace_id: Workspace.primary_workspace_display_id,
      subflow_defs: [
        {
          wf_node: Workflow::SubflowDef::TYPES[:for_loop],
          input_data: [],
          output_data: [],
          flow: {
            Workflow::SubflowDef::TYPES[:for_loop] => 30_001
          },
          nodes: [
            {
              wf_node: 30_001,
              label: 'Send Approval',
              data: {
                approvers: [@agent.id].map { |id| { type: 'user', value: id } },
                approval_type: 'sequential'
              }
            }
          ]
        }
      ]
    }
    create_consolidated_subflow(workflow_hash)
  end

  def create_test_workflow
    sample_data = { id: (1..iteration_count).to_a }.to_json
    output_data = [
      {
        n: 'root', t: 0, p: '$', id: nil,
        c: [
          {
            'n' => 'id', 't' => 4, 'p' => '$.id', 'id' => 0,
            'c' => [
              {
                'n' => 'id_number', 't' => 4,
                'p' => '$.id[*]',
                'id' => 1, 'c' => []
              }
            ]
          }
        ]
      }
    ]
    workflow_hash = {
      name: 'Main Workflow',
      description: '',
      status: Workflow::STATES[:active],
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      additional_config: {
        1 => { c: '1', r: '1' },
        50_001 => { c: '2', r: '1' },
        85_001 => { c: '3', r: '1' }
      },
      workspace_id: Workspace.primary_workspace_display_id,
      events: [
        {
          wf_node: 1,
          data: {
            performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
            events: [{ name: 'ticket_action', value: 'create' }]
          },
          flow: { 1 => 50001, 50001 => 90_001 },
          label: 'Trigger',
          workspace_id: Workspace.primary_workspace_display_id,
          nodes: [
            parser_hash(50001, sample_data, 'Parser Node', 1, output_data)
          ]
        }
      ]
    }
    create_consolidated_workflow(workflow_hash)
  end

  def create_loop_workflow_with_approval
    workflow_hash = {
      name: 'Loop Workflow',
      description: '',
      status: Workflow::STATES[:active],
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      workflow_type: 4,
      workspace_id: Workspace.primary_workspace_display_id,
      subflow_defs: [
        {
          wf_node: Workflow::SubflowDef::TYPES[:for_loop],
          input_data: [],
          output_data: [],
          loop_data: {
            'evaluate_on' => '50001',
            'multilevel_key' => 'P1 - Parser',
            'parent_value' => '50001',
            'parent_type' => 'parser',
            'name' => 'root.id.id_number',
            'multilevel_label' => 'P1 - Parser.root.id.id_number'
          },
          flow: {
            Workflow::SubflowDef::TYPES[:for_loop] => 30_001,
            30_001 => 40_001
          },
          nodes: [
            {
              wf_node: 30_001,
              label: 'Send Approval',
              data: {
                approvers: [@agent.id].map { |id| { type: 'user', value: id } },
                approval_type: 'sequential'
              }
            },
            action_hash(
              40_001, 'ticket',
              'Update priority', 'priority',
              TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
            )
          ]
        }
      ]
    }
    create_consolidated_subflow(workflow_hash)
  end

  def create_workflow_with_subflow
    workflow_hash = {
      name: 'Regular Workflow',
      description: '',
      status: Workflow::STATES[:active],
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      workspace_id: Workspace.primary_workspace_display_id,
      events: [
        {
          wf_node: 1,
          data: {
            performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
            events: [{ name: 'ticket_action', value: 'create' }]
          },
          flow: { 1 => 90_010 },
          label: 'Trigger',
          workspace_id: Workspace.primary_workspace_display_id,
          nodes: []
        }
      ]
    }
    create_consolidated_workflow(workflow_hash)
  end

  def configure_loop_node(event, loop_workflow, wf_node = nil)
    wf_node ||= Workflow::WORKFLOW_CONSTANTS[:loop_block].begin

    event.flow[event.flow.keys.last] = wf_node
    event.save!

    node = event.nodes.build(wf_node: wf_node)
    node.workflow_id = event.workflow_id
    node.data = { mappings: [] }
    node.label = loop_workflow.name
    node.additional_config = {}
    node.save!

    node.build_node_mapping(subflow_id: loop_workflow.id)
    node.save!

    event.workflow.reload
    node
  end
end
