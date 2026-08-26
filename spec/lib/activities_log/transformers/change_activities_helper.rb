# frozen_string_literal: true
require 'lib/activities_log/transformers/activities_helper.rb'
module ActivitiesLog::Transformers::ChangeActivitiesHelper
  include ActivitiesLog::Transformers::ActivitiesHelper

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
                       "changes": _changes.merge!({
                                                    "member_name": [ '*', 'Rachel' ],
                                                    "member_id": [ 0, 9 ]
                        }),
                        'misc_changes': {
                          'approvals_version': approvals_version
                        }
                     },
                     'action': "approval_#{action}"
                   }
                 ]
    }
    response[:data][0][:content][:approval_set_name] = 'test approval set' if action.eql?('update')
    JSON.parse(response.to_json)
  end

  def approval_create_changes
    {
      "change_status_token": [ '*', 'requested' ],
      "change": { "approval_status": [ '*', 'requested' ] }
    }
  end

  def approval_create_with_approval_type_changes
    {
      change_status_token: %w[* requested],
      approval_status: %w[* requested],
      approval_type: ['*', 1]
    }
  end

  def approval_update_with_delegatee
    {
      change_status_token: %w[* approved],
      approval_status: %w[* approved],
      approval_type: ['*', 1],
      delegatee: {id: 100, name: 'Bryan'}
    }
  end

  def approval_approved_changes
    {
      "change_status_token": [ '*', 'approved' ],
      "change": { "approval_status": [ '*', 'approved' ] }
    }
  end

  def approval_rejected_changes
    {
      "change_status_token": [ '*', 'rejected' ],
      "change": { "approval_status": [ '*', 'rejected' ] }
    }
  end

  def approval_cancelled_changes
    {
      "change_status_token": [ '*', 'cancelled' ],
      "change": { "approval_status": [ '*', 'cancelled' ] }
    }
  end

  def approval_send_reminder_changes
    { "remainder": true }
  end

  def incidents_initiating_change
    {
      "attached": {
        "type": 'associated_ticket',
        "id": 11,
        "subject": 'test'
      },
      "detached": {
        "type": 'associated_ticket',
        "id": 10,
        "subject": 'ticket test'
      }
    }
  end

  def change_caused_incidents
    {
      "attached": {
        "type": 'change_caused_incident',
        "id": 11,
        "subject": 'incident'
      },
      "detached": {
        "type": 'change_caused_incident',
        "id": 10,
        "subject": 'ticket test'
      }
    }
  end

  def problem_associated_changes
    {
      "attached": {
        "type": 'problem',
        "id": 1,
        "subject": 'problem subject'
      },
      "detached": {
        "type": 'problem',
        "id": 2,
        "subject": 'detached problem'
      }
    }
  end

  def assets_associated_to_change
    {
      "assets": {
        "added": [ { "display_id": 1, "name": "Andrea's Laptop" }, { "display_id": 2, "name": 'Mac' } ]
      }
    }
  end

  def devops_associated_to_change
    { associate: { work_item: [{ id: 141, url: 'https://azure.com/work-item/141' }, { id: 142, url: 'https://azure.com/work-item/142' }] } }
  end

  def devops_disassociated_from_change
    { disassociate: { work_item: [{ id: 141, url: 'https://azure.com/work-item/141' }, { id: 142, url: 'https://azure.com/work-item/142' }] } }
  end

  def assets_removed_from_change
    {
      "assets": {
        "removed": { "id": 1, "display_id": 1, "name": 'ipad' }
      }
    }
  end

  def service_associated_to_change
    {
      "services": {
        "added": [ { "display_id": 1, "name": 'Business service' }, { "display_id": 2, "name": 'IT service' } ]
      }
    }
  end

  def service_deleted_from_change
    {
      "services": {
        "removed": { "display_id": 1, "name": 'Business service' }
      }
    }
  end

  def project_associated_changes
    {
      "attached": {
        "type": 'project',
        "id": 1,
        "subject": 'project subject'
      },
      "detached": {
        "type": 'project',
        "id": 2,
        "subject": 'detached project'
      }
    }
  end

  def release_associated_changes
    {
      "attached": {
        "type": 'release',
        "id": 1,
        "subject": 'release subject'
      },
      "detached": {
        "type": 'release',
        "id": 2,
        "subject": 'detached release'
      }
    }
  end

  def change_create_changes
    change_create_changes = {
      "subject": [ nil, 'testing change' ],
      "status_name": [ '*', 'Open' ],
      "risk_name": [ '*', 'Low' ],
      "requester_id": [ nil, 9 ],
      "requester_name": [ '*', 'activities' ],
      "risk": [nil , 1 ],
      "impact": [nil , 1 ],
      "priority": [nil , 1 ],
      "status": [nil , 1 ],
      "change_type_name": ['*', 'Minor']
    }
    change_create_changes["workspace_name"] = [Enrichment::Constant::DONT_CARE_VALUE, 'IT']
    change_create_changes
  end

  def change_custom_field_changes
    {
      "custom_fields": [
        { "name": 'custom text', "value": [ '*', 'modified field'] },
        { "name": 'custom checkbox', "value": [ '*', true ] },
        { "name": 'custom dropdown', "value": [ '*', 'category 1' ] },
        { "name": 'custom paragraph', "value": [ '*', 'modified field' ] }
      ]
    }
  end

  def change_restore_changes
    { "deleted": [ true, false ] }
  end

  def change_update_changes
    change_update_changes = {
      "subject": [ nil, 'testing change' ],
      "status_name": [ '*', 'Open' ],
      "risk_name": [ '*', 'Low' ],
      "requester_id": [ nil, 9 ],
      "requester_name": [ '*', 'activities' ],
      "priority_name": [ '*', 'High' ],
      "impact_name": [ '*', 'Low' ],
      "risk": [nil , 1 ],
      "impact": [nil , 1 ],
      "priority": [nil , 3 ],
      "status": [nil , 1 ],
      "change_type_name": ['*', 'Minor']
    }
    change_update_changes["workspace_name"] = [Enrichment::Constant::DONT_CARE_VALUE, 'IT'] if Workspace.multi_workspace_mode?
    change_update_changes
  end

  def attachment_operation_in_change(operation = :added)
    { attachments:
        { operation => {
          id: 14,
          name: 'testabc1230.png'
        }
        }
    }.with_indifferent_access
  end

  def planned_start_date
    {
      "planned_start_date": ['*', '2021-08-31T08:30:00+05:30']
      }
  end

  def planned_effort
    {
      "planned_effort": ['*', '1h 2m']
    }
  end

  def maintenance_window_name
    {
      "maintenance_window_name":['*', 'maintenance window'],
      "planned_start_date": ['*', '2021-08-31T08:30:00+05:30'],
      "planned_end_date": ['*', '2021-08-31T08:30:00+05:30']
    }
  end

  def change_category_changes
    {
      "category": [ '*', 'category 1' ],
      "sub_category": [ '*', 'sub category 1' ],
      "item_category": [ '*', 'item category 1' ]
    }
  end

  def change_planning_create_changes
    {
      "change_reason": 'created',
      "change_impact": 'created',
      "backout_plan": 'created',
      "change_plan": 'created'
    }
  end

  def change_planning_update_changes
    {
      "change_reason": 'updated',
      "change_impact": 'updated',
      "backout_plan": 'updated',
      "change_plan": 'updated'
    }
  end

  def change_planning_delete_changes
    {
      "change_reason": 'deleted',
      "change_impact": 'deleted',
      "backout_plan": 'deleted',
      "change_plan": 'deleted'
    }
  end

  def review_note_created
    { "change_review": 'created' }
  end

  def review_note_updated
    { "change_review": 'updated' }
  end

  def review_note_deleted
    { "change_review": 'deleted' }
  end

  def get_module_name
    :change
  end
end
