
# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Subflow Integration', type: :worker do
  include TicketHelper
  include Itil::ItilModuleHelper
  include WorkflowsHelper
  include UsersHelper
  include Itil::ChangeHelper
  include Workflow::FunctionalDataUtil
  include WorkflowV2ExecutionHelper

  let(:module_id) { Workflow::WF_MODULES_LIST['ticket'] }

  before { @agent.make_current }
  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @agent = add_agent(@account, name: Faker::Name.name, email: Faker::Internet.email, active: 1, role: 1, agent: 1, role_ids: [@account.roles.find_by(name: SpecConstants::ACCOUNT_ADMIN).id.to_s], ticket_permission: 1)
    @performer = @account.system_user_from_cache.make_current
  end

  before(:each) do
    # Stub account methods
    allow(Account).to receive(:current).and_return(@account)
    allow(@account).to receive(:workflow_feature_enabled?).and_return(true)
    Account.current.enable_er_wf_execution_job_id!
    Account.current.enable_er_subflows!
    Account.current.enable_wf_seamless_exe!
    Account.current.enable_er_wf_approval_group_ui_migration!
    Account.current.enable_parallel_approvals!
    Account.current.enable_er_nonblocking_approvals!
  end

  after(:all) do
    Account.current.clear_er_wf_execution_job_id!
    Account.current.clear_er_subflows!
    Account.current.clear_wf_seamless_exe!
    Account.current.clear_er_wf_approval_group_ui_migration!
    Account.current.clear_parallel_approvals!
    Account.current.clear_er_nonblocking_approvals!

    Current.wf_jid = nil
    Account.current.workflows.destroy_all

    Current.wf_jid = nil
    Current.wf_event_trigger_ids = nil
  end

  # =============================================================================
  # SUBFLOW PASS THROUGH MANAGER TESTING
  # =============================================================================

  describe 'Workflow::SubflowPassThroughManager' do
    let(:main_workflow) { create_test_workflow }
    let(:subflow) { create_test_subflow }
    let(:ticket) { create_ticket }
    let(:task) { create_task({ taskable_type: ticket.class.name, taskable_id: ticket.id, status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open], taskable_display_id: ticket.display_id }) }
    let(:test_execution_job_id) { SecureRandom.uuid }
    let(:test_wf_jid) { SecureRandom.uuid }

    before do
      # Configure subflow node in main workflow
      configure_subflow_node(main_workflow.events.first, subflow)

      # Set up Current context
      allow(Current).to receive(:wf_jid).and_return(test_wf_jid)

      # Mock Redis operations
      allow(BaseRedis).to receive(:get_key).and_call_original
      allow(BaseRedis).to receive(:set_key).and_call_original
      allow(BaseRedis).to receive(:remove_key).and_call_original
    end

    describe '#initialize' do
      it 'should initialize with correct parameters and setup execution job ID' do
        subflow_node = main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id }

        manager = Workflow::SubflowPassThroughManager.new(
          flow_root: subflow_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          current_node: subflow_node.wf_node
        )

        expect(manager.current_node).to eq(subflow_node.wf_node)
        expect(manager.execution_job_id).to eq(test_execution_job_id)
        expect(manager.workflow).to eq(main_workflow)
        expect(manager.evaluate_on).to eq(ticket)
      end

      it 'should resolve workflow id app callback controller' do
        workflow = main_workflow
        subflow_node = workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id }
        klass = Itil::AppCallbacksController.new
        params = { data: { data: { metadata: { subflow_node_id: subflow_node.id } } } }
        allow(klass).to receive(:params).and_return(params)
        expect(klass.send(:resolve_workflow_id, subflow.id)).to eq(workflow.id)
      end
    end

    describe '#Mandatory Requirements' do
      let(:subflow_node) { main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id } }

      it 'should raise error when subflow_node_id is not set on evaluate_on' do
        begin
          Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          ).execute
        rescue => e
          expect(e.class).to eq(Workflow::Exceptions::Subflow::SubflowNodeIdNotFound)
          expect(e.message).to eq("workflow: #{main_workflow.id}, evaluate_on: #{ticket.id}, jid: #{Current.wf_jid}, source: 'SUBFLOW_PASS_THROUGH_MANAGER'")
        end
      end

      it 'should raise error when execution_job_id is nil' do
        ticket.instance_variable_set(:@subflow_node_id, 1223)
        subflow_def = subflow.subflow_defs.first
        subflow_def.input_data = []
        subflow_def.output_data = []
        subflow_def.save!
        subflow_node.data = { mappings: {} }
        subflow_node.save!
        begin
          Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: nil,
            current_node: subflow_node.wf_node
          ).execute
        rescue => e
          expect(e.class).to eq(Workflow::Exceptions::Subflow::ExecutionJobIdRequired)
          expect(e.message).to eq("workflow: #{subflow.id}, evaluate_on: #{ticket.id}, jid: #{Current.wf_jid}")
        end
      end

      it 'raises ParentTriggerEventContextNotPresent if @parent_trigger_event_context is missing during output processing' do
        ticket.instance_variable_set(:@subflow_node_id, 1223)
        subflow_def = subflow.subflow_defs.first
        subflow_def.input_data = []
        subflow_def.output_data = [{ key: 'output_key', label: 'Output Key', type: 1, value: '{{input.string_key}}' }]
        subflow_def.save!
        subflow_node.data = { mappings: {} }
        subflow_node.save!

        manager = Workflow::SubflowPassThroughManager.new(
          flow_root: subflow_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          current_node: subflow_node.wf_node
        )

        begin
          manager.send(:resolve_output_placeholders)
        rescue => e
          expect(e.class).to eq(Workflow::Exceptions::Subflow::ParentTriggerEventContextNotPresent)
        end
      end
    end

    describe '#execute with preprocessing' do
      let(:subflow_node) { main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id } }
      let(:subflow_def) { subflow.subflow_defs.first }
      let(:manager) do
        Workflow::SubflowPassThroughManager.new(
          flow_root: subflow_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          current_node: subflow_node.wf_node
        )
      end

      let(:configurations) do
        [
          {
            key: 'string_key',
            label: 'String Key',
            type: 1,
            output_value: '{{input.string_key}}',
            mapping_value: '{{R1.item_name_value}}'
          },
          {
            key: 'boolean_key',
            label: 'Boolean Key',
            type: 3,
            output_value: '{{input.boolean_key}}',
            mapping_value: '{{E1.result}}'
          }
        ]
      end

      let(:sample_workflow_meta) do
        {
          '65001' => {
            'result' => true,
            'node_label_id' => 'E1'
          },
          '60001' => {
            'item_name_value' => 'test',
            'node_label_id' => 'R1'
          }
        }
      end

      before do
        configure_subflow_io_mappings(subflow_def, subflow_node, configurations)
        ticket.instance_variable_set(:@workflow_meta, sample_workflow_meta)
      end

      it 'should resolve inputs -> Execute the subflow -> Process outputs' do
        ticket.status = ::Ticket::TicketField::TicketStatus::CLOSED
        ticket.save!
        ticket.instance_variable_set(:@subflow_node_id, subflow_node.id)
        expect(BaseRedis).to receive(:set_key).with(
          Itil::RedisKeys::TRIGGER_EVENT_DATA % {
            execution_job_id: test_execution_job_id,
            evaluate_on_id: ticket.id,
            subflow_node_id: subflow_node.id,
            current_iteration: 0
          },
          {
            event_id: subflow_node.event.id,
            current_node: subflow_node.wf_node,
            flow_root_class: subflow_node.event.class.name,
            current_iteration: 0,
            total_iteration: 0
          }.to_json
        ).and_call_original
        expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
        expect(manager).to receive(:cleanup_trigger_event_data)
        expect(manager).to receive(:clear_subflow_context_file)

        result, ticket = manager.execute
        expect(result).to eq(false)
        processed_result = ticket.instance_variable_get(:@workflow_meta)
        result = processed_result[subflow_node.wf_node.to_s]
        expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:high])
        expect(result.keys).to eq(%w[string_key boolean_key node_label_id])
        expect(result['string_key']).to eq('test')
        expect(result['boolean_key']).to eq(true)
        expect(result['node_label_id']).to eq('S' + subflow_node.data[:label_id])
      end

      it 'should execute with approval as leaf node' do
        ticket.status = ::Ticket::TicketField::TicketStatus::CLOSED
        ticket.save!
        ticket.instance_variable_set(:@subflow_node_id, subflow_node.id)
        expect(BaseRedis).to receive(:set_key).with(
          Itil::RedisKeys::TRIGGER_EVENT_DATA % {
            execution_job_id: test_execution_job_id,
            evaluate_on_id: ticket.id,
            subflow_node_id: subflow_node.id,
            current_iteration: 0
          },
          {
            event_id: subflow_node.event.id,
            current_node: subflow_node.wf_node,
            flow_root_class: subflow_node.event.class.name,
            current_iteration: 0,
            total_iteration: 0
          }.to_json
        ).and_call_original

        expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
        ticket.workflow_approval_info = {}
        ticket.approval_meta_info = {}
        subflow_execution_id = "#{subflow_node.wf_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}"
        ticket.instance_variable_set(:@current_subflow_execution_id, subflow_execution_id)

        expect(manager).not_to receive(:cleanup_trigger_event_data)
        expect(manager).to receive(:clear_subflow_context_file)

        result, _ticket = manager.execute
        expect(result).to be_truthy
        expect(ticket.approval_meta_info).to eq({ linear_resumption: true })
        subflow_system_changes = ticket.instance_variable_get(:@subflow_system_changes)
        expect(subflow_system_changes[subflow_execution_id][:rule][:meta]).to eq({ approval_as_leaf: true })
      end

      it 'should execute with approval as leaf node for task' do
        change = create_change
        task = create_task({
          taskable_type: 'Itil::Change',
          taskable_id: change.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: change.display_id
        })

        manager = Workflow::SubflowPassThroughManager.new(
          flow_root: subflow_node.event,
          workflow: main_workflow,
          evaluate_on: task,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          current_node: subflow_node.wf_node
        )

        task.taskable.workflow_approval_info = {}
        task.taskable.approval_meta_info = {}
        manager.send(:cleanup_approval_meta)
      end

      it 'approval as leaf node - output data mismatch' do
        ticket.status = ::Ticket::TicketField::TicketStatus::CLOSED
        ticket.save!
        ticket.instance_variable_set(:@subflow_node_id, subflow_node.id)
        expect(BaseRedis).to receive(:set_key).with(
          Itil::RedisKeys::TRIGGER_EVENT_DATA % {
            execution_job_id: test_execution_job_id,
            evaluate_on_id: ticket.id,
            subflow_node_id: subflow_node.id,
            current_iteration: 0
          },
          {
            event_id: subflow_node.event.id,
            current_node: subflow_node.wf_node,
            flow_root_class: subflow_node.event.class.name,
            current_iteration: 0,
            total_iteration: 0
          }.to_json
        ).and_call_original

        expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
        ticket.workflow_approval_info = {}
        ticket.approval_meta_info = {}
        manager.send(:cleanup_approval_meta)

        expect(manager).not_to receive(:cleanup_trigger_event_data)
        expect(manager).to receive(:clear_subflow_context_file)
        allow(manager).to receive(:resolve_and_validate_output) do
          raise Workflow::Exceptions::Subflow::SubflowDataMismatch.new({
            args: {
              type: :output,
              expected: 'Number',
              result: 'String',
              key: 'boolean_key'
            },
            evaluate_on: ticket
          })
        end

        subflow_execution_id = "#{subflow_node.wf_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}"
        ticket.instance_variable_set(:@current_subflow_execution_id, subflow_execution_id)
        begin
          manager.execute
        rescue => e
          expect(e.class).to eq(Workflow::Exceptions::Subflow::SubflowDataMismatch)
          expect(e.message[:args]).to eq({ type: :output, expected: 'Number', result: 'String', key: 'boolean_key' })
          expect(e.message[:evaluate_on]).to eq(ticket)
          subflow_system_changes = ticket.instance_variable_get(:@subflow_system_changes)
          expect(subflow_system_changes).to be_present
          expect(subflow_system_changes.keys).to eq([subflow_execution_id])
          expect(subflow_system_changes[subflow_execution_id][:rule][:meta]).to eq({})
        end
      end

      it 'Invalid config in input' do
        ticket.status = ::Ticket::TicketField::TicketStatus::CLOSED
        ticket.save!
        ticket.instance_variable_set(:@subflow_node_id, subflow_node.id)
        subflow_def.input_data.first[:key] = subflow_def.input_data.first[:key] + '_1'
        subflow_def.save!
        expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])
        begin
          manager.execute
        rescue => e
          expect(e.class).to eq(Workflow::Exceptions::Subflow::SubflowDataMismatch)
          system_changes = ticket.instance_variable_get(:@subflow_system_changes).values.first.dig(:rule, :changes, :subflow_data_mismatch, :args)
          expect(system_changes[:type]).to eq(:input)
          expect(system_changes[:key]).to eq(subflow_def.input_data.first[:label])
          expect(system_changes[:expected]).to eq('String')
          expect(system_changes[:result]).to eq('Invalid configuration')
        end
      end

      it 'output data mismatch' do
        ticket.status = ::Ticket::TicketField::TicketStatus::CLOSED
        ticket.save!
        ticket.instance_variable_set(:@subflow_node_id, subflow_node.id)
        subflow_def.output_data.last[:type] = 2
        subflow_def.save!
        expect(ticket.impact).to eq(TicketConstants::IMPACT_KEYS_BY_TOKEN[:low])

        begin
          manager.execute
        rescue => e
          expect(e.class).to eq(Workflow::Exceptions::Subflow::SubflowDataMismatch)
          system_changes = ticket.instance_variable_get(:@subflow_system_changes).values.first.dig(:rule, :changes, :subflow_data_mismatch, :args)
          expect(system_changes[:type]).to eq(:output)
          expect(system_changes[:key]).to eq('Boolean Key')
          expect(system_changes[:expected]).to eq('Number')
          expect(system_changes[:result]).to eq('String')
        end

        args = {
          type: :output,
          expected: 'Number',
          result: 'String',
          key: 'boolean_key'
        }

        manager = Workflow::SubflowPassThroughManager.new(
          flow_root: subflow_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id,
          current_node: subflow_node.wf_node
        )

        allow(manager).to receive(:construct_activities_for_input).and_call_original
        allow_any_instance_of(Workflow::ContextManagers::SubflowContextManager).to receive(:get_parent_workflow_event).and_return(main_workflow.events.first)
        begin
          ticket.instance_variable_set(:@subflow_system_changes, nil)
          ticket.instance_variable_set(:@has_subflow_changes, false)
          manager.instance_variable_set(:@evaluate_on, ticket)
          manager.send(:raise_data_mismatch_exception, args, subflow_def, :output)
        rescue => e
          expect(manager).to have_received(:construct_activities_for_input).with(args, subflow_def).at_least(:once)
          expect(e.class).to eq(Workflow::Exceptions::Subflow::SubflowDataMismatch)
        end

        subflow = subflow_with_hidden_events
        hidden_event = subflow.events.find_by(wf_node: 2)
        manager = Workflow::SubflowPassThroughManager.new(
          flow_root: hidden_event,
          workflow: subflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id
        )
        allow(manager).to receive(:construct_activities_for_input).and_call_original
        begin
          ticket.instance_variable_set(:@subflow_system_changes, nil)
          ticket.instance_variable_set(:@has_subflow_changes, false)
          manager.instance_variable_set(:@evaluate_on, ticket)
          manager.send(:raise_data_mismatch_exception, args, subflow_def, :output)
        rescue => e
          expect(manager).to have_received(:construct_activities_for_input).with(args, hidden_event).at_least(:once)
          expect(e.class).to eq(Workflow::Exceptions::Subflow::SubflowDataMismatch)
        end

        allow(manager).to receive(:process_outputs).and_return(true)
        allow(manager).to receive(:execute_subflow_service).and_return(true)
        manager.execute
      ensure
        allow_any_instance_of(Workflow::ContextManagers::SubflowContextManager).to receive(:get_parent_workflow_event).and_call_original
      end

      it 'should call remove_action_performed when subflow condition evaluates to false (no actions executed)' do
        service = Workflow::WorkflowPassThroughService.new(
          flow_root: subflow_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        service.instance_variable_set(:@current_node, subflow_node.wf_node)
        ticket.status = ::Ticket::TicketField::TicketStatus::OPEN
        ticket.save!
        expect(service.context_manager).to receive(:add_action_performed).and_call_original
        expect(service.context_manager).to receive(:remove_action_performed).and_call_original
        service.execute
        expect(service.context_manager.actions_performed).to be_empty
      end

      it 'should return next_node from parent_trigger_event_context for callback resumption' do
        service = Workflow::WorkflowPassThroughService.new(
          flow_root: subflow_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer
        )
        event = subflow_node.event
        event.flow[subflow_node.wf_node] = 80001
        ticket.instance_variable_set(:@parent_trigger_event_context, { 'current_node' => subflow_node.wf_node })
        expect(service.send(:get_current_node)).to eq(80001)
      end

      it 'should return evaluate_on when current_node is nil' do
        service = Workflow::WorkflowPassThroughService.new(
          flow_root: subflow_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer
        )
        allow(Rails.logger).to receive(:info).and_call_original
        ticket.wf_event_id = 1234
        ticket.save!
        allow(service).to receive(:get_current_node).and_return(nil)
        service.execute
        expect(service).not_to receive(:node_type)
        expect(service.context_manager).not_to receive(:before_call)
        expect(Rails.logger).to have_received(:info).with(a_string_including('Current node is nil, Returning')).at_least(:once)
      end

      it 'should add action_performed as data mismatch even when no actions executed' do
        service = Workflow::WorkflowPassThroughService.new(
          flow_root: subflow_node.event,
          workflow: main_workflow,
          evaluate_on: ticket,
          doer: @performer
        )

        service.instance_variable_set(:@current_node, subflow_node.wf_node)
        ticket.status = ::Ticket::TicketField::TicketStatus::OPEN
        ticket.save!
        subflow_def.input_data.last[:type] = 2
        subflow_def.save!
        begin
          service.execute
        rescue => e
          expect(e.class).to eq(Workflow::Exceptions::Subflow::SubflowDataMismatch)
        end
        action_performed = service.context_manager.actions_performed
        expect(action_performed.count).to eq(1)
        expect(action_performed.first[:name]).to eq(:subflow_executed)
        expect(action_performed.first[:subflow_execution_id]).to be_present
        expect(action_performed.first[:subflow_node]).to eq(subflow_node.wf_node)

        central_changes = ticket.instance_variable_get(:@central_changes)
        expect(central_changes[:system_changes].count).to eq(1)
        subflow_changes = central_changes[:system_changes].first[:subflow_changes]
        expect(subflow_changes.count).to eq(1)
        expect(subflow_changes.first[:execution_id]).to eq(action_performed.first[:subflow_execution_id])
        expect(subflow_changes.first[:changes][:subflow_data_mismatch]).to eq({ args: { type: :input, expected: 'Number', result: 'String', key: 'Boolean Key' } })
      end
    end

    describe '#misc cases' do
      let(:subflow_node) { main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id } }
      let(:manager) do
        Workflow::SubflowPassThroughManager.new(
          flow_root: subflow.subflow_defs.first,
          workflow: subflow,
          evaluate_on: ticket,
          doer: @performer,
          execution_job_id: test_execution_job_id
        )
      end

      it 'should log break condition logger' do
        allow(Rails.logger).to receive(:info).and_call_original
        manager.send(:process_outputs, [true, ticket])
        expect(Rails.logger).to have_received(:info).with(a_string_including('["SUBFLOW_PASS_THROUGH_MANAGER"]').and(a_string_including('Hidden Node encountered'))).at_least(:once)
      end

      it 'should handle merge mapping with data' do
        mappings = [{ key: 'string_key', label: 'String Key', type: 1 }]
        data = [{ key: 'string_key', label: 'String Key', value: '{{input.string_key}}' }]
        result = manager.send(:merge_mapping_with_data, mappings, data)
        expect(result).to eq([{ key: 'string_key', label: 'String Key', type: 1, value: '{{input.string_key}}' }])
      end

      it 'should handle merge mapping when data present and mapping is not present' do
        mappings = [{ key: 'string_key', label: 'String Key', type: 1 }]
        data = []
        result = manager.send(:merge_mapping_with_data, mappings, data)
        expect(result).to eq([{ key: 'string_key', label: 'String Key', type: 1, value: nil }])
      end

      it 'should save handle output processing when necessary data is missing' do
        allow(BaseRedis).to receive(:get_key).and_return({ 'event_id' => 123, 'flow_root_class' => 'Workflow::WorkflowEvent' }.to_json)
        result = manager.send(:process_outputs, [false, ticket])
        expect(result.first).to eq(false)
      end

      it 'stores data as JSON when expected type is object during input/output processing' do
        resolvable_data = [{ key: 'object_key', label: 'Object Key', type: 5, value: '{{input.object_key}}' }]
        subflow_def = subflow.subflow_defs.first
        sample_data = { key: 'value' }
        allow(manager).to receive(:resolve_placeholders).and_return(sample_data.to_json)
        result = manager.send(:resolve_and_validate_data, resolvable_data, subflow_def, :output, :@subflow_meta)
        expect(result).to eq({ 'object_key' => sample_data.to_json })

        s3_path = Workflow::FunctionalDataUtil::CONTEXT_DATA_FILE_NAME % { job_id: manager.execution_job_id }
        CloudAdapter::Storage.store(s3_path, Marshal.dump({ '55001' => { 'result' => true } }), S3_CONFIG[:bucket])
        ticket.instance_variable_set(:@parent_trigger_event_context, { 'current_node' => 90001, 'event_id' => main_workflow.events.first.id, 'flow_root_class' => main_workflow.events.first.class.name, 'current_iteration' => 0 })
        allow(manager).to receive(:node_label_id).and_return('S1')
        manager.instance_variable_set(:@subflow_node, subflow_node)
        manager.send(:save_output_to_parent, result)
        data = Marshal.load(CloudAdapter::Storage.read(s3_path, S3_CONFIG[:bucket]))
        expect(data.keys).to eq(%w[55001 90001])
        expect(data['55001']).to eq({ 'result' => true })
        expect(data['90001']).to eq({ 'object_key' => sample_data.to_json, 'node_label_id' => 'S1' })

        # handles exception cases gracefully
        allow(CloudAdapter::Storage).to receive(:read).and_raise(Aws::S3::Errors::NoSuchKey.new(nil, 'NoSuchKey'))
        manager.send(:save_output_to_parent, result)
      ensure
        CloudAdapter::Storage.delete(s3_path, S3_CONFIG[:bucket])
      end

      it 'should validate the resultant data type' do
        expect(manager.send(:value_matches_type?, [], :array)).to eq(true)
        expect(manager.send(:value_matches_type?, [], :object)).to eq(false)
        expect(manager.send(:value_matches_type?, [], :invalid_type)).to eq(false)
      end
    end

    describe 'condition node validation' do
      context 'subflow placeholders in condition' do
        it 'should validate the input placeholders in condition' do
          rule_hash = {
            evaluate_on: '11001',
            name: 'boolean',
            parent_type: 'input',
            parent_value: '11001',
            multilevel_key: 'Input data',
            multilevel_label: 'Input data.boolean',
            operator: 'selected'
          }
          evaluate_on_value = { '11001' => { 'boolean' => true, 'node_label_id' => 'input' } }
          condition = RuleEngine::Condition.new(rule_hash, :input)
          handler = Va::Handlers::Subflow.new(condition, rule_hash)
          expect(handler.send(:selected, evaluate_on_value)).to eq(true)
        end

        it 'should validate the output placeholders in condition' do
          rule_hash = {
            evaluate_on: '90001',
            name: 'boolean',
            parent_type: 'output',
            parent_value: '90001',
            multilevel_key: 'S1 - Input condition',
            multilevel_label: 'S1.boolean',
            operator: 'not_selected'
          }
          evaluate_on_value = { '90001' => { 'boolean' => 'true', 'node_label_id' => 'S1' } }
          condition = RuleEngine::Condition.new(rule_hash, :output)
          handler = Va::Handlers::Subflow.new(condition, rule_hash)
          expect(handler.send(:not_selected, evaluate_on_value)).to eq(false)
        end
      end
    end
  end

  describe 'Subflow Execution with hidden events' do
    before do
      Account.current.workflows.destroy_all
    end

    it 'should execute the subflow' do
      test_wf_jid = SecureRandom.uuid
      allow(Current).to receive(:wf_jid).and_return(test_wf_jid)
      subflow = subflow_with_hidden_events
      workflow = workflow_with_hidden_event
      configure_subflow_node(workflow.events.first, subflow)
      allow_any_instance_of(Workflow::Executors::WebRequestExecutor).to receive(:generate_api_webrequest).and_return(true)
      ticket = nil
      Sidekiq::Testing.inline! do
        ticket = create_ticket
      end

      # Check main workflow S3 context
      wf_key = wf_execution_job_id(@account.id, test_wf_jid, workflow.id)
      wf_execution_jid = BaseRedis.get_key(wf_key)
      wf_s3_file_path = wf_s3_file_path(wf_execution_jid)
      data = Marshal.load(CloudAdapter::Storage.read(wf_s3_file_path, S3_CONFIG[:bucket]))
      expected_data = {
        '65001' => {
          'result' => true,
          'node_label_id' => 'E' + workflow.nodes.find_by(wf_node: 65001).data[:label_id].to_s
        }
      }
      expect(data).to eq(expected_data)

      # Check subflow S3 context
      sf_node_id = workflow.nodes.find_by(wf_node: 90001).id
      sf_key = sf_execution_job_id(@account.id, test_wf_jid, ticket.id, sf_node_id)
      sf_execution_jid = BaseRedis.get_key(sf_key)
      sf_s3_file_path = sf_s3_file_path(ticket.id, sf_node_id, sf_execution_jid)
      data = Marshal.load(CloudAdapter::Storage.read(sf_s3_file_path, S3_CONFIG[:bucket]))

      expected_data = {
        '11001' => {
          'node_label_id' => 'input'
        },
        '65001' => {
          'result' => true,
          'node_label_id' => 'E1'
        }
      }
      expect(data).to eq(expected_data)

      # Ensure seamless execution - writes the file using the parent workflow's ID, even if a hidden event occurs in the subflow
      expect(Current.wf_locked).to eq(subflow.events.first.id)
      wf_s3_file_path = Va::EventContext::EVENT_CONTEXT_FILE_NAME % { wf_jid: test_wf_jid, workflow_id: workflow.id }
      data = JSON.load(CloudAdapter::Storage.read(wf_s3_file_path, S3_CONFIG[:bucket]))
      expected_data = {
        'user' => @agent.id,
        'current_transaction' => 'create',
        'current_events' => { 'ticket_action' => 'create', 'incident' => 'create' },
        'system_trigger' => false,
        'matched_workflows' => []
      }
      expect(data).to eq(expected_data)
    ensure
      BaseRedis.remove_key(sf_key)
      BaseRedis.remove_key(wf_key)
      CloudAdapter::Storage.delete(wf_s3_file_path, S3_CONFIG[:bucket])
      CloudAdapter::Storage.delete(sf_s3_file_path, S3_CONFIG[:bucket])
    end
  end

  # =============================================================================
  # DATA TYPE RESOLVER TESTING
  # =============================================================================

  describe 'Workflow::Resolvers::DataTypeResolver' do
    let(:resolver_class) { Workflow::Resolvers::DataTypeResolver }

    describe '#initialize' do
      it 'initializes with value and expected type, trims string values' do
        resolver = resolver_class.new('  test string  ', :string)
        expect(resolver.instance_variable_get(:@value)).to eq('  test string  ')
        expect(resolver.instance_variable_get(:@expected_type)).to eq(:string)
        expect(resolver.instance_variable_get(:@trimmed_value)).to eq('test string')
      end

      it 'does not trim non-string values' do
        resolver = resolver_class.new(123, :number)
        expect(resolver.instance_variable_get(:@trimmed_value)).to eq(123)
      end
    end

    describe '#resolve' do
      context 'when value is not a string' do
        it 'returns the original value unchanged' do
          resolver = resolver_class.new(123, :string)
          expect(resolver.resolve).to eq(123)
        end

        it 'returns non-string arrays unchanged' do
          array_value = [1, 2, 3]
          resolver = resolver_class.new(array_value, :array)
          expect(resolver.resolve).to eq(array_value)
        end
      end

      context 'when value is empty string' do
        it 'returns fallback value for boolean type' do
          resolver = resolver_class.new('', :boolean)
          expect(resolver.resolve).to eq(false)
        end

        it 'returns fallback value for string type' do
          resolver = resolver_class.new('  ', :string)
          expect(resolver.resolve).to eq('')
        end

        it 'returns fallback value for object type' do
          resolver = resolver_class.new('', :object)
          expect(resolver.resolve).to eq({})
        end

        it 'returns original value for unknown types' do
          resolver = resolver_class.new('', :unknown_type)
          expect(resolver.resolve).to eq('')
        end
      end

      context 'string type resolution' do
        it 'returns the original string value' do
          resolver = resolver_class.new('test string', :string)
          expect(resolver.resolve).to eq('test string')
        end
      end

      context 'boolean type resolution' do
        it 'resolves truthy values correctly' do
          %w[true 1 yes TRUE Yes YeS].each do |truthy_value|
            resolver = resolver_class.new(truthy_value, :boolean)
            expect(resolver.resolve).to eq(true), "Expected '#{truthy_value}' to resolve to true"
          end
        end

        it 'resolves falsy values correctly' do
          %w[false 0 no FALSE No FalSE].each do |falsy_value|
            resolver = resolver_class.new(falsy_value, :boolean)
            expect(resolver.resolve).to eq(false), "Expected '#{falsy_value}' to resolve to false"
          end
        end

        it 'returns original value for unrecognized boolean strings' do
          resolver = resolver_class.new('maybe', :boolean)
          expect(resolver.resolve).to eq('maybe')
        end
      end

      context 'number type resolution' do
        it 'converts valid integer strings to integers' do
          resolver = resolver_class.new('123', :number)
          expect(resolver.resolve).to eq(123)
        end

        it 'converts negative integer strings to integers' do
          resolver = resolver_class.new('-456', :number)
          expect(resolver.resolve).to eq(-456)
        end

        it 'returns original value for non-integer strings' do
          ['12.34', 'abc123', '12a', 'not_a_number'].each do |invalid_number|
            resolver = resolver_class.new(invalid_number, :number)
            expect(resolver.resolve).to eq(invalid_number), "Expected '#{invalid_number}' to return original value"
          end
        end
      end

      context 'array type resolution' do
        it 'parses valid JSON arrays' do
          resolver = resolver_class.new('[1, 2, 3]', :array)
          expect(resolver.resolve).to eq([1, 2, 3])
        end

        it 'parses JSON arrays with homogeneous string elements' do
          resolver = resolver_class.new('["a", "b", "c"]', :array)
          expect(resolver.resolve).to eq(%w[a b c])
        end

        it 'returns original value for invalid JSON arrays' do
          allow(Rails.logger).to receive(:info)
          resolver = resolver_class.new('[1, 2, invalid_json]', :array)
          result = resolver.resolve
          expect(result).to eq('[1, 2, invalid_json]')
          expect(Rails.logger).to have_received(:info).with(match(/Error parsing JSON array/))
        end

        it 'returns original value for non-array-like strings' do
          resolver = resolver_class.new('not an array', :array)
          expect(resolver.resolve).to eq('not an array')
        end

        it 'raises error for arrays with mixed data types' do
          allow(Rails.logger).to receive(:info)
          resolver = resolver_class.new('[1, "string", true]', :array)
          result = resolver.resolve
          expect(result).to eq('[1, "string", true]')
          expect(Rails.logger).to have_received(:info).with(match(/Error parsing JSON array/))
        end

        it 'handles empty arrays' do
          resolver = resolver_class.new('[]', :array)
          expect(resolver.resolve).to eq([])
        end
      end

      context 'object type resolution' do
        it 'parses valid JSON objects' do
          resolver = resolver_class.new('{"key": "value"}', :object)
          expect(resolver.resolve).to eq({ 'key' => 'value' })
        end

        it 'parses Ruby hash syntax with symbol keys' do
          resolver = resolver_class.new('{test: "value"}', :object)
          expect(resolver.resolve).to eq({ 'test' => 'value' })
        end

        it 'parses Ruby hash syntax with arrow notation' do
          resolver = resolver_class.new('{"key" => "value"}', :object)
          expect(resolver.resolve).to eq({ 'key' => 'value' })
        end

        it 'handles complex Ruby hash syntax' do
          resolver = resolver_class.new('{user_name: "john", age => 30}', :object)
          expect(resolver.resolve).to eq({ 'user_name' => 'john', 'age' => 30 })
        end

        it 'returns original value for invalid JSON objects' do
          allow(Rails.logger).to receive(:info)
          resolver = resolver_class.new('{"invalid": json}', :object)
          result = resolver.resolve
          expect(result).to eq('{"invalid": json}')
          expect(Rails.logger).to have_received(:info).with(match(/Error parsing JSON object/))
        end

        it 'returns original value for non-object-like strings' do
          resolver = resolver_class.new('not an object', :object)
          expect(resolver.resolve).to eq('not an object')
        end
      end

      context 'unknown type resolution' do
        it 'returns original value for unknown types' do
          resolver = resolver_class.new('some value', :unknown_type)
          expect(resolver.resolve).to eq('some value')
        end
      end
    end

    describe 'private methods' do
      let(:resolver) { resolver_class.new('test', :string) }

      describe '#json_array?' do
        it 'identifies valid JSON array format' do
          resolver.instance_variable_set(:@trimmed_value, '[1, 2, 3]')
          expect(resolver.send(:json_array?)).to eq(true)
        end

        it 'rejects non-array format' do
          resolver.instance_variable_set(:@trimmed_value, '{key: value}')
          expect(resolver.send(:json_array?)).to eq(false)
        end
      end

      describe '#json_object?' do
        it 'identifies valid JSON object format' do
          resolver.instance_variable_set(:@trimmed_value, '{"key": "value"}')
          expect(resolver.send(:json_object?)).to eq(true)
        end

        it 'rejects non-object format' do
          resolver.instance_variable_set(:@trimmed_value, '[1, 2, 3]')
          expect(resolver.send(:json_object?)).to eq(false)
        end
      end

      describe '#normalize_ruby_syntax' do
        it 'converts arrow syntax to colon syntax' do
          result = resolver.send(:normalize_ruby_syntax, '{"key" => "value"}')
          expect(result).to eq('{"key":"value"}')
        end

        it 'converts symbol keys to quoted string keys' do
          result = resolver.send(:normalize_ruby_syntax, '{test: "value"}')
          expect(result).to eq('{"test": "value"}')
        end

        it 'handles complex mixed syntax' do
          result = resolver.send(:normalize_ruby_syntax, '{user_name: "john", "age" => 30}')
          expect(result).to eq('{"user_name": "john", "age":30}')
        end
      end

      describe '#validate_array_homogeneity' do
        it 'does not raise error for empty arrays' do
          expect { resolver.send(:validate_array_homogeneity, []) }.not_to raise_error
        end

        it 'does not raise error for homogeneous arrays' do
          expect { resolver.send(:validate_array_homogeneity, [1, 2, 3]) }.not_to raise_error
          expect { resolver.send(:validate_array_homogeneity, %w[a b c]) }.not_to raise_error
        end

        it 'raises error for heterogeneous arrays' do
          expect { resolver.send(:validate_array_homogeneity, [1, 'string', true]) }
            .to raise_error(JSON::ParserError, /Array contains mixed data types/)
        end
      end

      describe '#fallback_value' do
        it 'returns correct fallback for known types' do
          resolver.instance_variable_set(:@expected_type, :boolean)
          expect(resolver.send(:fallback_value)).to eq(false)

          resolver.instance_variable_set(:@expected_type, :string)
          expect(resolver.send(:fallback_value)).to eq('')

          resolver.instance_variable_set(:@expected_type, :object)
          expect(resolver.send(:fallback_value)).to eq({})
        end

        it 'returns original value for unknown types' do
          resolver.instance_variable_set(:@expected_type, :unknown)
          expect(resolver.send(:fallback_value)).to eq('test')
        end
      end
    end
  end

  # =============================================================================
  # POST CALLBACK EXECUTION TESTING
  # =============================================================================

  describe 'Post Callback Execution - Va::Util methods' do
    let(:main_workflow) { create_test_workflow }
    let(:subflow) { create_test_subflow }
    let(:ticket) { create_ticket }
    let(:test_execution_job_id) { SecureRandom.uuid }
    let(:test_wf_jid) { SecureRandom.uuid }
    let(:performer) { @performer }
    let(:util_instance) { Object.new.extend(Va::Util) }

    before do
      configure_subflow_node(main_workflow.events.first, subflow)

      allow(Current).to receive(:wf_jid).and_return(test_wf_jid)

      allow(BaseRedis).to receive(:get_key).and_call_original
      allow(BaseRedis).to receive(:set_key).and_call_original
      allow(BaseRedis).to receive(:remove_key).and_call_original
    end

    describe '#resume_workflow_after_callback' do
      let(:flow_root) { subflow.subflow_defs.first }

      context 'when subflow encounters hidden event (should_break = true)' do
        it 'should call resume_subflow and handle subflow execution with hidden event' do
          sf_context_manager = double('SubflowContextManager')
          allow(sf_context_manager).to receive(:instance_variable_get).with(:@next_event).and_return(nil)

          manager_double = double('SubflowPassThroughManager')
          allow(Workflow::SubflowPassThroughManager).to receive(:new).and_return(manager_double)
          allow(manager_double).to receive(:execute).and_return([true, ticket])
          allow(manager_double).to receive(:sf_context_manager).and_return(sf_context_manager)

          tracker_double = double('ExecutionJobTracker')
          allow(Workflow::ExecutionJobTracker).to receive(:new).and_return(tracker_double)
          allow(tracker_double).to receive(:load_job_id).and_return(test_execution_job_id)

          ticket.instance_variable_set(:@subflow_node_id, main_workflow.events.first.nodes.first.id)

          allow(util_instance).to receive(:build_activites_and_return).and_return(ticket)

          result = util_instance.resume_workflow_after_callback(flow_root, ticket, performer, subflow)
          expect(result).to eq(ticket)
        end
      end

      context 'when normal workflow (not subflow)' do
        it 'should create WorkflowPassThroughService and execute' do
          normal_workflow = create_test_workflow('Normal Workflow')
          normal_flow_root = normal_workflow.events.first

          service_double = double('WorkflowPassThroughService')
          expect(Workflow::WorkflowPassThroughService).to receive(:new).with(
            flow_root: normal_flow_root,
            workflow: normal_flow_root.workflow,
            evaluate_on: ticket,
            doer: performer
          ).and_return(service_double)
          expect(service_double).to receive(:execute)

          util_instance.resume_workflow_after_callback(normal_flow_root, ticket, performer, normal_workflow)
        end
      end

      context 'when er_subflows flag is disabled' do
        before do
          allow(Account.current).to receive(:er_subflows?).and_return(false)
        end

        it 'should use legacy safe_send pass_through method' do
          expect(flow_root).to receive(:safe_send).with(:pass_through, ticket, performer)
          util_instance.resume_workflow_after_callback(flow_root, ticket, performer, subflow)
        end
      end

      context 'error handling' do
        it 'should capture and re-raise exceptions with NewRelic notification' do
          allow(Account.current).to receive(:er_subflows?).and_return(false)
          test_error = StandardError.new('Test error')
          allow(flow_root).to receive(:safe_send).and_raise(test_error)

          expect(NewRelic::Agent).to receive(:notice_error).with(test_error, hash_including(:backtrace))

          expect { util_instance.resume_workflow_after_callback(flow_root, ticket, performer, subflow) }
            .to raise_error(StandardError, 'Test error')
        end
      end
    end

    describe '#resume_subflow - Critical Subflow Business Logic' do
      let(:subflow_node) { main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id } }
      let(:flow_root) { subflow.subflow_defs.first }

      before do
        tracker_double = double('ExecutionJobTracker')
        allow(Workflow::ExecutionJobTracker).to receive(:new).and_return(tracker_double)
        allow(tracker_double).to receive(:load_job_id).and_return(test_execution_job_id)

        ticket.instance_variable_set(:@subflow_node_id, subflow_node.id)
      end

      context 'when subflow execution encounters hidden event' do
        it 'should handle hidden event and build activities' do
          sf_context_manager = double('SubflowContextManager')
          allow(sf_context_manager).to receive(:instance_variable_get).with(:@next_event).and_return(nil)

          manager_double = double('SubflowPassThroughManager')
          allow(Workflow::SubflowPassThroughManager).to receive(:new).and_return(manager_double)
          allow(manager_double).to receive(:execute).and_return([true, ticket])
          allow(manager_double).to receive(:sf_context_manager).and_return(sf_context_manager)

          expect(util_instance).to receive(:build_activites_and_return).with(ticket, test_execution_job_id, false, sf_context_manager).and_return(ticket)

          result = util_instance.safe_send(:resume_subflow, flow_root, ticket, performer, subflow)
          expect(result).to eq(ticket)
        end

        it 'should create actual activities from add_action_performed when hidden event occurs' do
          ticket.instance_variable_set(:@has_subflow_changes, true)

          trigger_data = {
            event_id: main_workflow.events.first.id,
            current_node: subflow_node.wf_node,
            flow_root_class: main_workflow.events.first.class.name,
            current_iteration: 0,
            total_iteration: 0
          }
          trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
            execution_job_id: test_execution_job_id,
            evaluate_on_id: ticket.id,
            subflow_node_id: subflow_node.id,
            current_iteration: 0
          }
          allow(BaseRedis).to receive(:get_key).with(trigger_key).and_return(trigger_data.to_json)

          subflow_execution_id = "#{subflow_node.wf_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}"
          subflow_changes = {
            subflow_execution_id => {
              rule: {
                id: subflow.id,
                name: subflow.name,
                properties: {
                  current_event_name: 'Hidden Event Processing',
                  subflow_info: {
                    workflow_id: subflow.id,
                    workflow_name: subflow.name,
                    execution_id: subflow_execution_id
                  }
                },
                changes: {
                  hidden_event_processed: { from: false, to: true },
                  event_type: { from: nil, to: 'timer_expiration' },
                  processing_timestamp: { from: nil, to: Time.current.iso8601 }
                }
              }
            }
          }
          ticket.instance_variable_set(:@subflow_system_changes, subflow_changes)

          sf_context_manager = double('SubflowContextManager')
          allow(sf_context_manager).to receive(:instance_variable_get).with(:@next_event).and_return(nil)

          manager_double = double('SubflowPassThroughManager')
          allow(Workflow::SubflowPassThroughManager).to receive(:new).and_return(manager_double)
          allow(manager_double).to receive(:execute).and_return([true, ticket])
          allow(manager_double).to receive(:sf_context_manager).and_return(sf_context_manager)

          result = util_instance.safe_send(:resume_subflow, flow_root, ticket, performer, subflow)

          central_changes = ticket.instance_variable_get(:@central_changes)
          expect(central_changes).to be_present
          expect(central_changes[:system_changes]).to be_present

          hidden_event_activity = central_changes[:system_changes].find do |change|
            change.is_a?(Hash) &&
            change.dig(:subflow_changes)&.any? { |sc| sc.dig(:changes, :hidden_event_processed) }
          end

          expect(hidden_event_activity).to be_present, 'Expected hidden event activity to be constructed'
          expect(hidden_event_activity[:subflow_changes]).to be_present

          hidden_change = hidden_event_activity[:subflow_changes].first
          expect(hidden_change[:execution_id]).to be_present
          expect(hidden_change[:execution_id]).to match(/#{subflow_node.wf_node}_\d+_\w+/)
          expect(hidden_change[:changes][:hidden_event_processed]).to eq({ from: false, to: true })
          expect(hidden_change[:changes][:event_type]).to eq({ from: nil, to: 'timer_expiration' })

          expect(result).to eq(ticket)
        end

        it 'should clear parent context when data_type mismatch on callback resumption' do
          trigger_data = {
            event_id: main_workflow.events.first.id,
            current_node: subflow_node.wf_node,
            flow_root_class: main_workflow.events.first.class.name
          }
          trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
            execution_job_id: test_execution_job_id,
            evaluate_on_id: ticket.id,
            subflow_node_id: subflow_node.id,
            current_iteration: 0
          }
          allow(BaseRedis).to receive(:get_key).with(trigger_key).and_return(trigger_data.to_json)

          manager_double = double('SubflowPassThroughManager')
          allow(Workflow::SubflowPassThroughManager).to receive(:new).and_return(manager_double)
          error_message = { args: { type: :output, key: 'test_key', expected: 'String', result: 'Number' }, evaluate_on: ticket }
          exception = Workflow::Exceptions::Subflow::SubflowDataMismatch.new(error_message)
          allow(manager_double).to receive(:execute).and_raise(exception)

          context_manager_double = double('ContextManager')
          allow(Workflow::ContextManagers::Base).to receive(:new).and_return(context_manager_double)
          allow(context_manager_double).to receive(:handle_default_context).and_return(true)

          util_instance.safe_send(:resume_subflow, flow_root, ticket, performer, subflow)
          expect(context_manager_double).to have_received(:handle_default_context).once
        end
      end

      context 'when subflow execution completes normally' do
        it 'should resume parent workflow' do
          manager_double = double('SubflowPassThroughManager')
          allow(Workflow::SubflowPassThroughManager).to receive(:new).and_return(manager_double)
          allow(manager_double).to receive(:execute).and_return([false, ticket])

          expect(util_instance).to receive(:resume_parent_workflow).with(ticket, performer).and_return(ticket)

          result = util_instance.safe_send(:resume_subflow, flow_root, ticket, performer, subflow)
          expect(result).to eq(ticket)
        end
      end

      context 'when SubflowDataMismatch exception occurs' do
        it 'should handle data mismatch exception and build activities' do
          manager_double = double('SubflowPassThroughManager')
          allow(Workflow::SubflowPassThroughManager).to receive(:new).and_return(manager_double)

          error_message = { args: { type: :output, key: 'test_key', expected: 'String', result: 'Number' }, evaluate_on: ticket }
          exception = Workflow::Exceptions::Subflow::SubflowDataMismatch.new(error_message)
          allow(manager_double).to receive(:execute).and_raise(exception)

          expect(NewRelic::Agent).to receive(:notice_error).with(exception, custom_params: error_message[:args])
          expect(util_instance).to receive(:build_activites_and_return).with(ticket, test_execution_job_id, true).and_return(ticket)

          begin
            util_instance.safe_send(:resume_subflow, flow_root, ticket, performer, subflow)
          rescue => e
            expect(e.class).to eq(Workflow::Exceptions::Subflow::ParentTriggerEventContextNotPresent)
          end
        end
      end
    end

    describe '#build_activites_and_return - Activity Construction Logic' do
      let(:subflow_node) { main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id } }

      before do
        trigger_data = {
          event_id: main_workflow.events.first.id,
          current_node: subflow_node.wf_node,
          flow_root_class: main_workflow.events.first.class.name,
          current_iteration: 0,
          total_iteration: 0
        }
        trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
          execution_job_id: test_execution_job_id,
          evaluate_on_id: ticket.id,
          subflow_node_id: subflow_node.id,
          current_iteration: 0
        }
        allow(BaseRedis).to receive(:get_key).with(trigger_key).and_return(trigger_data.to_json)

        ticket.instance_variable_set(:@subflow_node_id, subflow_node.id)
      end

      context 'when evaluate_on has no subflow changes' do
        it 'should return evaluate_on without building activities' do
          result = util_instance.safe_send(:build_activites_and_return, ticket, test_execution_job_id)
          expect(result).to eq(ticket)
        end
      end

      context 'when evaluate_on has subflow changes - Real Activity Construction' do
        before do
          ticket.instance_variable_set(:@has_subflow_changes, true)
        end

        it 'should construct real activities from actual context manager actions_performed' do
          trigger_data = {
            event_id: main_workflow.events.first.id,
            current_node: subflow_node.wf_node,
            flow_root_class: main_workflow.events.first.class.name,
            current_iteration: 0,
            total_iteration: 0
          }
          trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
            execution_job_id: test_execution_job_id,
            evaluate_on_id: ticket.id,
            subflow_node_id: subflow_node.id,
            current_iteration: 0
          }
          allow(BaseRedis).to receive(:get_key).with(trigger_key).and_return(trigger_data.to_json)

          flow_root = main_workflow.events.first
          context_manager = Workflow::ContextManagers::Base.new(
            flow_root: flow_root,
            workflow: main_workflow,
            evaluate_on: ticket
          )
          allow(Workflow::ContextManagers::Base).to receive(:new).and_return(context_manager)

          subflow_execution_id = "#{subflow_node.wf_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}"
          context_manager.add_action_performed({
            name: :subflow_executed,
            subflow_execution_id: subflow_execution_id,
            subflow_node: subflow_node.wf_node
          })

          subflow_changes = {
            subflow_execution_id => {
              rule: {
                id: subflow.id,
                name: subflow.name,
                workspace_id: subflow.workspace_id,
                properties: {
                  current_event_name: subflow.subflow_defs.first.label,
                  subflow_info: {
                    workflow_id: subflow.id,
                    workflow_name: subflow.name,
                    workspace_id: subflow.workspace_id,
                    execution_id: subflow_execution_id
                  }
                },
                changes: {
                  impact: { from: 'low', to: 'high' },
                  priority: { from: 'low', to: 'medium' }
                }
              }
            }
          }
          ticket.instance_variable_set(:@subflow_system_changes, subflow_changes)

          result = util_instance.safe_send(:build_activites_and_return, ticket, test_execution_job_id)

          central_changes = ticket.instance_variable_get(:@central_changes)
          expect(central_changes).to be_present
          expect(central_changes[:system_changes]).to be_present
          expect(central_changes[:system_changes]).to be_an(Array)

          merged_activity = central_changes[:system_changes].find do |change|
            change.is_a?(Hash) && change.key?(:subflow_changes)
          end
          expect(merged_activity).to be_present
          expect(merged_activity[:subflow_changes]).to be_present
          expect(merged_activity[:subflow_changes].first[:changes]).to include(:impact, :priority)

          expect(ticket.instance_variable_get(:@subflow_system_changes)).to be_nil
          expect(ticket.instance_variable_get(:@has_subflow_changes)).to be_nil
          expect(result).to eq(ticket)
        end

        it 'should handle multiple subflow actions and merge them correctly in taskable for task entity' do
          change = create_change
          task = create_task({
            taskable_type: 'Itil::Change',
            taskable_id: change.id,
            status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
            taskable_display_id: change.display_id
          })
          trigger_data = {
            event_id: main_workflow.events.first.id,
            current_node: subflow_node.wf_node,
            flow_root_class: main_workflow.events.first.class.name,
            current_iteration: 0,
            total_iteration: 0
          }
          trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
            execution_job_id: test_execution_job_id,
            evaluate_on_id: task.id,
            subflow_node_id: subflow_node.id,
            current_iteration: 0
          }
          task.instance_variable_set(:@subflow_node_id, subflow_node.id)
          allow(BaseRedis).to receive(:get_key).with(trigger_key).and_return(trigger_data.to_json)

          flow_root = main_workflow.events.first
          context_manager = Workflow::ContextManagers::Base.new(
            flow_root: flow_root,
            workflow: main_workflow,
            evaluate_on: task
          )
          allow(Workflow::ContextManagers::Base).to receive(:new).and_return(context_manager)

          execution_id = "#{subflow_node.wf_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}"

          context_manager.add_action_performed({
            name: :subflow_executed,
            subflow_execution_id: execution_id,
            subflow_node: subflow_node.wf_node
          })

          context_manager.add_action_performed({
            name: :email_sent,
            email_subject: 'Subflow Notification',
            recipients: ['admin@company.com']
          })

          subflow_changes = {
            execution_id => {
              rule: {
                id: subflow.id,
                name: subflow.name,
                properties: {
                  subflow_info: {
                    workflow_id: subflow.id,
                    workflow_name: subflow.name,
                    execution_id: execution_id
                  }
                },
                changes: {
                  status: { from: 'open', to: 'in_progress' },
                  assignee: { from: nil, to: 'john.doe' }
                }
              }
            }
          }
          task.instance_variable_set(:@has_subflow_changes, true)
          task.instance_variable_set(:@subflow_system_changes, subflow_changes)
          result = util_instance.safe_send(:build_activites_and_return, task, test_execution_job_id)

          subflow_activities = task.taskable_system_changes.first[:rule][:subflow_changes]
          expect(subflow_activities.length).to be >= 1

          expect(subflow_activities.any? { |change| change.dig(:changes, :status) }).to be true
          expect(subflow_activities.any? { |change| change.dig(:changes, :assignee) }).to be true

          expect(result).to eq(task)
        end
      end
    end

    describe '#resume_parent_workflow - Parent Resumption Logic' do
      let(:subflow_node) { main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id } }

      context 'when parent trigger event context is missing' do
        it 'should raise ParentTriggerEventContextNotPresent exception' do
          ticket.instance_variable_set(:@parent_trigger_event_context, nil)

          expect { util_instance.safe_send(:resume_parent_workflow, ticket, performer) }
            .to raise_error(Workflow::Exceptions::Subflow::ParentTriggerEventContextNotPresent)
        end
      end

      context 'when parent trigger event context exists' do
        before do
          parent_context = {
            'event_id' => main_workflow.events.first.id,
            'current_node' => subflow_node.wf_node,
            'flow_root_class' => main_workflow.events.first.class.name,
            'current_iteration' => 0
          }
          ticket.instance_variable_set(:@parent_trigger_event_context, parent_context)
        end

        it 'should create WorkflowPassThroughService for parent and execute' do
          service_double = double('WorkflowPassThroughService')
          expect(Workflow::WorkflowPassThroughService).to receive(:new).with(
            flow_root: main_workflow.events.first,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: performer
          ).and_return(service_double)
          expect(service_double).to receive(:execute)

          util_instance.safe_send(:resume_parent_workflow, ticket, performer)

          expect(ticket.instance_variable_get(:@parent_trigger_event_context)).to be_nil
        end

        it 'should update subflow execution id when has_subflow_changes is true' do
          ticket.instance_variable_set(:@has_subflow_changes, true)

          subflow_changes = {
            'test_execution_id' => {
              rule: { changes: { test_change: 'value' } }
            }
          }
          ticket.instance_variable_set(:@subflow_system_changes, subflow_changes)

          service_double = double('WorkflowPassThroughService')
          allow(Workflow::WorkflowPassThroughService).to receive(:new).and_return(service_double)
          allow(service_double).to receive(:execute)

          context_manager = Workflow::ContextManagers::Base.new(
            flow_root: main_workflow.events.first,
            workflow: main_workflow,
            evaluate_on: ticket
          )
          allow(service_double).to receive(:context_manager).and_return(context_manager)

          util_instance.safe_send(:resume_parent_workflow, ticket, performer)

          expect(ticket.instance_variable_get(:@current_subflow_execution_id)).to be_present
        end

        it 'should ensure parent trigger event context is cleared even if exception occurs' do
          service_double = double('WorkflowPassThroughService')
          allow(Workflow::WorkflowPassThroughService).to receive(:new).and_return(service_double)
          allow(service_double).to receive(:execute).and_raise(StandardError.new('Test error'))

          expect { util_instance.safe_send(:resume_parent_workflow, ticket, performer) }
            .to raise_error(StandardError, 'Test error')

          expect(ticket.instance_variable_get(:@parent_trigger_event_context)).to be_nil
        end
      end
    end

    describe '#get_trigger_details - Redis Data Retrieval' do
      let(:subflow_node) { main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id } }

      before do
        ticket.instance_variable_set(:@subflow_node_id, subflow_node.id)
      end

      it 'should retrieve trigger event data from Redis and return flow_root and current_node' do
        trigger_data = {
          'event_id' => main_workflow.events.first.id,
          'current_node' => subflow_node.wf_node,
          'flow_root_class' => main_workflow.events.first.class.name,
          'current_iteration' => 0,
          'total_iteration' => 0
        }

        expected_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
          execution_job_id: test_execution_job_id,
          evaluate_on_id: ticket.id,
          subflow_node_id: subflow_node.id,
          current_iteration: 0
        }

        expect(BaseRedis).to receive(:get_key).with(expected_key).and_return(trigger_data.to_json)

        flow_root, current_node = util_instance.safe_send(:get_trigger_details, test_execution_job_id, ticket)

        expect(flow_root).to eq(main_workflow.events.first)
        expect(current_node).to eq(subflow_node.wf_node)
      end
    end

    describe '#get_execution_job_id - Job Tracker Integration' do
      it 'should create ExecutionJobTracker and load job ID' do
        tracker_double = double('ExecutionJobTracker')
        args = { tracker_method: :post_callback_trigger }

        expect(Workflow::ExecutionJobTracker).to receive(:new).with(ticket, subflow.id, args).and_return(tracker_double)
        expect(tracker_double).to receive(:load_job_id).and_return(test_execution_job_id)

        result = util_instance.safe_send(:get_execution_job_id, ticket, subflow.id, args)
        expect(result).to eq(test_execution_job_id)
      end
    end

    describe 'Full Callback Flow Integration' do
      let(:subflow_node) { main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id } }
      let(:flow_root) { subflow.subflow_defs.first }

      before do
        ticket.instance_variable_set(:@subflow_node_id, subflow_node.id)
        ticket.instance_variable_set(:@has_subflow_changes, true)

        tracker_double = double('ExecutionJobTracker')
        allow(Workflow::ExecutionJobTracker).to receive(:new).and_return(tracker_double)
        allow(tracker_double).to receive(:load_job_id).and_return(test_execution_job_id)

        trigger_data = {
          'event_id' => main_workflow.events.first.id,
          'current_node' => subflow_node.wf_node,
          'flow_root_class' => main_workflow.events.first.class.name,
          'current_iteration' => 0,
          'total_iteration' => 0
        }
        trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
          execution_job_id: test_execution_job_id,
          evaluate_on_id: ticket.id,
          subflow_node_id: subflow_node.id,
          current_iteration: 0
        }
        allow(BaseRedis).to receive(:get_key).with(trigger_key).and_return(trigger_data.to_json)
      end

      it 'should handle complete flow: hidden event -> real activity construction -> actual business logic validation' do
        subflow_execution_id = "#{subflow_node.wf_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}"

        subflow_changes = {
          subflow_execution_id => {
            rule: {
              id: subflow.id,
              name: subflow.name,
              workspace_id: subflow.workspace_id,
              properties: {
                current_event_name: 'Ticket Status Change',
                subflow_info: {
                  workflow_id: subflow.id,
                  workflow_name: subflow.name,
                  workspace_id: subflow.workspace_id,
                  execution_id: subflow_execution_id
                }
              },
              changes: {
                impact: { from: 'low', to: 'high' },
                priority: { from: 'low', to: 'medium' },
                status: { from: 'open', to: 'in_progress' },
                assignee: { from: nil, to: 'john.doe@company.com' }
              }
            }
          }
        }
        ticket.instance_variable_set(:@subflow_system_changes, subflow_changes)

        sf_context_manager = double('SubflowContextManager')
        allow(sf_context_manager).to receive(:instance_variable_get).with(:@next_event).and_return(nil)

        manager_double = double('SubflowPassThroughManager')
        allow(Workflow::SubflowPassThroughManager).to receive(:new).and_return(manager_double)
        allow(manager_double).to receive(:execute).and_return([true, ticket])
        allow(manager_double).to receive(:sf_context_manager).and_return(sf_context_manager)

        result = util_instance.resume_workflow_after_callback(flow_root, ticket, performer, subflow)

        central_changes = ticket.instance_variable_get(:@central_changes)
        expect(central_changes).to be_present
        expect(central_changes[:system_changes]).to be_present
        expect(central_changes[:system_changes]).to be_an(Array)

        subflow_activity = central_changes[:system_changes].find do |change|
          change.is_a?(Hash) && change.key?(:subflow_changes)
        end

        expect(subflow_activity).to be_present, 'Expected to find a subflow activity in system_changes'
        expect(subflow_activity[:subflow_changes]).to be_present
        expect(subflow_activity[:subflow_changes]).to be_an(Array)

        subflow_change = subflow_activity[:subflow_changes].first
        expect(subflow_change[:execution_id]).to be_present
        expect(subflow_change[:execution_id]).to match(/#{subflow_node.wf_node}_\d+_\w+/)
        expect(subflow_change[:changes]).to be_present
        expect(subflow_change[:changes]).to include(:impact, :priority, :status, :assignee)

        changes = subflow_change[:changes]
        expect(changes[:impact]).to eq({ from: 'low', to: 'high' })
        expect(changes[:priority]).to eq({ from: 'low', to: 'medium' })
        expect(changes[:status]).to eq({ from: 'open', to: 'in_progress' })
        expect(changes[:assignee]).to eq({ from: nil, to: 'john.doe@company.com' })

        expect(ticket.instance_variable_get(:@subflow_system_changes)).to be_nil
        expect(ticket.instance_variable_get(:@has_subflow_changes)).to be_nil
        expect(result).to eq(ticket)
      end

      it 'should handle multiple nested subflow executions with complex activity merging' do
        execution_id = "#{subflow_node.wf_node}_#{Time.current.to_i}_#{SecureRandom.hex(4)}"

        subflow_changes = {
          nil => {
            rule: {
              id: subflow.id,
              name: subflow.name,
              properties: {
                subflow_info: {
                  workflow_id: subflow.id,
                  workflow_name: subflow.name,
                  execution_id: execution_id
                }
              },
              changes: {
                status: { from: 'open', to: 'assigned' },
                category: { from: 'general', to: 'technical' },
                approval_status: { from: 'pending', to: 'approved' },
                approver: { from: nil, to: 'manager@company.com' },
                assignee: { from: nil, to: 'specialist@company.com' },
                due_date: { from: nil, to: '2024-02-01' }
              }
            }
          }
        }
        ticket.instance_variable_set(:@subflow_system_changes, subflow_changes)

        sf_context_manager = double('SubflowContextManager')
        allow(sf_context_manager).to receive(:instance_variable_get).with(:@next_event).and_return(nil)

        manager_double = double('SubflowPassThroughManager')
        allow(Workflow::SubflowPassThroughManager).to receive(:new).and_return(manager_double)
        allow(manager_double).to receive(:execute).and_return([true, ticket])
        allow(manager_double).to receive(:sf_context_manager).and_return(sf_context_manager)

        result = util_instance.resume_workflow_after_callback(flow_root, ticket, performer, subflow)

        central_changes = ticket.instance_variable_get(:@central_changes)
        expect(central_changes[:system_changes]).to be_present

        subflow_activities = central_changes[:system_changes].select { |change| change.key?(:subflow_changes) }
        expect(subflow_activities).to be_present

        all_subflow_changes = subflow_activities.flat_map { |activity| activity[:subflow_changes] }
        execution_ids = all_subflow_changes.filter_map { |change| change[:execution_id] }

        expect(execution_ids).to be_present
        expect(execution_ids.first).to match(/#{subflow_node.wf_node}_\d+_\w+/)

        all_changes = all_subflow_changes.flat_map { |change| change[:changes]&.keys || [] }
        expect(all_changes).to include(:status, :category, :approval_status, :approver, :assignee, :due_date)

        main_changes = all_subflow_changes.first
        expect(main_changes).to be_present
        expect(main_changes[:changes][:status]).to eq({ from: 'open', to: 'assigned' })
        expect(main_changes[:changes][:approval_status]).to eq({ from: 'pending', to: 'approved' })
        expect(main_changes[:changes][:assignee]).to eq({ from: nil, to: 'specialist@company.com' })

        expect(result).to eq(ticket)
      end
    end

    describe 'Subflow Context Manager Edge Cases' do
      let(:change) { create_change }
      let(:execution_job_id) { SecureRandom.uuid }

      it 'should test load_execution_context for invisible events' do
        # Create a main workflow to provide the parent context
        main_workflow = create_test_workflow
        parent_event = main_workflow.events.first

        # Set up the Redis trigger event data that SubflowContextManager expects
        trigger_data = {
          event_id: parent_event.id,
          current_node: 90001,
          flow_root_class: parent_event.class.name,
          current_iteration: 0,
          total_iteration: 0
        }
        trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
          execution_job_id: execution_job_id,
          evaluate_on_id: ticket.id,
          subflow_node_id: 90001,
          current_iteration: 0
        }
        BaseRedis.set_key(trigger_key, trigger_data.to_json)

        # Set the subflow_node_id on the evaluate_on object
        ticket.instance_variable_set(:@subflow_node_id, 90001)

        # Create invisible subflow
        subflow_def = subflow.subflow_defs.first
        allow(subflow_def).to receive(:invisible?).and_return(true)

        subflow_context_manager = Workflow::ContextManagers::SubflowContextManager.new(
          flow_root: subflow_def,
          workflow: subflow,
          evaluate_on: ticket,
          execution_job_id: execution_job_id
        )

        expect(subflow_context_manager).to receive(:load_context_data).with(ticket, subflow.id)
        subflow_context_manager.send(:load_execution_context)

        # Clean up Redis data
        BaseRedis.remove_key(trigger_key)
      end

      it 'should test handle_next_event_context for invisible next events' do
        # Create a main workflow to provide the parent context
        main_workflow = create_test_workflow
        parent_event = main_workflow.events.first

        # Set up the Redis trigger event data that SubflowContextManager expects
        trigger_data = {
          event_id: parent_event.id,
          current_node: 90001,
          flow_root_class: parent_event.class.name,
          current_iteration: 0,
          total_iteration: 0
        }
        trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
          execution_job_id: execution_job_id,
          evaluate_on_id: ticket.id,
          subflow_node_id: 90001,
          current_iteration: 0
        }
        BaseRedis.set_key(trigger_key, trigger_data.to_json)

        # Set the subflow_node_id on the evaluate_on object
        ticket.instance_variable_set(:@subflow_node_id, 90001)

        subflow_def = subflow.subflow_defs.first
        subflow_context_manager = Workflow::ContextManagers::SubflowContextManager.new(
          flow_root: subflow_def,
          workflow: subflow,
          evaluate_on: ticket,
          execution_job_id: execution_job_id
        )

        # Create an invisible next event
        invisible_event = double('invisible_event')
        allow(invisible_event).to receive(:invisible?).and_return(true)
        subflow_context_manager.instance_variable_set(:@next_event, invisible_event)

        expect(subflow_context_manager).to receive(:handle_invisible_event_context)
        subflow_context_manager.send(:handle_next_event_context)

        # Verify context variable is cleared
        expect(ticket.instance_variable_get(subflow_context_manager.send(:context_variable_name))).to eq({})

        # Clean up Redis data
        BaseRedis.remove_key(trigger_key)
      end

      it 'should test handle_default_context with wf_seamless_exe' do
        # Create a main workflow to provide the parent context
        main_workflow = create_test_workflow
        parent_event = main_workflow.events.first

        # Set up the Redis trigger event data that SubflowContextManager expects
        trigger_data = {
          event_id: parent_event.id,
          current_node: 90001,
          flow_root_class: parent_event.class.name,
          current_iteration: 0,
          total_iteration: 0
        }
        trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
          execution_job_id: execution_job_id,
          evaluate_on_id: ticket.id,
          subflow_node_id: 90001,
          current_iteration: 0
        }
        BaseRedis.set_key(trigger_key, trigger_data.to_json)

        # Set the subflow_node_id on the evaluate_on object
        ticket.instance_variable_set(:@subflow_node_id, 90001)

        subflow_def = subflow.subflow_defs.first
        subflow_context_manager = Workflow::ContextManagers::SubflowContextManager.new(
          flow_root: subflow_def,
          workflow: subflow,
          evaluate_on: ticket,
          execution_job_id: execution_job_id
        )

        # Mock the seamless exe feature
        allow(Account.current).to receive(:wf_seamless_exe?).and_return(true)
        test_wf_jid = SecureRandom.uuid
        allow(Current).to receive(:wf_jid).and_return(test_wf_jid)

        expect(BaseRedis).to receive(:remove_key).with(
          "EVC:#{test_wf_jid}:#{subflow.id}"
        )

        subflow_context_manager.send(:handle_default_context)

        # Clean up Redis data
        BaseRedis.remove_key(trigger_key)
      end

      it 'should test collect_assoc_action_changes early return when taskable not trackable' do
        # Create a main workflow to provide the parent context
        main_workflow = create_test_workflow
        parent_event = main_workflow.events.first

        task = create_task({
          taskable_type: 'Itil::Change',
          taskable_id: change.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: change.display_id
        })

        # Set up the Redis trigger event data that SubflowContextManager expects
        trigger_data = {
          event_id: parent_event.id,
          current_node: 90001,
          flow_root_class: parent_event.class.name,
          current_iteration: 0,
          total_iteration: 0
        }
        trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
          execution_job_id: execution_job_id,
          evaluate_on_id: task.id,
          subflow_node_id: 90001,
          current_iteration: 0
        }
        BaseRedis.set_key(trigger_key, trigger_data.to_json)

        # Set the subflow_node_id on the evaluate_on object
        task.instance_variable_set(:@subflow_node_id, 90001)

        # Mock taskable to not be trackable
        allow(change).to receive(:is_a?).and_return(false)
        allow(task).to receive(:taskable).and_return(change)

        subflow_context_manager = Workflow::ContextManagers::SubflowContextManager.new(
          flow_root: subflow.subflow_defs.first,
          workflow: subflow,
          evaluate_on: task,
          execution_job_id: execution_job_id
        )

        # This should return early without doing anything
        result = subflow_context_manager.send(:collect_assoc_action_changes, task, nil)
        expect(result).to be_nil

        # Clean up Redis data
        BaseRedis.remove_key(trigger_key)
      end

      it 'should test embed_changes with update_assoc_action flag' do
        # Create a main workflow to provide the parent context
        main_workflow = create_test_workflow
        parent_event = main_workflow.events.first

        task = create_task({
          taskable_type: 'Itil::Change',
          taskable_id: change.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: change.display_id
        })

        # Set up the Redis trigger event data that SubflowContextManager expects
        trigger_data = {
          event_id: parent_event.id,
          current_node: 90001,
          flow_root_class: parent_event.class.name,
          current_iteration: 0,
          total_iteration: 0
        }
        trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
          execution_job_id: execution_job_id,
          evaluate_on_id: task.id,
          subflow_node_id: 90001,
          current_iteration: 0
        }
        BaseRedis.set_key(trigger_key, trigger_data.to_json)

        # Set the subflow_node_id on the evaluate_on object
        task.instance_variable_set(:@subflow_node_id, 90001)
        task.instance_variable_set(:@current_subflow_execution_id, 'test_exec_123')

        subflow_context_manager = Workflow::ContextManagers::SubflowContextManager.new(
          flow_root: subflow.subflow_defs.first,
          workflow: subflow,
          evaluate_on: task,
          execution_job_id: execution_job_id
        )

        test_changes = {
          rule: { changes: { field: 'value' } }
        }

        # Call with update_assoc_action = true
        subflow_context_manager.send(:embed_changes, test_changes, true)

        subflow_changes = task.instance_variable_get(:@subflow_system_changes)
        expect(subflow_changes).to be_present
        expect(subflow_changes[:subflow_assoc_actions]).to be_truthy

        # Clean up Redis data
        BaseRedis.remove_key(trigger_key)
      end

      it 'should test collect_task_changes flow for ItTask assoc_actions' do
        # Create a main workflow to provide the parent context
        main_workflow = create_test_workflow
        parent_event = main_workflow.events.first

        task = create_task({
          taskable_type: 'Itil::Change',
          taskable_id: change.id,
          status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
          taskable_display_id: change.display_id
        })

        # Set up the Redis trigger event data that SubflowContextManager expects
        trigger_data = {
          event_id: parent_event.id,
          current_node: 90001,
          flow_root_class: parent_event.class.name,
          current_iteration: 0,
          total_iteration: 0
        }
        trigger_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
          execution_job_id: execution_job_id,
          evaluate_on_id: task.id,
          subflow_node_id: 90001,
          current_iteration: 0
        }
        BaseRedis.set_key(trigger_key, trigger_data.to_json)

        # Set the subflow_node_id on the evaluate_on object
        task.instance_variable_set(:@subflow_node_id, 90001)

        allow(task).to receive(:title).and_return('Test Task')
        allow(task).to receive(:human_display_id).and_return('T-123')
        allow(task).to receive(:workflow_owner).and_return(14)
        task.instance_variable_set(:@current_subflow_execution_id, 'test_exec_456')

        subflow_context_manager = Workflow::ContextManagers::SubflowContextManager.new(
          flow_root: subflow.subflow_defs.first,
          workflow: subflow,
          evaluate_on: task,
          execution_job_id: execution_job_id
        )

        # Add task actions
        subflow_context_manager.add_action_performed({ name: :task_action })
        subflow_context_manager.add_action_change('task_changes', { field: 'value' })

        # Add assoc actions
        subflow_context_manager.assoc_actions_performed = [{ name: :assoc_action }]

        expect(subflow_context_manager).to receive(:collect_assoc_action_changes).with(task, anything)
        subflow_context_manager.send(:collect_task_changes, task)

        # Clean up Redis data
        BaseRedis.remove_key(trigger_key)
      end
    end

    # =============================================================================
    # ADDITIONAL SUBFLOW PASS THROUGH MANAGER TESTS FOR PR #33162
    # =============================================================================

    describe 'FS Object Processing and Validation' do
      let(:subflow_node) { main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id } }

      before do
        ticket.instance_variable_set(:@subflow_node_id, 1223)
        allow(Current).to receive(:wf_jid).and_return(test_wf_jid)
        allow(BaseRedis).to receive(:get_key).and_call_original
        allow(BaseRedis).to receive(:set_key).and_call_original
        allow(BaseRedis).to receive(:remove_key).and_call_original
      end

      describe '#process_fs_object' do
        it 'should process FS object and evaluate conditions' do
          fs_object = {
            'type' => 'agents',
            'condition' => 'is',
            'value' => 'active'
          }

          subflow_def = subflow.subflow_defs.first
          allow(subflow_def).to receive(:input_data).and_return([{ key: 'fs_input', type: 6, value: fs_object }])

          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          allow(manager).to receive(:evaluate_fs_object).and_return([{ id: 1, name: 'Agent 1' }])
          allow(manager).to receive(:validate_evaluator_data).and_return(true)

          input_or_output = { key: 'fs_input', value: fs_object }
          data_hash = {}
          manager.send(:process_fs_object, input_or_output, data_hash, subflow_def, :input)
          expect(data_hash['fs_input']).to eq([{ id: 1, name: 'Agent 1' }])
        end

        it 'should handle FS object with filter conditions' do
          fs_object = {
            'type' => 'requesters',
            'condition' => 'contains',
            'value' => 'john',
            'filter_condition' => 'email'
          }

          subflow_def = subflow.subflow_defs.first
          allow(subflow_def).to receive(:input_data).and_return([{ key: 'fs_input', type: 6, value: fs_object }])

          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          allow(manager).to receive(:evaluate_fs_object).and_return([{ id: 1, name: 'John Doe' }])
          allow(manager).to receive(:validate_evaluator_data).and_return(true)

          input_or_output = { key: 'fs_input', value: fs_object }
          data_hash = {}
          manager.send(:process_fs_object, input_or_output, data_hash, subflow_def, :input)
          expect(data_hash['fs_input']).to eq([{ id: 1, name: 'John Doe' }])
        end

        it 'should handle FS object with sort order' do
          fs_object = {
            'type' => 'custom_objects',
            'condition' => 'is',
            'value' => 'active',
            'sort_order' => 'name_asc'
          }

          subflow_def = subflow.subflow_defs.first
          allow(subflow_def).to receive(:input_data).and_return([{ key: 'fs_input', type: 6, value: fs_object }])

          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          allow(manager).to receive(:evaluate_fs_object).and_return([{ id: 1, name: 'Custom Object 1' }])
          allow(manager).to receive(:validate_evaluator_data).and_return(true)

          input_or_output = { key: 'fs_input', value: fs_object }
          data_hash = {}
          manager.send(:process_fs_object, input_or_output, data_hash, subflow_def, :input)
          expect(data_hash['fs_input']).to eq([{ id: 1, name: 'Custom Object 1' }])
        end
      end

      describe '#evaluate_fs_object' do
        it 'should evaluate FS object using NodeEvaluatorOrchestrator' do
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          # Stub taskable for non-task evaluations - tickets are taskable entities themselves
          allow(ticket).to receive(:taskable).and_return(ticket)
          allow(ticket).to receive(:is_a?).with(Itil::ItTask).and_return(false)
          allow(manager).to receive(:build_filter_condition).and_return({})
          allow(manager).to receive(:build_sort_order).and_return({})
          allow(manager).to receive(:build_projection_strategy).and_return(:agent_basic)

          orchestrator_double = double('NodeEvaluatorOrchestrator')
          allow(Va::Evaluators::NodeEvaluatorOrchestrator).to receive(:new).and_return(orchestrator_double)
          allow(orchestrator_double).to receive(:evaluate).and_return([{ id: 1, name: 'Agent 1' }])

          value = {
            evaluate_type: 'agents',
            condition: 'is',
            value: 'active',
            evaluate_on: [1, 2, 3]
          }
          result = manager.send(:evaluate_fs_object, value)
          expect(result).to be_a(Hash)
          expect(result).to have_key(:id)
        end
      end

      describe '#build_filter_condition' do
        it 'should build filter condition from input values' do
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          input_values = { 'field' => 'email', 'condition' => 'contains', 'value' => 'test' }
          result = manager.send(:build_filter_condition, input_values)
          expect(result).to be_a(Hash)
          expect(result['field']).to eq('email')
        end
      end

      describe '#build_sort_order' do
        it 'should build sort order hash' do
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          value = { sort_by: 'name', order_by: 'asc' }
          result = manager.send(:build_sort_order, value)
          expect(result).to be_a(Hash)
          expect(result[:sort_by]).to eq('name')
          expect(result[:order_by]).to eq('asc')
        end
      end

      describe '#validate_evaluator_data' do
        it 'should validate data returned by evaluators' do
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          valid_data = { id: 1, name: 'Test' }
          key = 'test_key'
          label = 'test_label'
          value = { evaluate_type: 'test_type' }
          source = :input
          subflow_def = subflow.subflow_defs.first
          result = manager.send(:validate_evaluator_data, valid_data, key, label, value, source, subflow_def)
          expect(result).to be_nil
        end

        it 'should handle invalid evaluator data' do
          allow(BaseRedis).to receive(:get_key).and_return('{"test": "data", "flow_root_class": "Workflow::WorkflowEvent"}')
          allow(Workflow::WorkflowEvent).to receive(:find_by).and_return(subflow_node.event)

          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          invalid_data = []
          key = 'test_key'
          label = 'test_label'
          value = { evaluate_type: 'test_type' }
          source = :input
          subflow_def = subflow.subflow_defs.first
          expect do
            manager.send(:validate_evaluator_data, invalid_data, key, label, value, source, subflow_def)
          end.to raise_error(Workflow::Exceptions::Subflow::SubflowDataMismatch)
        end
      end

      describe '#validate_invalid_fs_object_field_type' do
        it 'should validate FS object field types' do
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          fs_object_item = {
            key: 'test_key',
            fs_object: { name: 'agents' },
            value: { evaluate_type: 'agents' }
          }
          subflow_def = subflow.subflow_defs.first
          result = manager.send(:validate_invalid_fs_object_field_type, fs_object_item, subflow_def, :input)
          expect(result).to be_nil
        end

        it 'should detect invalid FS object field types' do
          allow(BaseRedis).to receive(:get_key).and_return('{"test": "data", "flow_root_class": "Workflow::WorkflowEvent"}')
          allow(Workflow::WorkflowEvent).to receive(:find_by).and_return(subflow_node.event)

          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          fs_object_item = {
            key: 'test_key',
            fs_object: { name: 'agents' },
            value: { evaluate_type: 'requesters' }
          }
          subflow_def = subflow.subflow_defs.first
          expect do
            manager.send(:validate_invalid_fs_object_field_type, fs_object_item, subflow_def, :input)
          end.to raise_error(Workflow::Exceptions::Subflow::SubflowDataMismatch)
        end
      end

      describe '#validate_fs_object_type_match' do
        it 'should check if expected and actual FS object types match' do
          subflow_def = subflow.subflow_defs.first
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          expected_type = 'agents'
          actual_type = 'agents'
          result = manager.send(:validate_fs_object_type_match, 'test_key', nil, expected_type, actual_type, subflow_def, 'test_source')
          expect(result).to be_nil
        end

        it 'should detect FS object type mismatches' do
          allow(BaseRedis).to receive(:get_key).and_return('{"test": "data", "flow_root_class": "Workflow::WorkflowEvent"}')
          allow(Workflow::WorkflowEvent).to receive(:find_by).and_return(subflow_node.event)

          subflow_def = subflow.subflow_defs.first
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          expected_type = 'agents'
          actual_type = 'requesters'
          expect do
            manager.send(:validate_fs_object_type_match, 'test_key', nil, expected_type, actual_type, subflow_def, 'test_source')
          end.to raise_error(Workflow::Exceptions::Subflow::SubflowDataMismatch)
        end
      end

      describe '#validate_custom_object_id_match' do
        it 'should validate custom object IDs for FS objects' do
          subflow_def = subflow.subflow_defs.first
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          fs_object_item = {
            key: 'test_key',
            fs_object: { value: 123, name: 'test_object' },
            value: { evaluate_on: 123, evaluate_type: 'test_object' }
          }
          result = manager.send(:validate_custom_object_id_match, 'test_key', nil, fs_object_item, subflow_def, 'test_source')
          expect(result).to be_nil
        end

        it 'should detect custom object ID mismatches' do
          allow(BaseRedis).to receive(:get_key).and_return('{"test": "data", "flow_root_class": "Workflow::WorkflowEvent"}')
          allow(Workflow::WorkflowEvent).to receive(:find_by).and_return(subflow_node.event)

          subflow_def = subflow.subflow_defs.first
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          fs_object_item = {
            key: 'test_key',
            fs_object: { value: 123, name: 'test_object' },
            value: { evaluate_on: 456, evaluate_type: 'test_object' }
          }
          expect do
            manager.send(:validate_custom_object_id_match, 'test_key', nil, fs_object_item, subflow_def, 'test_source')
          end.to raise_error(Workflow::Exceptions::Subflow::SubflowDataMismatch)
        end
      end

      describe '#raise_fs_object_mismatch_exception' do
        it 'should raise specific FS object mismatch exceptions' do
          allow(BaseRedis).to receive(:get_key).and_return('{"test": "data", "flow_root_class": "Workflow::WorkflowEvent"}')
          allow(Workflow::WorkflowEvent).to receive(:find_by).and_return(subflow_node.event)

          subflow_def = subflow.subflow_defs.first
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          expect do
            manager.send(:raise_fs_object_mismatch_exception,
              key: 'agents',
              expected: 'requesters',
              actual: 'type_mismatch',
              subflow_def: subflow_def,
              source: 'test'
            )
          end.to raise_error(Workflow::Exceptions::Subflow::SubflowDataMismatch)
        end
      end

      describe '#fs_object?' do
        it 'should check if an item is an FS object' do
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          fs_object = { type: 6, condition: 'is', value: 'active' }
          result = manager.send(:fs_object?, fs_object)
          expect(result).to be true
        end

        it 'should return false for non-FS objects' do
          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          non_fs_object = { type: 1, condition: 'is', value: 'test' }
          result = manager.send(:fs_object?, non_fs_object)
          expect(result).to be false
        end
      end

      describe '#resolve_and_validate_data' do
        it 'should resolve and validate data including FS objects' do
          subflow_def = subflow.subflow_defs.first
          allow(subflow_def).to receive(:input_data).and_return([{ key: 'test_input', type: 1, value: 'test_value' }])

          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          allow(manager).to receive(:resolve_placeholders).and_return('resolved_value')
          allow(manager).to receive(:parse_resolved_value).and_return('parsed_value')
          allow(manager).to receive(:value_matches_type?).and_return(true)

          result = manager.send(:resolve_and_validate_data, [{ key: 'test_input', type: 1, value: 'test_value' }], subflow_def, :input, :@workflow_meta)
          expect(result).to be_a(Hash)
        end

        it 'should handle FS object resolution and validation' do
          fs_object = { 'type' => 'agents', 'condition' => 'is', 'value' => 'active' }

          subflow_def = subflow.subflow_defs.first
          allow(subflow_def).to receive(:input_data).and_return([{ key: 'fs_input', type: 6, value: fs_object }])

          manager = Workflow::SubflowPassThroughManager.new(
            flow_root: subflow_node.event,
            workflow: main_workflow,
            evaluate_on: ticket,
            doer: @performer,
            execution_job_id: test_execution_job_id,
            current_node: subflow_node.wf_node
          )

          allow(manager).to receive(:process_fs_object)

          result = manager.send(:resolve_and_validate_data, [{ key: 'fs_input', type: 6, value: fs_object }], subflow_def, :input, :@workflow_meta)
          expect(result).to be_a(Hash)
        end
      end
    end
  end

  # =============================================================================
  # APPROVAL CALLBACK EXECUTOR TESTING
  # =============================================================================

  describe 'Workflow::Callback::Executor::ApprovalCallbackExecutor' do
    let(:main_workflow) { create_test_workflow }
    let(:subflow) { create_test_subflow }
    let(:ticket) { create_ticket }
    let(:test_execution_job_id) { SecureRandom.uuid }
    let(:test_wf_jid) { SecureRandom.uuid }
    let(:performer) { @performer }
    let(:executor) do
      Workflow::Callback::Executor::ApprovalCallbackExecutor.new(
        entity_type: 'Helpdesk::Ticket',
        entity_id: ticket.id,
        workflow_id: main_workflow.id,
        observer_doer_id: performer.id,
        subflow_node_id: nil,
        wf_jid: test_wf_jid,
        account_id: @account.id,
        linear_resumption: true,
        wf_event_trigger_ids: [main_workflow.id]
      )
    end

    before do
      # Ensure account and user context is set before workflows are created
      @account.make_current
      ActsAsTenant.current_tenant = @account
      @performer.make_current

      configure_subflow_node(main_workflow.events.first, subflow)

      @subflow_node = main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id }

      executor.evaluate_on.instance_variable_set(:@subflow_node_id, @subflow_node.id)
      executor.evaluate_on.instance_variable_set(:@workflow_id, main_workflow.id)

      allow(Va::Util).to receive(:execute_untriggred_workflows).and_return(ticket)
      allow(Va::Util).to receive(:resume_parent_workflow).and_return(ticket)

      allow(Current).to receive(:wf_jid).and_return(test_wf_jid)
      allow(Current).to receive(:wf_event_trigger_ids).and_return([main_workflow.id])
    end

    after do
      # Clean up workflows created in this test
      main_workflow.destroy if main_workflow.present? && main_workflow.persisted?
      subflow.destroy if subflow.present? && subflow.persisted?
    end

    describe '#execute_cascade_workflows' do
      it 'should call resume_linear_flow when linear_resumption is true' do
        executor.instance_variable_set(:@args, executor.args.merge(subflow_node_id: @subflow_node.id))
        executor.evaluate_on.instance_variable_set(:@subflow_node_id, @subflow_node.id)

        allow(Account.current).to receive(:er_subflows?).and_return(true)
        allow(executor.workflow).to receive(:subflow?).and_return(true)

        allow(executor).to receive(:log_infos)
        allow(executor).to receive(:get_exec_job_id).and_return(test_execution_job_id)
        allow(executor).to receive(:get_trigger_event_data_key).and_return('test_key')
        allow(executor).to receive(:resolve_workflow_id).and_return(main_workflow.id)
        trigger_data = { event_id: main_workflow.events.first.id, current_node: @subflow_node.wf_node }.to_json
        allow(BaseRedis).to receive(:get_key).and_return(trigger_data)
        allow(executor).to receive(:resume_parent_workflow).and_return(ticket)
        allow(executor).to receive(:resume_cascade_flow)

        expect(executor).to receive(:resume_linear_flow).and_call_original
        expect(executor).to receive(:construct_approval_meta).with(ticket, true, 'APPROVAL_CALLBACK_EXECUTOR')
        expect(executor).to receive(:save_evaluate_on).with(ticket)

        executor.send(:execute_cascade_workflows)
      end

      it 'should not call resume_linear_flow when linear_resumption is false' do
        executor.instance_variable_set(:@args, executor.args.merge(linear_resumption: false))

        expect(executor).not_to receive(:resume_linear_flow)
        allow(executor).to receive(:resolve_workflow_id).and_return(main_workflow.id)
        allow(executor).to receive(:load_event_context).and_return({})

        expect(executor).to receive(:resume_cascade_flow).and_call_original
        expect(executor).to receive(:construct_approval_meta).with(ticket, true, 'APPROVAL_CALLBACK_EXECUTOR')
        expect(executor).to receive(:save_evaluate_on).with(ticket)

        executor.send(:execute_cascade_workflows)
      end

      it 'should handle other exceptions and notify NewRelic' do
        executor.instance_variable_set(:@args, executor.args.merge(subflow_node_id: @subflow_node.id))
        executor.evaluate_on.instance_variable_set(:@subflow_node_id, @subflow_node.id)

        test_error = StandardError.new('Test error')
        allow(executor).to receive(:resume_linear_flow).and_raise(test_error)

        expect(NewRelic::Agent).to receive(:notice_error).with(test_error)
        expect { executor.send(:execute_cascade_workflows) }.to raise_error(StandardError, 'Test error')
      end
    end

    describe '#resume_linear_flow' do
      it 'should return early when er_subflows is disabled' do
        allow(Account.current).to receive(:er_subflows?).and_return(false)

        expect(executor).not_to receive(:log_infos)
        expect(executor).not_to receive(:get_execution_job_id)

        executor.send(:resume_linear_flow)
      end

      it 'should return early when workflow is not a subflow' do
        allow(Account.current).to receive(:er_subflows?).and_return(true)
        allow(executor.workflow).to receive(:subflow?).and_return(false)

        expect(executor).not_to receive(:log_infos)
        expect(executor).not_to receive(:get_execution_job_id)

        executor.send(:resume_linear_flow)
      end

      it 'should execute linear flow when both conditions are met' do
        allow(Account.current).to receive(:er_subflows?).and_return(true)
        allow(executor.workflow).to receive(:subflow?).and_return(true)

        tracker_double = double('ExecutionJobTracker')
        allow(Workflow::ExecutionJobTracker).to receive(:new).and_return(tracker_double)
        allow(tracker_double).to receive(:load_job_id).and_return(test_execution_job_id)
        allow(executor).to receive(:resolve_workflow_id).and_return(main_workflow.id)

        allow(executor).to receive(:resume_parent_workflow).and_return(executor.instance_variable_get(:@evaluate_on))

        trigger_data = { event_id: main_workflow.events.first.id, current_node: @subflow_node.wf_node }.to_json
        allow(BaseRedis).to receive(:get_key).and_return(trigger_data)

        expect(executor).to receive(:log_infos).with(
          "resuming linear flow for workflow: #{main_workflow.id}",
          %w[APPROVAL_CALLBACK RESUMING_LINEAR_FLOW]
        )

        expect(executor).to receive(:get_exec_job_id).and_return(test_execution_job_id)

        expect(executor).to receive(:get_trigger_event_data_key).with(test_execution_job_id)

        expect(BaseRedis).to receive(:get_key)

        expect(executor).to receive(:log_infos).with(
          "parent_workflow_event: {\"event_id\" => #{main_workflow.events.first.id}, \"current_node\" => #{@subflow_node.wf_node}}",
          %w[APPROVAL_CALLBACK RESUMING_LINEAR_FLOW]
        )

        executor.send(:resume_linear_flow)

        expect(executor).to have_received(:resume_parent_workflow).with(ticket, performer)
        expect(executor.instance_variable_get(:@evaluate_on).instance_variable_get(:@parent_trigger_event_context)).to eq({
          'event_id' => main_workflow.events.first.id,
          'current_node' => @subflow_node.wf_node
        })
      end

      it 'should raise ParentTriggerEventContextNotPresent when trigger event data is blank' do
        allow(Account.current).to receive(:er_subflows?).and_return(true)
        allow(executor.workflow).to receive(:subflow?).and_return(true)
        allow(executor).to receive(:get_exec_job_id).and_return(test_execution_job_id)
        allow(executor).to receive(:get_trigger_event_data_key).and_return('test_key')
        allow(BaseRedis).to receive(:get_key).and_return(nil)

        expect { executor.send(:resume_linear_flow) }.to raise_error(
          Workflow::Exceptions::Subflow::ParentTriggerEventContextNotPresent,
          "execution_job_id: #{test_execution_job_id}, jid: #{test_wf_jid}"
        )
      end
    end

    describe '#resume_cascade_flow' do
      it 'should return early when ticket is blocked' do
        allow(executor.evaluate_on).to receive(:blocked?).and_return(true)

        expect(executor).not_to receive(:log_infos)
        expect(executor).not_to receive(:resolve_workflow_id)

        executor.send(:resume_cascade_flow)
      end

      it 'should process cascade flow when ticket is not blocked' do
        allow(ticket).to receive(:blocked?).and_return(false)
        allow(executor).to receive(:resolve_workflow_id).and_return(main_workflow.id)
        allow(executor).to receive(:load_event_context).and_return({
          'matched_workflows' => [1, 2, 3],
          'current_events' => { 'event1' => 'value1' }
        })

        expect(executor).to receive(:log_infos).with(
          "resuming cascade flow for workflow: #{main_workflow.id}",
          %w[APPROVAL_CALLBACK RESUMING_CASCADE_FLOW]
        )

        expect(executor).to receive(:resolve_workflow_id).with(main_workflow.id, ticket)

        expect(executor).to receive(:load_event_context).with(main_workflow.id)

        expect(executor).to receive(:log_infos).with(
          'matched_workflows: [1, 2, 3]',
          %w[APPROVAL_CALLBACK WORKFLOWS_YET_TO_BE_PROCESSED]
        )

        expect(executor).to receive(:execute_untriggred_workflows).with(
          { 'matched_workflows' => [1, 2, 3], 'current_events' => { 'event1' => 'value1' } }, ticket, false
        ).and_return(ticket)

        executor.send(:resume_cascade_flow)

        expect(executor.evaluate_on).to eq(ticket)
      end

      it 'should return early when current_wf_data is blank' do
        allow(ticket).to receive(:blocked?).and_return(false)
        allow(executor).to receive(:resolve_workflow_id).and_return(main_workflow.id)
        allow(executor).to receive(:load_event_context).and_return({})

        expect(executor).not_to receive(:execute_untriggred_workflows)

        executor.send(:resume_cascade_flow)
      end
    end

    describe '#get_execution_job_id' do
      it 'should raise SubflowNodeIdNotFound when subflow_node_id is nil' do
        executor.evaluate_on.instance_variable_set(:@subflow_node_id, nil)

        expect { executor.send(:get_exec_job_id) }.to raise_error(
          Workflow::Exceptions::Subflow::SubflowNodeIdNotFound,
          "workflow: #{main_workflow.id}, evaluate_on: #{executor.evaluate_on.id}, jid: #{test_wf_jid}, source: 'APPROVAL_CALLBACK'"
        )
      end

      it 'should create ExecutionJobTracker and load job id' do
        allow(executor).to receive(:resolve_workflow_id).and_return(main_workflow.id)

        tracker_double = double('ExecutionJobTracker')
        expect(Workflow::ExecutionJobTracker).to receive(:new).with(
          ticket, main_workflow.id, { tracker_method: 'resume_linear_flow' }
        ).and_return(tracker_double)
        expect(tracker_double).to receive(:load_job_id).and_return(test_execution_job_id)

        result = executor.send(:get_exec_job_id)
        expect(result).to eq(test_execution_job_id)
      end

      it 'should raise JidException when execution_job_id is nil' do
        allow(executor).to receive(:resolve_workflow_id).and_return(main_workflow.id)

        tracker_double = double('ExecutionJobTracker')
        allow(Workflow::ExecutionJobTracker).to receive(:new).and_return(tracker_double)
        allow(tracker_double).to receive(:load_job_id).and_return(nil)

        expect { executor.send(:get_exec_job_id) }.to raise_error(
          Workflow::Exceptions::Common::JidException,
          'execution_job_id is nil in approval callback executor'
        )
      end
    end

    describe '#get_trigger_event_data_key' do
      it 'should return correctly formatted Redis key' do
        executor.evaluate_on.instance_variable_set(:@subflow_node_id, @subflow_node.id)

        expected_key = Itil::RedisKeys::TRIGGER_EVENT_DATA % {
          execution_job_id: test_execution_job_id,
          evaluate_on_id: executor.evaluate_on.id,
          subflow_node_id: @subflow_node.id,
          current_iteration: 0
        }

        result = executor.send(:get_trigger_event_data_key, test_execution_job_id)
        expect(result).to eq(expected_key)
      end
    end

    describe '#set_thread_context' do
      it 'should call super and set wf_event_trigger_ids' do
        expect(Current).to receive(:wf_event_trigger_ids=).with([main_workflow.id])
        expect(executor).to receive(:log_infos).with(
          "[#{main_workflow.id}]",
          %w[APPROVAL_CALLBACK PROCESSED_WORKFLOWS]
        )

        executor.send(:set_thread_context)
      end
    end

    describe '#clear_thread_context' do
      it 'should call super and clear wf_event_trigger_ids' do
        expect(Current).to receive(:wf_event_trigger_ids=).with(nil)

        executor.send(:clear_thread_context)
      end
    end

    describe '#cascade_enabled?' do
      it 'should return true when next_node is nil' do
        executor.instance_variable_set(:@args, { next_node: nil })

        expect(executor.send(:cascade_enabled?)).to eq(true)
      end

      it 'should return result of non_blocking_approval_enabled?' do
        executor.instance_variable_set(:@args, { next_node: 123 })

        allow(executor.evaluate_on).to receive(:non_blocking_approval_enabled?).and_return(true)
        expect(executor.send(:cascade_enabled?)).to eq(true)

        allow(executor.evaluate_on).to receive(:non_blocking_approval_enabled?).and_return(false)
        expect(executor.send(:cascade_enabled?)).to eq(false)
      end
    end
  end

  # =============================================================================
  # SET GATING KEY TESTING
  # =============================================================================

  describe 'Va::Util#set_gating_key' do
    let(:main_workflow) { workflow_with_hidden_event }
    let(:subflow) { subflow_with_hidden_events }
    let(:ticket) { create_ticket }
    let(:test_wf_jid) { SecureRandom.uuid }
    let(:util_instance) { Object.new.extend(Va::Util) }

    before do
      allow(Current).to receive(:wf_jid).and_return(test_wf_jid)
      allow(BaseRedis).to receive(:set_key).and_call_original
      allow(Rails.logger).to receive(:info).and_call_original
      allow(Account.current).to receive(:parallel_approvals?).and_return(true)
      configure_subflow_node(main_workflow.events.first, subflow)
    end

    describe '#set_gating_key' do
      let(:subflow_node) { main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id } }

      it 'should set SF_EXECUTION_LOCK key for subflow' do
        ticket.instance_variable_set(:@subflow_node_id, subflow_node.id)
        expected_key = ::Itil::RedisKeys::SF_EXECUTION_LOCK % {
          account_id: Account.current.id,
          mod_type: ticket.class.name.demodulize.downcase,
          mod_id: ticket.display_id,
          wf_jid: test_wf_jid,
          event_id: subflow.events.first.id,
          subflow_node_id: subflow_node.id
        }

        expect(BaseRedis).to receive(:set_key).with(expected_key, 'LOCKED')
        expect(Rails.logger).to receive(:info).with(
          "Gating key set for account_id: #{Account.current.id} mod_id: #{ticket.display_id} wf_jid: #{test_wf_jid} event_id: #{subflow.events.first.id} key: #{expected_key}"
        )

        util_instance.safe_send(:set_gating_key, ticket, subflow.events.first.id)
      ensure
        BaseRedis.remove_key(expected_key)
      end

      it 'should set WF_EXECUTION_LOCK key for regular workflow' do
        expected_key = ::Itil::RedisKeys::WF_EXECUTION_LOCK % {
          account_id: Account.current.id,
          mod_type: ticket.class.name.demodulize.downcase,
          mod_id: ticket.display_id,
          wf_jid: test_wf_jid,
          event_id: main_workflow.events.first.id
        }

        expect(BaseRedis).to receive(:set_key).with(expected_key, 'LOCKED')
        expect(Rails.logger).to receive(:info).with(
          "Gating key set for account_id: #{Account.current.id} mod_id: #{ticket.display_id} wf_jid: #{test_wf_jid} event_id: #{main_workflow.events.first.id} key: #{expected_key}"
        )

        util_instance.safe_send(:set_gating_key, ticket, main_workflow.events.first.id)
      ensure
        BaseRedis.remove_key(expected_key)
      end
    end
  end

  # =============================================================================
  # CREATE WORKFLOW APPROVAL GROUPS HANDLER TESTING
  # =============================================================================

  describe 'ApprovalGroup::Handlers::CreateWorkflowApprovalGroupsHandler' do
    let(:ticket) { create_ticket }
    let(:main_workflow) { create_test_workflow }
    let(:subflow) { create_test_subflow }
    let(:client) { double('client') }
    let(:params) { { workflow_type: 'ticket', workflow_name: 'Test Workflow' } }
    let(:handler) { ApprovalGroup::Handlers::CreateWorkflowApprovalGroupsHandler.new(params: params, parent_obj: ticket, client: client) }

    before do
      # Configure subflow node in main workflow
      configure_subflow_node(main_workflow.events.first, subflow)

      # Set subflow_node_id on ticket
      ticket.instance_variable_set(:@subflow_node_id, main_workflow.events.first.nodes.find { |n| n.node_mapping&.subflow_id == subflow.id }.id)
    end

    describe '#get_additional_data' do
      context 'when er_subflows is disabled' do
        before do
          allow(Account.current).to receive(:er_subflows?).and_return(false)
        end

        it 'returns empty hash' do
          result = handler.send(:get_additional_data, 123)
          expect(result).to eq({})
        end
      end

      context 'when er_subflows is enabled but wf_event_id is nil' do
        before do
          allow(Account.current).to receive(:er_subflows?).and_return(true)
        end

        it 'returns empty hash' do
          result = handler.send(:get_additional_data, nil)
          expect(result).to eq({})
        end
      end

      context 'when er_subflows is enabled and wf_event_id is present' do
        let(:wf_event) { double('WorkflowEvent') }
        let(:workflow) { double('Workflow') }

        before do
          allow(Account.current).to receive(:er_subflows?).and_return(true)
          allow(Workflow::WorkflowEvent).to receive(:find_by).with(id: 123, account_id: Account.current.id).and_return(wf_event)
        end

        context 'when workflow is not a subflow' do
          before do
            allow(wf_event).to receive(:workflow).and_return(workflow)
            allow(workflow).to receive(:subflow?).and_return(false)
          end

          it 'returns empty hash' do
            result = handler.send(:get_additional_data, 123)
            expect(result).to eq({})
          end
        end

        context 'when workflow is nil' do
          before do
            allow(wf_event).to receive(:workflow).and_return(nil)
          end

          it 'returns empty hash' do
            result = handler.send(:get_additional_data, 123)
            expect(result).to eq({})
          end
        end

        context 'when workflow is a subflow' do
          before do
            allow(wf_event).to receive(:workflow).and_return(workflow)
            allow(workflow).to receive(:subflow?).and_return(true)
          end

          it 'returns workflow hash with subflow_node_id' do
            result = handler.send(:get_additional_data, 123)
            expect(result).to eq({
              workflow: {
                subflow_node_id: ticket.instance_variable_get(:@subflow_node_id).to_i
              }
            })
          end

          it 'converts subflow_node_id to integer' do
            result = handler.send(:get_additional_data, 123)
            expect(result[:workflow][:subflow_node_id]).to be_a(Integer)
          end
        end
      end

      context 'when subflow_node_id is nil' do
        before do
          allow(Account.current).to receive(:er_subflows?).and_return(true)
          ticket.instance_variable_set(:@subflow_node_id, nil)

          wf_event = double('WorkflowEvent')
          workflow = double('Workflow')
          allow(Workflow::WorkflowEvent).to receive(:find_by).with(id: 123, account_id: Account.current.id).and_return(wf_event)
          allow(wf_event).to receive(:workflow).and_return(workflow)
          allow(workflow).to receive(:subflow?).and_return(true)
        end

        it 'returns empty hash when no condition mismatch' do
          result = handler.send(:get_additional_data, 123)
          expect(result).to eq({})
        end
      end
    end
  end

  private

  def create_test_workflow(name = Faker::Name.name, status = Workflow::STATES[:active])
    workflow_hash = {
      name: name, description: '',
      status: status, position: nil, module_id: Workflow::WF_MODULES_LIST['ticket'],
      additional_config: { 1 => { c: '1', r: '1' }, 90_001 => { c: '2', r: '1' } },
      workspace_id: Workspace.primary_workspace_display_id,
      events: [{
        wf_node: 1,
        data: { performer: { type: "#{RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone]}" }, events: ["name": 'ticket_action', "value": 'create'] },
        flow: { 1 => 90_001 }, label: 'Trigger Subflow',
        workspace_id: Workspace.primary_workspace_display_id,
        nodes: []
      }]
    }
    create_consolidated_workflow(workflow_hash)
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
