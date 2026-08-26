# frozen_string_literal: true
require 'lib/activities_log/transformers/activities_helper.rb'
module ActivitiesLog::Transformers::TicketActivitiesHelper
  include ActivitiesLog::Transformers::ActivitiesHelper

  def get_module_name
    :ticket
  end

  def ticket_create_changes
    ticket_create_changes = {
      "subject": [ nil, 'testing ticket activities' ],
      "priority_name": [ '*', 'Low' ],
      "priority": [nil, 1],
      "urgency": [nil, 1],
      "impact": [nil, 1],
      "source_name": ['*', 'Phone'],
      "source": [ 2 , 3 ],
      "status_name": [ '*', 'Open' ],
      "status": [ 1 , 2 ],
      "requester_id": [ nil, 9 ],
      "requester_name": [ '*', 'activities' ]
    }
    ticket_create_changes["workspace_name"] = ['*', 'IT'] if Workspace.multi_workspace_mode?
    ticket_create_changes
  end

  def ticket_planned_attr_changes
    {
      "planned_start_date": ['*', '2022-07-01T00:00:00+05:30'],
      "planned_end_date": ['*', '2022-07-05T00:00:00+05:30'],
      "planned_effort": ['*', '1h 2m']
    }
  end

  def ticket_escalation_changes(fr_escalation = false)
    key = fr_escalation ? 'fr_escalated' : 'is_escalated'
    {
      "#{key}": %w[false true],
      updated_at: ["2024-06-17T12:47:34+05:30", "2024-06-17T12:48:17+05:30"]
    }
  end

  def ticket_escalation_changes_with_sla(fr_escalation = false, sla_policy = nil)
    key = fr_escalation ? 'fr_escalated' : 'is_escalated'
    {
      "#{key}": %w[false true],
      updated_at: ["2024-06-17T12:47:34+05:30", "2024-06-17T12:48:17+05:30"],
      sla_policy: sla_policy
    }
  end

  def construct_approval_activity_response(_changes, action, approvals_version: 0)
    response = {
                 "links": [],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": 'change',
                       "id": 1
                     },
                     "account_id": '1',
                     "content": {
                       "actor_name": @agent.name,
                       "child_id": 11,
                       'changes': _changes,
                       'misc_changes': {
                          'approvals_version': approvals_version
                        }
                     },
                     'action': "approval_#{action}"
                   }
                 ]
    }
    response[:data][0][:content][:approval_set_name] = 'test approval set' if action.eql?('update')
    response[:data][0][:content][:member_id] = _changes[:member_id] if _changes[:member_id]
    JSON.parse(response.to_json)
  end

  def approval_changes(state: 'Approved')
    {
      state: ['*', state],
      member_id: [1, 2],
      member_name: %w[Andrea John],
      approval_status: %w[* requested],
    }
  end

  def ticket_attachment_changes(operation)
    { attachments: { operation => { id: 12, name: 'test attachment' }}}
  end
end
