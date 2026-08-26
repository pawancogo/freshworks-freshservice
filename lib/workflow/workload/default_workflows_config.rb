# frozen_string_literal: true

module Workflow::Workload
  module DefaultWorkflowsConfig
    DEFAULT_WORKFLOW_FOR_MODULE = {
      ticket: {
        name: 'Workload - Set default values for planned start and end dates',
        description: 'This workflow sets the planned start date to the time the first agent is assigned to the ticket and the planned end date to the due date.',
        additional_config: { 1 => { c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 20001 => { c: '3', r: '1'}, 20002 => { c: '4', r: '1'}, 40002 => { c: '5', r: '1' }},
        status: Workflow::STATES[:inactive],
        module_id: Workflow::WF_MODULES_LIST['ticket'],
        events: [{
          wf_node: 1,
          label: 'Ticket is raised or updated',
          data: {performer: {'type' => '3'}, events: [{name: 'ticket_action', value: 'create'}, {name: 'ticket_action', value: 'update'}]},
          flow: {1 => 40001, 40001 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40002}},
          nodes: [{
            label: 'Set planned end date to due date',
            wf_node: 40001,
            data: { target: 'ticket', actions: [{name: 'planned_end_date', date_field: 'true', date_only: 'false', value: 'due_by', parent_value: 'ticket', multilevel_key: 'ticket', multilevel_label: 'Ticket Fields.Due date'}]},
            additional_config: nil
          }, {
            label:'Is an agent assigned to the ticket?',
            wf_node: 20001,
            data: {any: [{evaluate_on: 'ticket', name: 'responder_id', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Agent', operator: 'is_not', value: ''}]},
            additional_config: nil
          }, {
            label: 'Is the planned start date field empty?',
            wf_node:20002,
            data: {any: [{evaluate_on: 'ticket', name: 'planned_start_date', lhs_field_type: 'custom_date', parent_value: '', multilevel_key: 'Ticket Fields', multilevel_label: 'Ticket Fields.Planned start date', operator: 'is_empty'}]},
            additional_config: nil
          }, {
            label: 'Set planned start date to first agent assignment date',
            wf_node: 40002,
            data: {target: 'ticket', actions: [{name: 'planned_start_date', date_field: 'true', date_only: 'false', value: 'current_date', parent_value: 'system', multilevel_key: 'system', multilevel_label: 'System.Current Date'}]},
            additional_config: nil
          }]
        }]
      },
      problem: {
        name: 'Workload - Set default values for planned start and end dates',
        description: 'This workflow sets the planned start date to the time the first agent is assigned to the problem and the planned end date to the due date.',
        additional_config: { 1 => { c: '1', r: '1'}, 40001 => {c: '2', r: '1'}, 20001 => { c: '3', r: '1'}, 20002 => { c: '4', r: '1'}, 40002 => { c: '5', r: '1' }},
        status: Workflow::STATES[:inactive],
        module_id: Workflow::WF_MODULES_LIST['problem'],
        events: [{
          wf_node: 1,
          label: 'Problem is raised or updated',
          data: { events: [{ name: 'itil_action', value: 'create' }, {name: 'owner_id', from: '', to: '--'}]},
          flow: {1 => 40001, 40001 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40002}},
          nodes: [{
            label: 'Set planned end date to due date',
            wf_node: 40001,
            data: { target: 'problem', actions: [{name: 'planned_end_date', date_field: 'true', date_only: 'false', value: 'due_by', parent_value: 'problem', multilevel_key: 'problem', multilevel_label: 'Problem Fields.Due date'}]},
            additional_config: nil
          }, {
            label:'Is an agent assigned to the ticket?',
            wf_node: 20001,
            data: {any: [{evaluate_on: 'problem', name: 'owner_id', parent_value: '', multilevel_key: 'Problem Fields', multilevel_label: 'Problem Fields.Agent', operator: 'is_not', value: ''}]},
            additional_config: nil
          }, {
            label: 'Is the planned start date field empty?',
            wf_node: 20002,
            data: { any: [{evaluate_on: 'problem', name: 'planned_start_date', lhs_field_type: 'custom_date', parent_value: '', multilevel_key: 'Problem Fields', multilevel_label: 'Problem Fields.Planned Start Date', operator: 'is_empty'}]},
            additional_config: nil
          }, {
            label: 'Set planned start date to first agent assignment date',
            wf_node: 40002,
            data: { target: 'problem', actions: [{name: 'planned_start_date', date_field: 'true', date_only: 'false', value: 'current_date', parent_value: 'system', multilevel_key: 'system', multilevel_label: 'System.Current Date'}]},
            additional_config: nil
          }]
        }]
      },
      change: {
        name: 'Workload - Set the planned start date to first agent assignment time',
        description: 'This workflow sets the planned start date to the time the first agent is assigned to the change',
        additional_config: { 1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 20002 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1'} },
        status: Workflow::STATES[:inactive],
        module_id: Workflow::WF_MODULES_LIST['change'],
        events: [{
          wf_node: 1,
          label: 'Change is created or updated',
          data: { events: [{ name: 'itil_action', value: 'create' }, { name: 'itil_action', value: 'update' }] },
          flow: {1 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40001}},
          nodes: [{
            label: 'Is an agent assigned to the change?',
            wf_node: 20001,
            data: {any: [{evaluate_on: 'change', name: 'owner_id', parent_value: '', multilevel_key: 'Change Fields', multilevel_label: 'Change Fields.Agent', operator: 'is_not', value: ''}]},
            additional_config: nil
          }, {
            label: 'Is the planned start date field empty?',
            wf_node: 20002,
            data: {any: [{evaluate_on: 'change', name: 'planned_start_date', lhs_field_type: 'custom_date', parent_value: '', multilevel_key: 'Change Fields', multilevel_label: 'Change Fields.Planned Start Date', operator: 'is_empty'}]},
            additional_config: nil
          }, {
            label: 'Set planned start date to first agent assignment date',
            wf_node: 40001,
            data: {target: 'change', actions: [{name: 'planned_start_date', date_field: 'true', date_only: 'false', value: 'current_date', parent_value: 'system', multilevel_key: 'system', multilevel_label: 'System.Current Date'}]},
            additional_config: nil
          }]
        }]
      },
      release: {
        name: 'Workload - Set the planned start date to first agent assignment time',
        description: 'This workflow sets the planned start date to the time the first agent is assigned to the release',
        additional_config: { 1 => {c: '1', r: '1'}, 20001 => {c: '2', r: '1'}, 20002 => {c: '3', r: '1'}, 40001 => {c: '4', r: '1'} },
        status: Workflow::STATES[:inactive],
        module_id: Workflow::WF_MODULES_LIST['release'],
        events: [{
          wf_node: 1,
          label: 'Release is created or updated',
          data: {events: [{name: 'itil_action', value: 'create'}, {name: 'owner_id', from: '', to: '--'}]},
          flow: {1 => 20001, 20001 => {1 => 20002}, 20002 => {1 => 40001}},
          nodes: [{
            label: 'Is an agent assigned to the release?',
            wf_node: 20001,
            data: { any: [{ evaluate_on: 'release', name: 'owner_id', parent_value: '', multilevel_key: 'Release Fields', multilevel_label: 'Release Fields.Agent', operator: 'is_not', value: '' }]},
            additional_config: nil
          }, {
            label: 'Is the planned start date field empty?',
            wf_node: 20002,
            data: {any: [{ evaluate_on: 'release', name: 'planned_start_date', lhs_field_type: 'custom_date', parent_value: '', multilevel_key: 'Release Fields', multilevel_label: 'Release Fields.Planned Start Date', operator: 'is_empty' }]},
            additional_config: nil
          }, {
            label: 'Set planned start date to first agent assignment date',
            wf_node: 40001,
            data: {target: 'release', actions: [{name: 'planned_start_date', date_field: 'true', date_only: 'false', value: 'current_date', parent_value: 'system', multilevel_key: 'system', multilevel_label: 'System.Current Date'}]},
            additional_config: nil
          }]
        }]
      },
      task: {
        ticket: {
          name: 'Workload - Set the planned start date of ticket tasks to first agent assignment time',
          description: 'This workflow sets the planned start date to the time the first agent is assigned to the task.',
          additional_config: { task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket], 1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'} },
          status: Workflow::STATES[:inactive],
          module_id: Workflow::WF_MODULES_LIST['ittask'],
          events: [{
            wf_node: 1,
            label: 'Agent assigned to the task?',
            data: {events: [{name: 'owner_id', from: '', to: '--'}]},
            flow: {1 => 40001},
            nodes: [{
              label: 'Set planned start date to first agent assignment date',
              wf_node: 40001,
              data: {target: 'task', actions: [{name: 'planned_start_date', date_field: 'true', date_only: 'false', value: 'current_date', parent_value: 'system', multilevel_key: 'system', multilevel_label: 'System.Current Date'}]},
              additional_config: nil
            }]
          }]
        },
        problem: {
          name: 'Workload - Set the planned start date of problem tasks to first agent assignment time',
          description: 'This workflow sets the planned start date to the time the first agent is assigned to the task.',
          additional_config: { task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:problem], 1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'} },
          status: Workflow::STATES[:inactive],
          module_id: Workflow::WF_MODULES_LIST['ittask'],
          events: [{
            wf_node: 1,
            label: 'Agent assigned to the task?',
            data: {events: [{name: 'owner_id', from: '', to: '--'}]},
            flow: {1 => 40001},
            nodes: [{
              label: 'Set planned start date to first agent assignment date',
              wf_node: 40001,
              data: {target: 'task', actions: [{name: 'planned_start_date', date_field: 'true', date_only: 'false', value: 'current_date', parent_value: 'system', multilevel_key: 'system', multilevel_label: 'System.Current Date'}]},
              additional_config: nil
            }]
          }]
        },
        change: {
          name: 'Workload - Set the planned start date of change tasks to first agent assignment time',
          description: 'This workflow sets the planned start date to the time the first agent is assigned to the task.',
          additional_config: { task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:change], 1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'} },
          status: Workflow::STATES[:inactive],
          module_id: Workflow::WF_MODULES_LIST['ittask'],
          events: [{
            wf_node: 1,
            label: 'Agent assigned to the task?',
            data: {events: [{name: 'owner_id', from: '', to: '--'}]},
            flow: {1 => 40001},
            nodes: [{
              label: 'Set planned start date to first agent assignment date',
              wf_node: 40001,
              data: {target: 'task', actions: [{name: 'planned_start_date', date_field: 'true', date_only: 'false', value: 'current_date', parent_value: 'system', multilevel_key: 'system', multilevel_label: 'System.Current Date'}]},
              additional_config: nil
            }]
          }]
        },
        release: {
          name: 'Workload - Set the planned start date of release tasks to first agent assignment time',
          description: 'This workflow sets the planned start date to the time the first agent is assigned to the task.',
          additional_config: { task_parent_id: Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:release], 1 => {c: '1', r: '1'}, 40001 => {c: '2', r: '1'} },
          status: Workflow::STATES[:inactive],
          module_id: Workflow::WF_MODULES_LIST['ittask'],
          events: [{
            wf_node: 1,
            label: 'Agent assigned to the task?',
            data: {events: [{name: 'owner_id', from: '', to: '--'}]},
            flow: {1 => 40001},
            nodes: [{
              label: 'Set planned start date to first agent assignment date',
              wf_node: 40001,
              data: {target: 'task', actions: [{name: 'planned_start_date', date_field: 'true', date_only: 'false', value: 'current_date', parent_value: 'system', multilevel_key: 'system', multilevel_label: 'System.Current Date'}]},
              additional_config: nil
            }]
          }]
        }
      }
    }
  end
end
