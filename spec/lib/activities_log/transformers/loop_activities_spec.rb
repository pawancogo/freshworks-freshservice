# frozen_string_literal: true

require 'spec_helper'
require 'lib/activities_log/transformers/loop_activity_helper.rb'

RSpec.describe 'Loop Activities Transformation', type: :model do
  include Spec::Lib::ActivitiesLog::Transformers::LoopActivityHelper
  include TicketHelper
  include WorkspaceHelper
  include TaskHelper
  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current

    stub_const('Workflow::WORKFLOW_CONSTANTS', {
      subflow: (90001..95000),
      loop_block: (85001..90000),
      subflow_def: (11001..11001)
    })
    stub_const('USER_TYPE', 1)
    stub_const('Va::Config::SCENARIO_AUTOMATION', 15)
    stub_const('NONE', 'none')
    stub_const('MODIFIED_FIELD', '*')
    stub_const('WORKFLOW_ENDS', '<b>Workflow Ends</b>')

    # Enable subflow, loop features
    Account.current.enable_er_wf_execution_job_id!
    Account.current.enable_er_subflows!
    Account.current.enable_er_wf_loop_node!
  end

  after(:each) do
    # Clear subflow, loop features
    Account.current.clear_er_wf_execution_job_id!
    Account.current.clear_er_subflows!
    Account.current.clear_er_wf_loop_node!
  end

  context 'Loop Iteration processing' do
    let(:transformer) do
      transformer = ActivitiesLog::Transformers::TicketTransformer.new
      transformer.instance_variable_set(:@params_obj, { api_v2: true })
      transformer
    end

    describe '#process_loop_executions' do

      it 'processes loop interation with pause and resume flow case 1' do
        original_activity = pause_resume_iteration_case1.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        initial_sub_contents = [{ '85002_1756962375_e2cb4b5f' => 0 }, { '85002_1756962333_7f7a1e50_1' => 1 }, '<b>Workflow Ends</b>']

        expect(system_activity[:sub_contents]).to eq(initial_sub_contents)

        transformer.send(:process_loop_block_executions, system_activity, original_activity)

        # Should process the loop iteration in correct order
        expected_sub_contents = [
          'Executed loop <b>Iterate on Ticket Multi lookup</b> for iteration 0 from <b>Web Request Response</b> event',
          'Sent mail to <b>narendran.velmurugan@freshworks.com</b>',
          'Iteration 0 Ends',
          'Iteration 1 initiated',
          'System initiated Web Request Fetch Change - Webrequest 3 successfully',
          'Iteration 1 exited and waiting for another event <b>Web Request Response</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'processes loop interation with pause and resume flow case 2' do
        original_activity = pause_resume_iteration_activity.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        initial_sub_contents = [{ '85002_1756962398_54953705' => 0 }, { '85002_1756962392_c251a417_2' => 1 }, '<b>Workflow Ends</b>']

        expect(system_activity[:sub_contents]).to eq(initial_sub_contents)

        transformer.send(:process_loop_block_executions, system_activity, original_activity)

        # Should process the loop iteration in correct order
        expected_sub_contents = [
          'Executed loop <b>Iterate on Ticket Multi lookup</b> for iteration 1 from <b>Web Request Response</b> event',
          'Sent mail to <b>narendran.velmurugan@freshworks.com</b>',
          'Iteration 1 Ends',
          'Iteration 2 initiated',
          'System initiated Web Request Fetch Change - Webrequest 3 successfully',
          'Iteration 2 exited and waiting for another event <b>Web Request Response</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'should process subflow approval as leaf node' do
        original_activity = subflow_approval_as_leaf_node.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)

        transformer.send(:process_loop_block_executions, system_activity, original_activity)

        expected_sub_contents = [
          'Initiated loop <b>Loop1</b>',
          'Iteration 1 initiated',
          "Initiated <a target=\'_blank\' href=\'/ws/2/admin/ticket_automators/38031\'>SF leaf approval</a> <b>Subflow</b>",
          'set Priority as <b>Urgent</b>',
          'Initiated approval requests to <b>subflow appr</b>',
          'Subflow Ends'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'should process loop invalid collection' do
        original_activity = loop_invalid_collection_activity.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)

        expected_sub_contents = [
          'set Priority as <b>Urgent</b> and set Urgency as <b>High</b>',
          'Invalid collection for loop node <b>Loop1</b>',
          'added a public note to ',
          'Expression successfully executed for 2==2',
          'set due by time as <b>Wed, 5 Nov, 2025 10:45 AM</b>',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)

        # with change transformer
        original_activity = loop_invalid_change_activity.with_indifferent_access
        change_transformer = ActivitiesLog::Transformers::ChangeTransformer.new
        system_activity = change_transformer.send(:system_changes, original_activity)
        expected_sub_contents = [
          'added a note ',
          'set Priority as <b>Urgent</b>',
          'Invalid collection for loop node <b>User ID iterator</b>',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)

        # with problem transformer
        original_activity = loop_invalid_change_activity.with_indifferent_access
        problem_transformer = ActivitiesLog::Transformers::ProblemTransformer.new
        system_activity = problem_transformer.send(:system_changes, original_activity)
        expected_sub_contents = [
          'added a note ',
          'set priority as <b>Urgent</b>',
          'Invalid collection for loop node <b>User ID iterator</b>',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)

        # with task transformer - Ticket
        original_activity = loop_invalid_task_activity.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        expected_sub_contents = [
          'Invalid collection for loop node <b>Parser iterator</b>',
          "updated a task <a target='_blank' href='/a/tickets/228?current_tab=tasks'>task (#TSK-33)</a> with status as <b>In Progress</b>",
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)

        # with task transformer - Change
        original_activity = loop_invalid_task_activity.with_indifferent_access
        system_activity = change_transformer.send(:system_changes, original_activity)
        expected_sub_contents = [
          "updated a task <a target='_blank' href='/itil/changes/228#tasks'>task (#TSK-33)</a> with status as <b>In Progress</b>",
          'Invalid collection for loop node <b>Parser iterator</b>',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'processes loop interation with resume flow' do
        original_activity = resume_final_iteration_activity.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        initial_sub_contents = [{ '85002_1756962412_63db1d3d' => 0 }, '<b>Workflow Ends</b>']

        expect(system_activity[:sub_contents]).to eq(initial_sub_contents)

        transformer.send(:process_loop_block_executions, system_activity, original_activity)

        # Should process the loop iteration in correct order
        expected_sub_contents = [
          'Executed loop <b>Iterate on Ticket Multi lookup</b> for iteration 2 from <b>Web Request Response</b> event',
          'Sent mail to <b>narendran.velmurugan@freshworks.com</b>',
          'Iteration 2 Ends',
          'Loop <b>Iterate on Ticket Multi lookup</b> completed',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'processes loop interation and pause flow' do
        original_activity = iteration_after_pause_activity.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        initial_sub_contents = [{ '85001_1756962275_50c4cc0f_0' => 0 }, { '85001_1756962283_5249870a_1' => 1 }, { '85001_1756962295_1c55e76d_2' => 2 }, 'System initiated Web Request Fetch list of tickets - Webrequest 2 successfully', 'Workflow is waiting for another event <b>Web Request Response</b>']

        expect(system_activity[:sub_contents]).to eq(initial_sub_contents)

        transformer.send(:process_loop_block_executions, system_activity, original_activity)

        # Should process the loop iteration in correct order
        expected_sub_contents = [
          'Initiated loop <b>Iterate on Ticket Multi lookup</b>',
          'Iteration 0 initiated',
          'Sent mail to <b>narendran.velmurugan@freshworks.com</b>',
          'Iteration 0 Ends',
          'Iteration 1 initiated',
          'Sent mail to <b>narendran.velmurugan@freshworks.com</b>',
          'Iteration 1 Ends',
          'Iteration 2 initiated',
          'Sent mail to <b>narendran.velmurugan@freshworks.com</b>',
          'Iteration 2 Ends',
          'Loop <b>Iterate on Ticket Multi lookup</b> completed',
          'System initiated Web Request Fetch list of tickets - Webrequest 2 successfully',
          'Workflow is waiting for another event <b>Web Request Response</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'processes loop interation and subflow - case 3' do
        original_activity = iteration_with_subflow_webrequest3.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        initial_sub_contents = [{ '90001_1758530564_e5e6bde8' => 0 }, { '85001_1758530564_e5e6bde8_0' => 1 }, 'added a public note to ', '<b>Workflow Ends</b>']
        expect(system_activity[:sub_contents]).to eq(initial_sub_contents)

        transformer.send(:process_loop_block_executions, system_activity, original_activity)
        # Should process the loop iteration in correct order
        expected_sub_contents = [
          'Executed <a target=\'_blank\' href=\'/ws/2/admin/ticket_automators/120\'>subflow has webrequest</a> <b>Subflow</b> from <b>Web Request Response</b> event',
          'added a public note to ',
          'Subflow Ends',
          'Initiated loop <b>all user lookup</b>',
          'Iteration 0 initiated',
          'added a public note to ',
          'Iteration 0 Ends',
          'Loop <b>all user lookup</b> completed',
          'added a public note to ',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'processes loop interation and subflow - case 1' do
        original_activity = iteration_with_subflow_webrequest1.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        initial_sub_contents = ['added a public note to ', { '85001_1758573344_0bd75c5b_0' => 0 }, '<b>Workflow Ends</b>']
        expect(system_activity[:sub_contents]).to eq(initial_sub_contents)

        transformer.send(:process_loop_block_executions, system_activity, original_activity)
        # Should process the loop iteration in correct order
        expected_sub_contents = [
          'Initiated loop <b>all user lookup</b>',
          'Iteration 0 initiated',
          'added a public note to ',
          'Executed <a target=\'_blank\' href=\'/ws/2/admin/ticket_automators/120\'>subflow has webrequest</a> <b>Subflow</b> from <b>Web Request Response</b> event',
          'added a public note to ',
          'Subflow Ends',
          'Iteration 0 Ends',
          'Loop <b>all user lookup</b> completed',
          'added a public note to ',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'processes iteration_with_subflowcase2' do
        # to revisit this
        original_activity = iteration_with_subflowcase2.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        initial_sub_contents = ['added a public note to ', { '85001_1759213501_ac45370d_0' => 1 }, { '85001_1759213503_9ce402b8_1' => 2 }, { '85002_1759213507_362d369f_0' => 3 }, '<b>Workflow Ends</b>']
        expect(system_activity[:sub_contents]).to eq(initial_sub_contents)

        transformer.send(:process_loop_block_executions, system_activity, original_activity)
        # Should process the loop iteration in correct order
        expected_sub_contents = [
          'added a public note to ',
          'Initiated loop <b>all user lkp</b>',
          'Iteration 0 initiated',
          'added a public note to ',
          'Iteration 0 Ends',
          'Iteration 1 initiated',
          'added a public note to ',
          'Iteration 1 Ends',
          'Loop <b>all user lkp</b> completed',
          'Initiated loop <b>multi dep</b>',
          'Iteration 0 initiated',
          'Initiated <a target=\'_blank\' href=\'/ws/2/admin/ticket_automators/217\'>subflow - web - action - web</a> <b>Subflow</b>',
          'System initiated Web Request fetch tickets successfully',
          'Subflow is waiting for another event <b>Web Request Response</b>',
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end
    end
  end
end
