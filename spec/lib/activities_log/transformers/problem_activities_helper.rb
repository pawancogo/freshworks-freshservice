# frozen_string_literal: true
require 'lib/activities_log/transformers/activities_helper.rb'
module ActivitiesLog::Transformers::ProblemActivitiesHelper
  include ActivitiesLog::Transformers::ActivitiesHelper

  def tickets_initiated_problem
    {
      "attached": {
        "type": 'incident',
        "id": 11,
        "subject": 'test'
      },
      "detached": {
        "type": 'incident',
        "id": 10,
        "subject": 'test'
      }
    }
  end

  def attachment_operation_in_problem(operation = :added)
    { attachments:
        { operation => {
          id: 14,
          name: 'testabc1230.png'
        }
        }
    }.with_indifferent_access
  end

  def change_associated_changes
    {
      "attached": {
        "type": 'change',
        "id": 1,
        "subject": 'change subject'
      },
      "detached": {
        "type": 'change',
        "id": 2,
        "subject": 'detached change'
      }
    }
  end

  def assets_associated_to_problem
    {
      "assets": {
        "added": [ { "display_id": 1, "name": "Andrea's Laptop" }, { "display_id": 2, "name": 'Mac' } ]
      }
    }
  end

  def assets_removed_from_problem
    {
      "assets": {
        "removed": { "id": 1, "display_id": 1, "name": 'ipad' }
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

  def problem_create_changes
    {
      "subject": [ nil, 'testing change' ],
      "status_name": %w[* Open],
      "impact_name": %w[* Low],
      "requester_id": [ nil, 9 ],
      "requester_name": %w[* activities],
      "priority": [ nil, 1],
      "due_by": [nil, '2020-09-11T14:14:00+05:30'],
      "priority_name": %w[* Low],
      "custom_fields": [{ "name": 'Jags', "value": ['*', 'modified field'] } ]
    }
  end

  def problem_custom_field_changes
    {
      "custom_fields": [
        { "name": 'custom text', "value": [ '*', 'modified field'] },
        { "name": 'custom checkbox', "value": [ '*', true ] },
        { "name": 'custom dropdown', "value": [ '*', 'category 1' ] },
        { "name": 'custom paragraph', "value": [ '*', 'modified field' ] }
      ]
    }
  end

  def timer_node_changes
    { timer: { node_name: Time.zone.now.utc.iso8601, status: true } }
  end

  def destroy_problems
    { "deleted": [ false, true ] }
  end

  def problem_restore_changes
    { "deleted": [ true, false ] }
  end

  def problem_update_changes
    {
      "subject": [ nil, 'testing change' ],
      "status_name": %w[* Open],
      "requester_id": [ nil, 9 ],
      "requester_name": %w[* activities],
      "priority_name": %w[* High],
      "impact_name": %w[* Low],
      "known_error": [true, false],
      "category": %w[* Hardware]
    }
  end

  def get_module_name
    :problem
  end
end
