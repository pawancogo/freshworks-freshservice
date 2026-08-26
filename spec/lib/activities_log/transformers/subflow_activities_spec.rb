# frozen_string_literal: true

require 'spec_helper'
require 'lib/activities_log/transformers/subflow_activity_helper.rb'

RSpec.describe 'Subflow Activities Transformation', type: :model do
  include ActivitiesLog::Transformers::SubflowActivityHelper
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
      subflow_def: (11001..11001)
    })
    stub_const('USER_TYPE', 1)
    stub_const('Va::Config::SCENARIO_AUTOMATION', 15)
    stub_const('NONE', 'none')
    stub_const('MODIFIED_FIELD', '*')
    stub_const('WORKFLOW_ENDS', '<b>Workflow Ends</b>')

    # Enable subflow features
    Account.current.enable_er_wf_execution_job_id!
    Account.current.enable_er_subflows!
  end

  after(:each) do
    # Clear subflow features
    Account.current.clear_er_wf_execution_job_id!
    Account.current.clear_er_subflows!
  end

  context 'Subflow processing' do
    let(:transformer) do
      transformer = ActivitiesLog::Transformers::TicketTransformer.new
      transformer.instance_variable_set(:@params_obj, { api_v2: true })
      transformer
    end

    describe '#process_subflow_executions' do
      it 'processes multiple subflows and replaces execution ID placeholders' do
        # Sample based on real source data structure
        original_activity = linear_multi_subflow_activity.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        sub_contents = ['set Status as <b>Pending</b>', { '90003_1754833214_ad16c930' => 0 }, { '90004_1754833214_c0136463' => 2 }, '<b>Workflow Ends</b>']
        expect(system_activity[:sub_contents]).to eq(sub_contents)

        transformer.send(:process_subflow_executions, system_activity, original_activity)
        subflow_parsed_activity = [
          "Executed <a target='_blank' href='/ws/2/admin/ticket_automators/151707'>Multi HE SF</a> <b>Subflow</b> from <b>Web Request Response</b> event",
          'set Source as <b>Feedback Widget</b>',
          'added tag <b>test</b>',
          'Subflow Ends',
          'set Status as <b>Pending</b>',
          "Initiated <a target='_blank' href='/ws/2/admin/ticket_automators/151709'>Simple SF 2</a> <b>Subflow</b>",
          'added a public note to ',
          'Expression successfully executed for 2==2',
          'Subflow Ends',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(subflow_parsed_activity)
      end

      it 'should pop workflow ends for approval as leaf node' do
        # Sample based on real source data structure
        original_activity = linear_multi_subflow_activity.with_indifferent_access
        original_activity[:content][:system_changes][:subflow_changes].first['meta'] = { approval_as_leaf: true }
        original_activity.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        sub_contents = ['set Status as <b>Pending</b>', { '90003_1754833214_ad16c930' => 0 }, { '90004_1754833214_c0136463' => 2 }, '<b>Workflow Ends</b>']
        expect(system_activity[:sub_contents]).to eq(sub_contents)

        transformer.send(:process_subflow_executions, system_activity, original_activity)
        subflow_parsed_activity = [
          "Executed <a target='_blank' href='/ws/2/admin/ticket_automators/151707'>Multi HE SF</a> <b>Subflow</b> from <b>Web Request Response</b> event",
          'set Source as <b>Feedback Widget</b>',
          'added tag <b>test</b>',
          'Subflow Ends',
          'set Status as <b>Pending</b>',
          "Initiated <a target='_blank' href='/ws/2/admin/ticket_automators/151709'>Simple SF 2</a> <b>Subflow</b>",
          'added a public note to ',
          'Expression successfully executed for 2==2',
          'Subflow Ends'
        ]
        expect(system_activity[:sub_contents]).to eq(subflow_parsed_activity)
      end

      it 'processes subflows with waiting events correctly' do
        original_activity = waiting_events_subflow_activity.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        initial_sub_contents = [{ '90003_1754833214_9f117c3b' => 0 }, '<b>Workflow Ends</b>']
        expect(system_activity[:sub_contents]).to eq(initial_sub_contents)

        transformer.send(:process_subflow_executions, system_activity, original_activity)

        # Should process the waiting event subflow in correct order
        expected_sub_contents = [
          "Executed <a target='_blank' href='/ws/2/admin/ticket_automators/151707'>Multi HE SF</a> <b>Subflow</b> from <b>Web Request Response</b> event",
          'Expression successfully executed for 2==2',
          'System initiated Web Request Copy of W1 successfully',
          'Subflow is waiting for another event <b>Web Request Response</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'handles subflow data mismatch scenarios' do
        original_activity = data_mismatch_subflow_activity.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        initial_sub_contents = ['Expression successfully executed for 9==10 (Workflow)', { '90005_1754833215_a7a18cfc' => 1 }, '<b>Workflow Ends</b>']
        expect(system_activity[:sub_contents]).to eq(initial_sub_contents)

        transformer.send(:process_subflow_executions, system_activity, original_activity)

        # Should process the data mismatch subflow in correct order
        expected_sub_contents = [
          'Expression successfully executed for 9==10 (Workflow)',
          "Initiated <a target='_blank' href='/ws/2/admin/ticket_automators/151714'>Invalid placeholder</a> <b>Subflow</b>",
          'Mismatch in input: The field <b>boolean</b> expects Boolean, but received String',
          'Subflow Ends',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'processes complex multi-subflow scenario with various changes' do
        original_activity = complex_multi_subflow_activity.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)

        # Complex activity should have multiple execution placeholders in specific order
        initial_sub_contents = [
          'set Status as <b>Pending</b>(SLA is paused)',
          { '90005_1754833215_a7a18cfc' => 4 },
          { '90004_1754833214_c0136463' => 2 },
          { '90003_1754833214_ad16c930' => 0 },
          'Expression successfully executed for 9==10 (Workflow)',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(initial_sub_contents)

        transformer.send(:process_subflow_executions, system_activity, original_activity)

        # Should contain all three subflow transformations in correct order and position
        expected_sub_contents = [
          "Executed <a target='_blank' href='/ws/2/admin/ticket_automators/151707'>Multi HE SF</a> <b>Subflow</b> from <b>Web Request Response</b> event",
          'set Source as <b>Feedback Widget</b>',
          'added tag <b>test</b>',
          'Subflow Ends',
          'set Status as <b>Pending</b>(SLA is paused)',
          "Initiated <a target='_blank' href='/ws/2/admin/ticket_automators/151709'>Simple SF 2</a> <b>Subflow</b>",
          'added a public note to ',
          'Expression successfully executed for 2==2',
          'Subflow Ends',
          'Expression successfully executed for 9==10 (Workflow)',
          "Initiated <a target='_blank' href='/ws/2/admin/ticket_automators/151714'>Invalid placeholder</a> <b>Subflow</b>",
          'Mismatch in input: The field <b>boolean</b> expects Boolean, but received String',
          'Subflow Ends',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'processes single subflow with ticket type change' do
        original_activity = single_subflow_activity.with_indifferent_access
        system_activity = transformer.parse_system_activity(original_activity)
        initial_sub_contents = ['added a public note to ', { '90003_1754833153_2b6c8790' => 1 }, '<b>Workflow Ends</b>']
        expect(system_activity[:sub_contents]).to eq(initial_sub_contents)

        transformer.send(:process_subflow_executions, system_activity, original_activity)

        # Should process the single subflow in correct order
        expected_sub_contents = [
          'added a public note to ',
          "Initiated <a target='_blank' href='/ws/2/admin/ticket_automators/151707'>Multi HE SF</a> <b>Subflow</b>",
          'set Type as <b>Incident</b>',
          'System initiated Web Request W1 successfully',
          'Subflow is waiting for another event <b>Web Request Response</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end
    end

    describe '#create_individual_subflow_activity' do
      it 'creates properly structured subflow activity from complex data' do
        original_activity = complex_multi_subflow_activity.with_indifferent_access
        subflow_data = original_activity[:content][:system_changes][:subflow_changes].first.with_indifferent_access
        workflow_activity = { sub_contents: [] }

        result = transformer.send(:create_individual_subflow_activity, original_activity, subflow_data, workflow_activity)

        # Verify the subflow flag is set
        expect(result[:subflow]).to be true

        # Verify the changes are copied correctly
        expect(result[:content][:system_changes][:changes]).to eq({
          'add_tag' => ['test'],
          'source' => { 'id' => '5', 'name' => 'Feedback Widget' }
        })

        # Verify subflow info is set correctly
        expect(result[:content][:system_changes][:id]).to eq(151707)
        expect(result[:content][:system_changes][:name]).to eq('Multi HE SF')
        expect(result[:content][:system_changes][:workspace_id]).to eq(2)

        # Verify hidden event response is set
        expect(result[:hidden_event_response]).to eq('Web Request Response')

        # Verify subflow_changes is removed
        expect(result[:content][:system_changes]).not_to have_key(:subflow_changes)
      end

      it 'preserves workflow ends when subflow has no waiting events' do
        original_activity = linear_multi_subflow_activity.with_indifferent_access
        subflow_data = original_activity[:content][:system_changes][:subflow_changes].first.with_indifferent_access
        workflow_activity = { sub_contents: ['some content', '<b>Workflow Ends</b>'] }

        # Subflow with no waiting events should preserve 'Workflow Ends'
        result = transformer.send(:create_individual_subflow_activity, original_activity, subflow_data, workflow_activity)

        expect(workflow_activity[:sub_contents]).to eq(['some content', '<b>Workflow Ends</b>'])
        expect(result[:subflow]).to be true
      end

      it 'removes workflow ends when subflow has waiting events' do
        original_activity = waiting_events_subflow_activity.with_indifferent_access
        subflow_data = original_activity[:content][:system_changes][:subflow_changes].first.with_indifferent_access
        workflow_activity = { sub_contents: ['some content', '<b>Workflow Ends</b>'] }

        # Subflow with waiting events should remove 'Workflow Ends'
        result = transformer.send(:create_individual_subflow_activity, original_activity, subflow_data, workflow_activity)

        expect(workflow_activity[:sub_contents]).to eq(['some content'])
        expect(result[:subflow]).to be true
      end
    end

    describe '#replace_execution_id_placeholders' do
      it 'replaces multiple execution ID placeholders correctly' do
        workflow_activity = {
          sub_contents: [
            'Parent content 1',
            { '90003_1754833214_ad16c930' => 0 },
            'Parent content 2',
            { '90004_1754833214_c0136463' => 2 },
            'Parent content 3',
            { '90005_1754833215_a7a18cfc' => 4 },
            '<b>Workflow Ends</b>'
          ]
        }

        execution_id_to_content = {
          '90003_1754833214_ad16c930' => [
            'Subflow 1 start',
            'Subflow 1 action 1',
            'Subflow 1 action 2',
            'Subflow Ends'
          ],
          '90004_1754833214_c0136463' => [
            'Subflow 2 start',
            'Subflow 2 action',
            'Subflow Ends'
          ],
          '90005_1754833215_a7a18cfc' => [
            'Subflow 3 start',
            'Subflow 3 error',
            'Subflow Ends'
          ]
        }

        transformer.send(:replace_execution_id_placeholders, workflow_activity, execution_id_to_content)

        # Verify exact order and content after placeholder replacement
        expected_sub_contents = [
          'Subflow 1 start',
          'Subflow 1 action 1',
          'Subflow 1 action 2',
          'Subflow Ends',
          'Parent content 1',
          'Subflow 2 start',
          'Subflow 2 action',
          'Subflow Ends',
          'Parent content 2',
          'Subflow 3 start',
          'Subflow 3 error',
          'Subflow Ends',
          'Parent content 3',
          '<b>Workflow Ends</b>'
        ]
        expect(workflow_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'handles empty execution content gracefully' do
        workflow_activity = {
          sub_contents: [
            'Parent content',
            { '90003_test_id' => 0 },
            'More parent content'
          ]
        }

        execution_id_to_content = {
          '90003_test_id' => []
        }

        transformer.send(:replace_execution_id_placeholders, workflow_activity, execution_id_to_content)

        # Should remove placeholder and preserve parent content in exact order
        expected_sub_contents = [
          'Parent content',
          'More parent content'
        ]
        expect(workflow_activity[:sub_contents]).to eq(expected_sub_contents)
      end

      it 'should return if sub_contents is empty' do
        workflow_activity = {}

        transformer.send(:replace_execution_id_placeholders, workflow_activity, {})

        expect(workflow_activity[:sub_contents]).to eq(nil)
      end
    end

    describe '#get_subflow_hyper_link' do
      it 'generates correct link for subflow with hidden event response' do
        activity = {
          'actor' => { 'type' => 14 },
          'content' => {
            'system_changes' => {
              'id' => 151707,
              'name' => 'Multi HE SF',
              'workspace_id' => 2
            }
          },
          'hidden_event_response' => 'Web Request Response'
        }.with_indifferent_access

        result = transformer.send(:get_subflow_hyper_link, activity)

        # Should generate a link with event context
        expect(result).to be_a(String)
        expect(result).to include('Multi HE SF')
        expect(result).to include('Subflow')
        expect(result).to include('Web Request Response')
        expect(result).to include('event')
      end

      it 'generates correct link for subflow without hidden event response' do
        activity = {
          'actor' => { 'type' => 14 },
          'content' => {
            'system_changes' => {
              'id' => 151709,
              'name' => 'Simple SF 2',
              'workspace_id' => 2
            }
          },
          'hidden_event_response' => nil
        }.with_indifferent_access

        result = transformer.send(:get_subflow_hyper_link, activity)

        # Should generate a link without event context
        expect(result).to be_a(String)
        expect(result).to include('Simple SF 2')
        expect(result).to include('Subflow')
        expect(result).not_to include('event')
      end
    end

    describe 'edge cases' do
      it 'handles subflow with no changes gracefully' do
        no_changes_activity = linear_multi_subflow_activity.with_indifferent_access
        no_changes_activity[:content][:system_changes][:subflow_changes].first[:changes] = {}

        system_activity = transformer.parse_system_activity(no_changes_activity)

        expect do
          transformer.send(:process_subflow_executions, system_activity, no_changes_activity)
        end.not_to raise_error

        # Should still process the subflow even with no changes
        expected_sub_contents = [
          "Executed <a target='_blank' href='/ws/2/admin/ticket_automators/151707'>Multi HE SF</a> <b>Subflow</b> from <b>Web Request Response</b> event",
          'Subflow Ends',
          'set Status as <b>Pending</b>',
          "Initiated <a target='_blank' href='/ws/2/admin/ticket_automators/151709'>Simple SF 2</a> <b>Subflow</b>",
          'added a public note to ',
          'Expression successfully executed for 2==2',
          'Subflow Ends',
          '<b>Workflow Ends</b>'
        ]
        expect(system_activity[:sub_contents]).to eq(expected_sub_contents)
      end
    end
  end

  context 'Misc test cases' do
    let(:ticket_transformer) do
      transformer = ActivitiesLog::Transformers::TicketTransformer.new
      transformer.instance_variable_set(:@params_obj, { api_v2: true })
      transformer
    end

    let(:change_transformer) do
      transformer = ActivitiesLog::Transformers::ChangeTransformer.new
      transformer.instance_variable_set(:@params_obj, { api_v2: true })
      transformer
    end

    let(:problem_transformer) do
      transformer = ActivitiesLog::Transformers::ProblemTransformer.new
      transformer.instance_variable_set(:@params_obj, { api_v2: true })
      transformer
    end

    describe 'Activity Transformer Helper - populate_workflow_activity' do
      it 'handles workflow waiting events correctly' do
        activity = {
          content: {
            system_changes: {
              properties: {
                waiting_event_names: ['Web Request Response']
              }
            }
          }
        }.with_indifferent_access

        transformed_objects = []
        ticket_transformer.send(:populate_workflow_activity, transformed_objects, activity)

        expect(transformed_objects).to include(I18n.t('common_activities.system.workflow_waiting', name: 'Web Request Response'))
      end

      it 'handles subflow ends correctly' do
        activity = {
          content: {
            system_changes: {
              properties: {}
            }
          },
          subflow: true
        }.with_indifferent_access

        transformed_objects = []
        ticket_transformer.send(:populate_workflow_activity, transformed_objects, activity)

        expect(transformed_objects).to include(I18n.t('common_activities.system.subflow_ends'))
      end

      it 'handles workflow ends correctly' do
        activity = {
          content: {
            system_changes: {
              properties: {}
            }
          },
          subflow: false
        }.with_indifferent_access

        transformed_objects = []
        ticket_transformer.send(:populate_workflow_activity, transformed_objects, activity)

        expect(transformed_objects).to include(I18n.t('common_activities.system.workflow_ends'))
      end

      it 'should handle subflow tranformation' do
        activity = {
          'actor' => {
            'id' => 0,
            'name' => 'Ticket Workflow',
            'type' => 14
          },
          'timestamp' => 1755263479537,
          'object' => {
            'type' => 'ticket',
            'id' => 57
          },
          'account_id' => '1160006480',
          'content' => {
            'actor_name' => 'Ticket Workflow',
            'system_changes' => {
              'name' => 'Parent WF',
              'changes' => {
                '90009' => {
                  '90009_1755263478_c39fe2ea' => 0
                }
              },
              'subflow_changes' => [
                {
                  'execution_id' => '90009_1755263478_c39fe2ea',
                  'hidden_event_response' => nil,
                  'changes' => {
                    'add_note' => [
                      {
                        'private' => 0,
                        'to_emails' => []
                      }
                    ],
                    "expression" => [
                      {
                        'node_name' => '2==2',
                        'status' => true
                      }
                    ]
                  },
                  "waiting_event_names" => nil,
                  "subflow_info" => {
                    "workflow_id" => 154320,
                    'workflow_name' => '"Sub "without no path"',
                    'workspace_id' => 2,
                    'execution_id' => '90009_1755263478_c39fe2ea'
                  }
                }
              ],
              'id' => 154321,
              'properties' => {
                'current_event_name' => 'Ticket is raised '
              },
              'workspace_id' => 2
            }
          },
          'action' => 'ticket_update'
        }.deep_symbolize_keys!

        ticket_transformer.instance_variable_set(:@response, { 'data' => [activity] })
        result = ticket_transformer.send(:transform)

        expect(result.first[:sub_contents]).to include('Subflow Ends')
      end

      it 'should handle subflow tranformation' do
        activity = { '90009' => { '90009_1755263478_c39fe2ea' => 0 } }.deep_symbolize_keys
        result = ticket_transformer.send(:system_task, activity)
        expect(result[:sub_content].first.keys.first.to_s).to eq('90009_1755263478_c39fe2ea')
      end
    end

    describe 'Activity Transformer Helper - WORKFLOW_ENDS constant usage' do
      it 'handles WORKFLOW_ENDS constant correctly in replace_execution_id_placeholders' do
        workflow_activity = {
          sub_contents: [
            'Content 1',
            { '90003_test' => 0 },
            'Content 2',
            '<b>Workflow Ends</b>'
          ]
        }

        execution_id_to_content = {
          '90003_test' => ['Subflow content']
        }

        ticket_transformer.send(:replace_execution_id_placeholders, workflow_activity, execution_id_to_content)

        # Should preserve WORKFLOW_ENDS at the end
        expect(workflow_activity[:sub_contents].last).to eq('<b>Workflow Ends</b>')
      end
    end

    describe 'Change Transformer - get_current_date' do
      it 'returns UTC time for API v2' do
        activity = { timestamp: 1754833215556 }
        result = change_transformer.send(:get_current_date, activity)

        expect(result).to be_a(Time)
        expect(result.utc?).to be true
      end

      it 'returns formatted date for non-API v2' do
        change_transformer.instance_variable_set(:@params_obj, { api_v2: false })
        activity = { timestamp: 1754833215556 }
        result = change_transformer.send(:get_current_date, activity)

        expect(result).to be_a(String)
        expect(result).to include('2025')
      end
    end

    describe 'Change Transformer - subflow processing' do
      it 'should transform activites' do
        activity = linear_multi_subflow_activity
        change_transformer.instance_variable_set(:@response, { 'data' => [activity] })
        allow(change_transformer).to receive(:process_subflow_executions).and_return(true)
        result = change_transformer.send(:system_changes, activity.deep_symbolize_keys!)
        expect(result[:sub_contents].first).to eq({ '90003_1754833214_ad16c930': 0 })
      end
      it 'processes subflows when enabled' do
        activity = linear_multi_subflow_activity

        change_transformer.instance_variable_set(:@response, { 'data' => [activity] })
        allow(change_transformer).to receive(:system_changes).and_return({ content: 'execute workflow', sub_contents: [{ '90003_1754833214_ad16c930' => 0 }, { '90004_1754833214_c0136463' => 2 }, 'set Status as <b>Pending</b>', '<b>Workflow Ends</b>'] })
        allow(change_transformer).to receive(:process_subflow_executions).and_return(true)
        result = change_transformer.send(:transform)

        expect(result.empty?).to be_falsey
      end
    end

    describe 'Task Module - subflow content handling' do
      it 'handles subflow content correctly in task transformer' do
        task_data = {
          '90003' => 'Subflow content'
        }

        activity = {
          object: { type: 'ticket' }
        }.with_indifferent_access

        allow(ticket_transformer).to receive(:system_task_combine_properties).and_return('')
        result = ticket_transformer.system_task_transformer(activity, task_data, :add_task)

        # Should handle the subflow content without raising errors
        expect(result).to be_an(Array)
        expect(result).to include('Subflow content')
      end

      it 'should handle subflow data mismatch for ticket task' do
        activity = task_payload_with_input_mismatch
        ticket_transformer.instance_variable_set(:@response, { 'data' => [activity] })
        result = ticket_transformer.send(:transform)
        expected_response = {
          actor: { id: 0, name: 'Task Workflow' },
          created_at: Time.utc(2025, 8, 19, 6, 47, 48),
          content: ' executed <a target=\'_blank\' href=\'/ws/2/admin/task_automators/154406\'>legacy check</a> workflow from <b>Task is created </b> event',
          sub_contents: [
            'Initiated <a target=\'_blank\' href=\'/ws/2/admin/task_automators/154405\'>Web</a> <b>Subflow</b>',
            'Mismatch in input: The field <b>boolean</b> expects Boolean, but received String',
            'Subflow Ends',
            '<b>Workflow Ends</b>'
          ],
          system_executed: true,
          before_time: nil,
          start_token: ''
        }
        expect(result.first).to eq(expected_response)
      end

      it 'should handle subflow data mismatch for change task' do
        activity = task_payload_with_input_mismatch
        change_transformer.instance_variable_set(:@response, { 'data' => [activity] })
        result = change_transformer.send(:transform)
        expected_response = [
          'Initiated <a target=\'_blank\' href=\'/ws/2/admin/task_automators/154405\'>Web</a> <b>Subflow</b>',
          'Mismatch in input: The field <b>boolean</b> expects Boolean, but received String',
          'Subflow Ends',
          '<b>Workflow Ends</b>'
        ]
        expect(result.first[:sub_contents]).to eq(expected_response)

        klass = ActivitiesLog::Transformers::ActivityTransformer.new
        expect(klass.send(:generate_link, {})).to be_nil
      end

      it 'should handle subflow data mismatch for problem' do
        activity = payload_with_input_mismatch
        problem_transformer.instance_variable_set(:@response, { 'data' => [activity] })
        result = problem_transformer.send(:transform)
        expected_response = [
          'Initiated <a target=\'_blank\' href=\'/ws/2/admin/change_automators/154724\'>Data mismatch</a> <b>Subflow</b>',
          'Mismatch in input: The field <b>boolean</b> expects Boolean, but received String',
          'Subflow Ends',
          '<b>Workflow Ends</b>'
        ]
        expect(result.first[:sub_contents]).to eq(expected_response)
      end

      it 'should handle subflow data mismatch for change' do
        activity = payload_with_input_mismatch
        change_transformer.instance_variable_set(:@response, { 'data' => [activity] })
        result = change_transformer.send(:transform)
        expected_response = [
          'Initiated <a target=\'_blank\' href=\'/ws/2/admin/change_automators/154724\'>Data mismatch</a> <b>Subflow</b>',
          'Mismatch in input: The field <b>boolean</b> expects Boolean, but received String',
          'Subflow Ends',
          '<b>Workflow Ends</b>'
        ]
        expect(result.first[:sub_contents]).to eq(expected_response)
      end
    end

    describe 'Problem Transformer - subflow processing' do
      it 'processes subflows when enabled' do
        activity = linear_multi_subflow_activity.with_indifferent_access
        activity['content']['system_changes']['changes'].delete('status')
        activity['content']['system_changes']['changes']['update_task'] = 'test'
        allow(problem_transformer).to receive(:system_task_transformer).and_return(['problem task'])
        result = problem_transformer.send(:get_result, activity)
        expect(result[:sub_contents]).to include('problem task')
      end

      it 'processes subflows when disabled' do
        Account.current.clear_er_subflows!
        activity = linear_multi_subflow_activity.with_indifferent_access
        activity['content']['system_changes']['changes'].delete('status')
        activity['content']['system_changes']['changes']['update_task'] = 'test'
        allow(problem_transformer).to receive(:system_task_transformer).and_return(['problem task'])
        result = problem_transformer.send(:get_result, activity)
        expect(result[:sub_contents]).not_to include('problem task')
      end
    end
  end
end
