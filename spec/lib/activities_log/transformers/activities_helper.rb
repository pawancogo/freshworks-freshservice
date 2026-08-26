# frozen_string_literal: true
module ActivitiesLog::Transformers::ActivitiesHelper
  [:ticket, :problem, :change, :requested_item].each do |module_name|
    define_method("construct_system_#{module_name}_response") do |_changes, action, system_change|
      JSON.parse({
                   "links": [],
                   "data": [
                     {
                       "actor": { "id": @agent.id, "name": @agent.name, "type": '15' },
                       "timestamp": 3.days.ago.to_f,
                       "object": {
                         "type": module_name.to_s,
                         "id": 1
                       },
                       "account_id": '1',
                       "content": {
                         "actor_name": @agent.name,
                         "changes": _changes,
                         "system_changes": { changes: system_change, properties: { waiting_event_names: [1], current_event_name: system_change[:current_event_name] }, name: system_change[:system_change_name], id: 1 }
                       },
                       "action": "#{module_name}_#{action}"
                     }
                   ]
      }.to_json)
    end

    define_method("construct_#{module_name}_activity_response") do |_changes, action|
      JSON.parse({
                   "links": [],
                   "data": [
                     {
                       "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                       "timestamp": 3.days.ago.to_f,
                       "object": {
                         "type": module_name.to_s,
                         "id": 1
                       },
                       "account_id": '1',
                       "content": {
                         "actor_name": @agent.name,
                         "changes": _changes,
                         "system_changes": []
                       },
                       "action": "#{module_name}_#{action}",
                        "name":  "#{module_name}_#{action}"
                     }
                   ]
      }.to_json)
    end
  end

  def note_create_changes
    { "to_emails": [ nil, ['activities <activities@yopmail.com>'] ] }
  end

  def construct_task_activity_response(_changes, action, options = {})
    response = {
                 "links": [],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": 1
                     },
                     "account_id": '1',
                     "content": {
                       "actor_name": @agent.name,
                       "child_human_display_id": 'TSK-49',
                       "child_display_id": 49,
                       "child_title": 'task title',
                       "changes": _changes
                     },
                     "action": "task_#{action}"
                   }
                 ]
               }
    return JSON.parse(response.to_json) if options.blank?
    response[:data].first[:object][:tasks_dependency_type] = options[:tasks_dependency_type] if options[:tasks_dependency_type]
    response[:data].first[:content][:is_dependent_task] = options[:is_dependent_task] if options[:is_dependent_task]
    response[:data].first[:content][:has_dependent_tasks] = options[:has_dependent_tasks] if options[:has_dependent_tasks]
    JSON.parse(response.to_json)
  end

  def ticket_responders_workflow_response
    JSON.parse({
      "links": [],
      "data": [
          {
              "actor": {
                  "id": 0,
                  "name": "Ticket Workflow",
                  "type": 14
              },
              "timestamp": 1693938453056,
              "object": {
                  "type": "ticket",
                  "id": 272
              },
              "account_id": "9876543215",
              "content": {
                  "actor_name": "Ticket Workflow",
                  "system_changes": {
                      "name": "ticket create",
                      "changes": {
                          "ticket_responders_workflow_failures": [
                              {
                                  "groups": [
                                      {
                                          "id": 108,
                                          "name": "Capacity Management Team"
                                      },
                                      {
                                          "id": 104,
                                          "name": "Change Team"
                                      }
                                  ],
                                  "err_msg": "they might be already assigned to the ticket"
                              },
                              {
                                "groups": [
                                ],
                                "err_msg": "they have been deleted"
                            }
                          ]
                      },
                      "id": 5,
                      "properties": {
                          "current_event_name": "ocs sample workflow"
                      },
                      "workspace_id": nil
                  }
              },
              "action": "ticket_update"
          },
          {
              "actor": {
                  "id": 46,
                  "name": "Shubham kr Singh",
                  "type": 0
              },
              "timestamp": 1.69393842635E+12,
              "object": {
                  "type": "ticket",
                  "id": 272
              },
              "account_id": "9876543215",
              "content": {
                  "actor_name": "Shubham kr Singh",
                  "changes": {
                      "priority": [
                          2,
                          1
                      ],
                      "priority_name": %w[
                          medium
                          Low
                      ],
                      "due_by": [
                          "2023-09-08T14:00:00+05:30",
                          "2023-09-15T17:00:00+05:30"
                      ]
                  },
                  "system_changes": []
              },
              "action": "ticket_update"
          },
          {
              "actor": {
                  "id": 0,
                  "name": "Ticket Workflow",
                  "type": 14
              },
              "timestamp": 1693938376305,
              "object": {
                  "type": "ticket",
                  "id": 272
              },
              "account_id": "9876543215",
              "content": {
                  "actor_name": "Ticket Workflow",
                  "system_changes": {
                      "name": "ticket create",
                      "changes": {
                          "ticket_responders_workflow_failures": [
                              {
                                  "groups": [
                                      {
                                          "id": 108,
                                          "name": "Capacity Management Team"
                                      },
                                      {
                                          "id": 104,
                                          "name": "Change Team"
                                      }
                                  ],
                                  "err_msg": "they might be already assigned to the ticket"
                              },
                              {
                                "groups": [
                                ],
                                "err_msg": "they have been deleted"
                            }
                          ]
                      },
                      "id": 5,
                      "properties": {
                          "current_event_name": "ocs sample workflow"
                      },
                      "workspace_id": nil
                  }
              },
              "action": "ticket_update"
          },
          {
              "actor": {
                  "id": 46,
                  "name": "Shubham kr Singh",
                  "type": 0
              },
              "timestamp": 1693938369994,
              "object": {
                  "type": "ticket",
                  "id": 272
              },
              "account_id": "9876543215",
              "content": {
                  "actor_name": "Shubham kr Singh",
                  "changes": {
                      "priority": [
                          1,
                          2
                      ],
                      "priority_name": %w[
                          low
                          Medium
                      ],
                      "due_by": [
                          "2023-09-15T17:00:00+05:30",
                          "2023-09-08T14:00:00+05:30"
                      ]
                  },
                  "system_changes": []
              },
              "action": "ticket_update"
          },
          {
              "actor": {
                  "id": 0,
                  "name": "Ticket Workflow",
                  "type": 14
              },
              "timestamp": 1693938356641,
              "object": {
                  "type": "ticket",
                  "id": 272
              },
              "account_id": "9876543215",
              "content": {
                  "changes": {
                      "ticket_responders": {
                          "added": [
                              {
                                  "id": 108,
                                  "name": "Capacity Management Team"
                              },
                              {
                                  "id": 104,
                                  "name": "Change Team"
                              }
                          ],
                          "removed": []
                      }
                  },
                  "actor_name": "Ticket Workflow",
                  "system_changes": {
                      "name": "ticket create",
                      "changes": {
                          "ticket_responders_from_workflow": [
                              {
                                  "id": 108,
                                  "name": "Capacity Management Team"
                              },
                              {
                                  "id": 104,
                                  "name": "Change Team"
                              }
                          ]
                      },
                      "id": 5,
                      "properties": {
                          "current_event_name": "ocs sample workflow"
                      },
                      "workspace_id": nil
                  }
              },
              "action": "ticket_update"
          },
          {
              "actor": {
                  "id": 46,
                  "name": "Shubham kr Singh",
                  "type": 0
              },
              "timestamp": 1693938352267,
              "object": {
                  "type": "ticket",
                  "id": 272
              },
              "account_id": "9876543215",
              "content": {
                  "actor_name": "Shubham kr Singh",
                  "changes": {
                      "status_name": [
                          nil,
                          "Open"
                      ],
                      "requested_for": {
                          "id": 72,
                          "name": "Saf",
                          "old_id": nil,
                          "old_name": "none"
                      },
                      "priority": [
                          nil,
                          1
                      ],
                      "source": [
                          0,
                          3
                      ],
                      "urgency_name": %w[
                          none
                          Low
                      ],
                      "priority_name": %w[
                          none
                          Low
                      ],
                      "impact": [
                          nil,
                          1
                      ],
                      "urgency": [
                          nil,
                          1
                      ],
                      "source_name": %w[
                          none
                          Phone
                      ],
                      "status": [
                          1,
                          2
                      ],
                      "type_name": [
                          nil,
                          "Incident"
                      ],
                      "sla_policy": {
                          "id": 31,
                          "name": "Default SLA Policy",
                          "workspace_id": 2
                      },
                      "impact_name": %w[
                          none
                          Low
                      ]
                  },
                  "system_changes": []
              },
              "action": "ticket_create"
          }
      ]
    }.to_json)
  end

  def activity_response_for_responder_group_workflow
    {
      value: " executed <a target='_blank' href='/ws/#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}/admin/ticket_automators/5'>ticket create</a> workflow from <b>ocs sample workflow</b> event",
      sub_content: ["Unable to add responder groups <a target='_blank' href='/groups/108'>Capacity Management Team</a> and <a target='_blank' href='/groups/104'>Change Team</a> as they might be already assigned to the ticket.", "Unable to add responder groups  as they have been deleted.", "<b>Workflow Ends</b>"]
    }
  end

   def construct_requested_item_activity_response(_changes, action)
    JSON.parse({
      "links": [],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": 1
                     },
                     "account_id": '1',
                     "content": {
                       "actor_name": @agent.name,
                       "requested_item_name" => "Adobe Illustrator CC",
                       "changes": _changes
                     },
                     "action": "requested_item_#{action}"
                   }
                 ]
    }.to_json)
  end

  def construct_multi_lingual_requested_item_activity_response(_changes, action)
    JSON.parse({
      "links": [],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": 1
                     },
                     "account_id": '1',
                     "content": {
                       "actor_name": @agent.name,
                       "requested_item_name": "Adobe Illustrator CC",
                       "changes": _changes.merge({"service_item_id": 1, "translate": true})
                     },
                     "action": "requested_item_#{action}"
                   }
                 ]
    }.to_json)
  end

  def construct_alert_activity_response(changes, actor, event_info, action, system_changes = [])
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": actor,
                     "timestamp": 3.days.ago.to_f,
                     "object": { "type": get_module_name.to_s, "id": '1' },
                     "account_id": '1',
                     "content": {
                       "event_info": event_info,
                       "actor_name": @agent.name,
                       "changes": changes,
                       "system_changes": system_changes,
                       "properties": {
                        "subject": 'CPU is high on fs-dns-app01.',
                        "state": { "id": 1, "name": 'open' },
                        "description": 'Server fs-dns-app01 crossed the threshold value for last 15 minutes. Current value is 89%',
                        "display_id": 2,
                        "incident_id": '6',
                        "integration_id": 2,
                        "id": 15,
                        "resource": 'fs-dns-app01',
                        "metric_name": 'cpu',
                        "human_display_id": 'Alert-2',
                        "severity": { "id": 151, "name": 'error' },
                        "incident_ref_id": 40
                    }},
                     "action": "alert_#{action}"
                   }
                 ]
            }.to_json)
    end

  def alert_detach_event_info
    {
      "ip_address":'127.0.0.1',
      "message_uuid":'2986e826-8e41-43ce-938e-640ede57f2b3',
      "ams_account_id":68,
      "detached_incident":true
    }
  end

  def alert_update_changes_attach
    {
        "incident_id": [
            nil,
            '1'
        ],
        "updated_at": [
            '2021-08-05T14:38:19Z',
            '2021-08-06T13:22:47Z'
        ],
        "meta_info": [
          {
              "severity_updated_at": '2021-08-05T14:38:19Z',
              "recent_severity_count": 1
          },
          {
              "severity_updated_at": '2021-08-05T14:38:19Z',
              "recent_severity_count": 1,
              "incident_ref_id": 40
          }
        ]
    }
  end

  def alert_update_system_changes_attach
    [
      {
        "id": 1,
        "name": "Alert Workflow",
        "workspace_id": 2,
        "properties": {
            "current_event_name": "Alert is raised"
        },
        "changes": {
            "incident_create": {
              "id": 80,
              "display_id": "58",
              "human_display_id": "INC-58"
          }
        }
      }
    ]
  end

  def alert_update_changes_detach
    {
      "incident_id": [
          '1',
          nil
      ],
      "updated_at": [
          '2021-08-05T14:38:19Z',
          '2021-08-06T13:22:47Z'
      ],
      "meta_info": [
        {
            "severity_updated_at": '2021-08-05T14:38:19Z',
            "recent_severity_count": 1
        },
        {
            "severity_updated_at": '2021-08-05T14:38:19Z',
            "recent_severity_count": 1,
            "incident_ref_id": 40
        }
      ]
    }
  end

  def alert_actor_with_freddy
    {
      "id": 0, "name": 'System', "type": 101
    }
  end

  def alert_actor
    {
      "id": @agent.id, "name": @agent.name, "type": 1
    }
  end

  def alert_rule_actor
    {
      "id": @agent.id, "name": 'Alert-Rule', "type": 2
    }
  end

  def alert_automator_actor
    {
      "id": 0, "name": 'Alert Automator', "type": 20
    }
  end

  def task_create_changes
    task_changes = {
      "title": [ nil, 'test' ],
      "human_display_id": 'TSK-46'
    }
    task_changes.merge!({ 'workspace_name': [nil, 'IT'] })
    task_changes
  end

  def task_update_changes
    {
      "group_id": [ nil, 31 ], "description": %w(test testdsccds),
      "group_name": [ '*', 'Change Team' ],
      "human_display_id": 'TSK-46',
      "workspace_id": [nil, Workspace.primary_workspace.display_id],
      "title": [ nil, 'test' ],
      "close": 0
    }
  end

  def task_planned_attr_changes
    {
      "planned_start_date": ['*', '2022-07-01T00:00:00+05:30'],
      "planned_end_date": ['*', '2022-07-05T00:00:00+05:30'],
      "planned_effort": ['*', '1h 2m']
    }
  end

  def destroy_changes
    { "deleted": [ false, true ] }
  end

  def task_custom_field_changes
    task_update_changes.merge({ custom_fields: { 'customfield1' => ['*', 'sales'], 'customfield2' => ['*', 'finance'], 'customfield3' => [ '*', 'marketing'], 'customfield4' => [ '*', 'modified field'] }})
  end

  def task_ola_execution_changes(ola_pol_name, business_cal_name = nil)
    res = { ola_policy: { id: 21, name: ola_pol_name } }
    res[:ola_policy].merge!(bh_id: 6, bh_name: business_cal_name) if business_cal_name
    res
  end

  def task_timer_node_changes
    { timer: { node_name: Time.zone.now.utc.iso8601, status: true } }
  end

  def requested_item_update_changes
    {
      "group_id": [ nil, 31 ], "description": %w(test testdsccds),
      "group_name": [ '*', 'Change Team' ],
      "name": [ nil, 'test' ],
      "stage_name": [nil, 'approved'],
      "close": 0
    }
  end

  def requested_item_update_name_changes
    {
      "group_id": [ nil, 31 ], "description": %w(test testdsccds),
      "group_name": [ '*', 'Change Team' ],
      "stage_name": [nil, 'approved'],
      "close": 0
    }
  end

  def requested_item_planned_attr_changes
    {
      "planned_start_date": ['*', '2022-07-01T00:00:00+05:30'],
      "planned_end_date": ['*', '2022-07-05T00:00:00+05:30'],
      "planned_effort": ['*', '1h 2m']
    }
  end

  def requested_item_custom_field_changes
    requested_item_update_changes.merge({"custom_fields" => {"data_src_multi" => "Canada, US, Germany", "datasrc3" => "India", "para" => "modified field", "text" => "testt", "drop" => "rt", "muktidrop" => "First Choice, fou", "date time" => "2022-11-03T11:15:00+05:30", "date only" => "2022-11-23"}})
  end

  def multi_lingual_requested_item_custom_field_changes
    { "custom_fields": {
      "multi": { "label": "multi", "type": "custom_multi_select_dropdown", "value": "First, Second" },
      "cf_text": { "label": "text", "type": "custom_text", "value": "testt" },
      "cf_drop": { "label": "drop", "type": "custom_dropdown", "value": "rt" }}
    }
  end

  def fetch_service_item_translations
    {
      "name": "Adobe Illustrator CC",
      "custom_fields": {
        "multi": {
          "label": {
            "multi": "multi french"
          },
          "choices": {
            "Second": "Second french",
            "First": "First french"
          }
        },
        "cf_text": {
          "label": {
            "text": "text french"
          }
        },
        "cf_drop": {
          "label": {
            "drop": "drop french"
          },
          "choices": {
            "rt": "rt french"
          }
        }
      },
      "translated_name": "Adobe Illustrator CC french"
    }.with_indifferent_access
  end

  def requested_item_custom_field_name_changes
    requested_item_update_name_changes.merge({"custom_fields" => {}})
  end

  def requested_item_custom_field_para_changes
    requested_item_update_name_changes.merge({"custom_fields" => {"datasrc3" => "India"}})
  end

  def requested_item_new_field_types_changes
    {
      "custom_fields" => {
        "cf_text_one" => {
          "label" => "Text One",
          "type" => "custom_text",
          "value" => "Vishnu "
        },
        "cf_text_two" => {
          "label" => "Text Two",
          "type" => "custom_text",
          "value" => "Das"
        },
        "cf_rte_one" => {
          "label" => "Rte One",
          "type" => "custom_rich_text",
          "value" => "modified field"
        },
        "formula_one" => {
          "label" => "Formula One",
          "type" => "custom_text",
          "value" => "Vishnu Das",
          "_formula" => true
        }
      }
    }
  end

  def requested_item_rte_field_changes
    {
      "custom_fields" => {
        "cf_rte_one" => {
          "label" => "Rte One",
          "type" => "custom_rich_text",
          "value" => "modified field"
        }
      }
    }
  end

  def requested_item_formula_field_changes
    {
      "custom_fields" => {
        "formula_one" => {
          "label" => "Formula One",
          "type" => "custom_text",
          "value" => "Vishnu Das",
          "_formula" => true
        }
      }
    }
  end

  def requested_item_multiple_formula_fields_changes
    {
      "custom_fields" => {
        "formula_one" => {
          "label" => "Formula One",
          "type" => "custom_text",
          "value" => "Vishnu Das",
          "_formula" => true
        },
        "formula_two" => {
          "label" => "Formula Two",
          "type" => "custom_decimal",
          "value" => "123.45",
          "_formula" => true
        }
      }
    }
  end

  # New multilingual-style payload: attachment field with value = array of added attachments only (from requested_item_values_activities).
  # Simulates output after collect_model_changes + requested_item_values_activities (string keys, e.g. after JSON).
  def requested_item_attachment_field_changes(payload_value = nil)
    payload_value ||= [{ "name" => "file.pdf" }, { "name" => "doc.pdf" }]
    {
      "custom_fields" => {
        "attachment_ri_01" => {
          "label" => "Attachments",
          "type" => "custom_attachment",
          "value" => payload_value
        }
      }
    }
  end

  def private_note_forward_changes
    {
      "private": [nil, true],
      "cc_emails": ["*", ["privatenotefwdcc@yopmail.com"]],
      "to_emails": ["*", ["privatenotefwdto@yopmail.com"]],
      "type": "private_note_forward",
      "bcc_emails": ["*", ["privatenotefwdbcc@yopmail.com"]]
    }
  end

  def feedback_changes
    {
      'private': [true, false],
      'type': 'feedback'
    }
  end

  def private_note_reply_changes
    {
      "private": [nil, true],
      "cc_emails": ["*", ["privatenoterplycc@yopmail.com"]],
      "to_emails": ["*", ["privatenoterplyto@yopmail.com"]],
      "type": "private_note_reply",
      "bcc_emails": ["*", ["privatenoterplybcc@yopmail.com"]]
    }
  end

  def public_note_forward_changes
    {
      "private": [nil, true],
      "cc_emails": ["*", ["publicnotefwdcc@yopmail.com"]],
      "to_emails": ["*", ["publicnotefwdto@yopmail.com"]],
      "type": "forward",
      "bcc_emails": ["*", ["publicnotefwdbcc@yopmail.com"]]
    }
  end

  def ticket_reply_changes
    {
     "private": [true, false],
      "cc_emails": ["*", ["tktrplycc@yopmail.com"]],
      "to_emails": ["*", ["tktrplyto@yopmail.com"]],
      "type": "reply",
      "bcc_emails": ["*", ["tktrplybcc@yopmail.com"]]
    }
  end

  def document_generation_changes
    {
      private: [true, false],
      cc_emails: ['*', ['docgeneratecc@yopmail.com']],
      to_emails: ['*', ['docgenerateto@yopmail.com']],
      type: 'generate_document',
      bcc_emails: ['*', ['docgeneratebcc@yopmail.com']]
    }
  end

  def generate_document_changes
    {
      'generate_document': I18n.t("ticket_activities.doc_gen_via_workflow.mandatory_placeholders_not_filled", name: 'test')
    }
  end

  def construct_ticket_note_activity_response(_changes, action)
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": 1
                     },
                     "account_id": '1',
                     "content": {
                       "actor_name": @agent.name,
                       "child_id": 11,
                       "changes": _changes
                     },
                     "action": "note_#{action}"
                   }
                 ]
    }.to_json)
  end

  def construct_note_activity_response(_changes, action)
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": 1
                     },
                     "account_id": '1',
                     "content": {
                       "actor_name": @agent.name,
                       "child_id": 11,
                       "changes": _changes
                     },
                     "action": "itil_note_#{action}"
                   }
                 ]
    }.to_json)
  end

  def construct_timesheet_activity_response(_changes, action)
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": 1
                     },
                     "account_id": '1',
                     "content": {
                       "actor_name": @agent.name,
                       "child_id": 11,
                       "child_user_name": 'Support',
                       "child_user_id": 9,
                       "child_executed_at": '2019-03-18T00:00:00+05:30',
                       "changes": _changes
                     },
                     "action": "timesheet_#{action}"
                   }
                 ]
    }.to_json)
  end

  def construct_timesheet_activity_response_datetime(_changes, action)
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": 1
                     },
                     "account_id": '1',
                     "content": {
                       "actor_name": @agent.name,
                       "child_id": 11,
                       "changes": _changes
                     },
                     "action": "timesheet_#{action}"
                   }
                 ]
    }.to_json)
  end

  def construct_asset_webrequest_response(status)
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": {"id": 0, "name": 'Asset Workflow', "type": 19},
                     "timestamp": 1626078637258,
                     "object": {
                       "type": 'config_item',
                       "id": 99
                     },
                     "account_id": '7232360',
                     "content": {
                       "actor_name": "Asset Workflow",
                       "system_changes": [{
                         "id": 851,
                         "name": 'Test',
                         "properties": { "current_event_name": 'asset is created', "waiting_event_names": ['Web Request Response'] },
                         "changes": {
                           "webrequest": {
                             "node_name": 'Webrequest node 1',
                             "status": status
                           }
                         }
                       }]
                     },
                     "action": "config_item_update"
                   }
                 ]}.to_json)
  end

  def construct_asset_expression_response
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": {"id": 0, "name": "Asset Workflow", "type": 19},
                     "timestamp": 1632302778861,
                     "object": {
                       "type": 'config_item',
                       "id": 243
                     },
                     "account_id": '',
                     "content": {
                       "actor_name": "Asset Workflow",
                       "system_changes": [{
                         "id": 851,
                         "name": 'Expression',
                         "properties": {
                           "current_event_name":  'asset is created'
                         },
                         "changes": {
                           "expression": [{
                                            "node_name": 'Evaluate Expression',
                                            "status": true
                                          }]
                         }
                       }]
                     },
                     "action": "config_item_update"
                   }
                 ]
               }.to_json)
  end

  def construct_asset_orchestration_response(status)
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": {"id": 0, "name": "Asset Workflow", "type": 19},
                     "timestamp": 1632302778861,
                     "object": {
                       "type": 'config_item',
                       "id": 243
                     },
                     "account_id": '',
                     "content": {
                       "actor_name": "Asset Workflow",
                       "system_changes": [{id: 40089, name: "Orchestration apps", workspace_id: 2, properties: {current_event_name: "Managed by is changed from any to any "}, changes: {orchestration: {app_name: "Slack - Orch", app_action: "lookupUserByEmail", status: status}}}]
                     },
                     "action": "config_item_update"
                   }
                 ]
               }.to_json)
  end

  def construct_asset_timer_response(status)
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": {"id": 0, "name": "Asset Workflow", "type": 19},
                     "timestamp": 1632302778861,
                     "object": {
                       "type": 'config_item',
                       "id": 243
                     },
                     "account_id": '',
                     "content": {
                       "actor_name": "Asset Workflow",
                       "system_changes": [{id: 40086, name: "Multistage - New", workspace_id: 2, properties: {current_event_name: "Asset is updated ", waiting_event_names: ["Timer Node"]}, changes: {location_id: {id: 69453, name: "China"}, timer: {node_name: "2023-11-23T12:56:11Z", status: status, reason: nil}}}]
                     },
                     "action": "config_item_update"
                   }
                 ]
               }.to_json)
  end

  def construct_webrequest_response(entity, type, event_name)
    JSON.parse({
             "links": [],
             "data": [
               {
                "actor": {"id": 0, "name": 'Test Workflow', "type": type},
                "timestamp": 1626078637258,
                "object": {
                  "type": entity,
                  "id": 99
                },
                "account_id": '7232360',
                "content": {
                  "actor_name": "#{entity} Workflow",
                  "system_changes": {
                    "id": 851,
                    "name": 'Test',
                    "properties": { "current_event_name": event_name, "waiting_event_names": ['Web Request Response'] },
                    "changes": {
                      "webrequest": {
                        "node_name": 'Webrequest node 1',
                        "status": true
                      }
                    }
                  }
                },
                "action": "#{entity}_update"
               }
             ]}.to_json)
  end

  def construct_expression_response(entity, type, event_name)
        JSON.parse({
                 "links": [],
                 "data": [
                   {
                    "actor": {"id": 0, "name": "Ticket Workflow", "type": type},
                    "timestamp": 1632302778861,
                    "object": {
                      "type": entity,
                      "id": 243
                    },
                    "account_id": '',
                    "content": {
                      "actor_name": "#{entity} Workflow",
                      "system_changes": {
                        "id": 851,
                        "name": 'Expression',
                        "properties": {
                          "current_event_name":  event_name
                        },
                        "changes": {
                          "expression": [{
                            "node_name": 'Evaluate Expression',
                            "status": true
                          }]
                        }
                      }
                    },
                    "action": "#{entity}_update"
                   }
                 ]
               }.to_json)
  end

  def construct_send_email_to(module_name, changes = send_email_changes)
    JSON.parse({
      "links": [],
      "data": [
              {
                "actor": {
                "id": 0, "name": "#{module_name.titleize} Workflow", "type": module_name.eql?('ticket') ? 14 : 16},
                "timestamp": 1639037018599,
                "object": {
                  "type": "#{module_name}",
                  "id": 4
                },
                "account_id": "1599888099",
                "content": {
                  "actor_name": "#{module_name} Workflow",
                  "system_changes": {
                    "id": 49, "name": "activities",
                    "properties": { "current_event_name": "#{module_name.titleize} is updated "},
                    changes: changes
                  }
                }, action: "#{module_name}_update"
              }]
    }.to_json)
  end

  def asset_wf_email_changes(key)
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": {
                       "id": 0, "name": "Asset Workflow", "type": 19 },
                     "timestamp": 1639037018599,
                     "object": {
                       "type": "config_item",
                       "id": 4
                     },
                     "account_id": "1599888099",
                     "content": {
                       "actor_name": "Asset Workflow",
                       "system_changes": [{
                         "id": 49, "name": "activities",
                         "properties": { "current_event_name": "asset is updated "},
                         changes: asset_email_changes(key)
                       }]
                     }, action: "config_item_update"
                   }]
               }.to_json)
  end

  def send_email_changes
    {
      "send_email_to": [{ "users": [
        { id: 26,
          name: 'User1',
          email: 'user1@gmail.com'
        }],
                          cc_emails: nil,
                          requester_groups: nil,
                          agent_groups: nil,
                          cabs: []
                        },
                        { users: nil,
                          cc_emails: {
                            tkt_cc: ["user1 <user1@gmail.com>", "user2 <user2@yopmail.com>"],
                            reply_cc: [],
                            cc_emails: []
                          },
                          requester_groups: nil,
                          agent_groups: nil,
                          cabs: []
                        }]
    }
  end

  def asset_email_changes(key)
    if key.eql?('send_email_to')
      send_email_changes
    else
      asset_wf_email_hsh(key)
    end
  end

  def asset_wf_email_hsh(key)
    {
      "#{key}": [
        { id: 26,
          name: 'User1',
          email: 'user1@gmail.com'
        }]
    }
  end

  def send_approval_email_content
    {
      send_approval_mail: [
        {
          id: 12,
          name: 'Bryan'
        },
        {
          id: 11,
          name: 'Paul'
        }
      ]
    }
  end

  def send_approval_email_content_with_approval_type
    res = send_approval_email_content
    res[:send_approval_mail].push({
                                    approval_type: 3
                                  })
    res
  end

  def construct_relationship_activity_response(_content, action)
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": 475
                     },
                     "account_id": '1',
                     "content": _content,
                     "action": "cmdb_relationship_#{action}"
                   }
                 ]
               }.to_json)
  end

   def construct_application_installation_activity_response(_content, action)
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": 475
                     },
                     "account_id": '1',
                     "content": _content,
                     "action": "cmdb_application_installation_#{action}"
                   }
                 ]
               }.to_json)
   end

  def construct_config_item_activity_response(_content, action, asset_display_id = 475)
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": asset_display_id
                     },
                     "account_id": Account.current.id,
                     "content": _content,
                     "action": "config_item_#{action}"
                   }
                 ]
               }.to_json)
  end

  def construct_config_item_activity_response_with_actor(_content, action, actor, asset_display_id = 475)
    _content[:actor_name] = actor[:name]
    JSON.parse({
                 "links": [],
                 "data": [
                   {
                     "actor": { "id": actor[:id], "name": actor[:name], "type": actor[:type] },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": asset_display_id
                     },
                     "account_id": Account.current.id,
                     "content": _content,
                     "action": "config_item_#{action}"
                   }
                 ]
               }.to_json)
  end

  def config_item_activity_response_with_start_token(_content, action, asset_display_id = 475)
    JSON.parse({
                 "links": [
                    {
                      "rel": 'next',
                      "href": "#{FreshpipeServiceConfig[:consumers][:activity_serv][:url]}/#{@account.id}/asset/#{asset_display_id}?since=13213432444300&start_token=1710048115504742165",
                      "type": 'GET'
                    }
                 ],
                 "data": [
                   {
                     "actor": { "id": @agent.id, "name": @agent.name, "type": '0' },
                     "timestamp": 3.days.ago.to_f,
                     "object": {
                       "type": get_module_name.to_s,
                       "id": asset_display_id
                     },
                     "account_id": Account.current.id,
                     "content": _content,
                     "action": "config_item_#{action}"
                   }
                 ]
    }.to_json)
  end

  def timesheet_create_changes
    {
      'executed_at': [nil, '2019-03-18T00:00:00+05:30'],
      'user_id': [nil, 9],
      'user_name': 'Rachel',
      'billable': [nil, true],
      'hours': '11:12',
      'note': 'This is a test note content'
    }
  end

  def timeentry_create_changes
    timesheet_create_changes.merge(
      'status': [nil, 'DRAFT'],
      'work_type': [nil, 'Remote Support']
    )
  end

  def timesheet_update_changes
    {
      "time_spent": [ 40320, 47580 ],
      "hours": '13:13',
      "executed_at": [ '2019-03-18T00:00:00+05:30']
    }
  end

  def timeentry_update_changes
    timesheet_update_changes.merge(
      'status': [1, 2],
      'work_type': ['Remote Support', 'Onsite'],
      'end_time': [nil, '2019-03-18T00:00:00+05:30']
    )
  end

  def timesheet_update_changes_no_exec
    {
      "time_spent": [ 40320, 47580 ],
      "hours": ['11:11', '13:13']
    }
  end

  def timesheet_update_changes_no_hours
    {
      "time_spent": [ 40320, 47580 ],
      "executed_at": [ '2019-03-18T00:00:00+05:30']
    }
  end

  def timesheet_update_changes_with_task
    {
      'billable': [nil, true],
      'work_type': ['Remote Support', 'Onsite'],
      'it_task_id': [123, 456],
      'task_name': ['Sample Task', 'Update the server config'],
      'task_display_id': %w(TSK-1 TSK-2)
    }
  end

  def timesheet_create_changes_with_task
    timesheet_create_changes.merge(
      'it_task_id': [nil, 456],
      'task_name': [nil, 'Update the server config'],
      'task_display_id': [nil, 'TSK-2']
    )
  end

  def timesheet_create_changes_with_task_without_array
    timesheet_create_changes.merge(
      'it_task_id': [nil, 456],
      'task_name': 'Update the server config',
      'task_display_id': 'TSK-2'
    )
  end

  def timesheet_create_changes_no_exec
    {
      "user_id": [ nil, 9 ],
      "hours": ['11:12', '11:12'],
      "user_name": 'Rachel',
      "billable": [nil, true],
      "note": 'This is a test note content'
    }
  end

  def timesheet_create_changes_no_hours
    {
      "executed_at": [ nil, '2019-03-18T00:00:00+05:30' ],
      "user_id": [ nil, 9 ],
      "user_name": 'Rachel',
      "billable": [nil, true],
      "note": 'This is a test note content'
    }
  end

  def application_installation_create_content
   {
      "actor_name": 'Support',
      "changes": {
        "id": [ nil, 6 ],
        "application_id": [ nil, 12 ],
        "config_item_id": [ nil, 10 ],
        "application_version": [ nil, '2.0.0' ],
        "installed_date": [ nil, '2021-11-05T19:48:33+05:30' ],
        "installation_path": [ nil, '/Applications/Utilities/Activity Monitor.app' ],
        "source": [ nil, 1 ],
        "first_used": [ nil, "2021-11-05T19:48:33+05:30" ]
      },
      "system_changes": [],
      "application_id": 12,
      "application_version": '2.0.0',
      "application_name": 'Freshservice',
      "application_user_id": 2,
      "application_manufacturer_id": 11,
      "application_category": 'ITSM',
      "config_item_id": 10,
      "config_item_display_id": 400,
      "config_item_name": "Asset error creation report"
    }
  end

  def application_installation_create_content_without_version
   {
      "actor_name": 'Support',
      "changes": {
        "id": [ nil, 6 ],
        "application_id": [ nil, 12 ],
        "config_item_id": [ nil, 10 ],
        "installed_date": [ nil, '2021-11-05T19:48:33+05:30' ],
        "installation_path": [ nil, '/Applications/Utilities/Activity Monitor.app' ],
        "source": [ nil, 1 ],
        "first_used": [ nil, "2021-11-05T19:48:33+05:30" ]
      },
      "system_changes": [],
      "application_id": 12,
      "application_name": 'Freshservice',
      "application_user_id": 2,
      "application_manufacturer_id": 11,
      "application_category": 'ITSM',
      "config_item_id": 10,
      "config_item_display_id": 400,
      "config_item_name": "Asset error creation report"
    }
  end

  def application_installation_update_content
    {
      "actor_name": 'Support',
      "id": 6,
      "application_version": '3.0.0',
      "application_id": 11,
      "application_name": 'Freshservice',
      "config_item_id": 10,
      "config_item_display_id": 400,
      "config_item_name": 'Asset error creation report',
      "changes": {
        "application_version": [ '2.0.0', '3.0.0' ]
      },
      "system_changes": [ ]
    }
  end

  def application_installation_update_content_without_version
    {
      "actor_name": 'Support',
      "id": 6,
      "application_id": 11,
      "application_name": 'Freshservice',
      "config_item_id": 10,
      "config_item_display_id": 400,
      "config_item_name": 'Asset error creation report',
      "changes": { },
      "system_changes": [ ]
    }
  end

  def application_installation_destroy_content
    {
      "actor_name": 'Support',
      "changes": { },
      "system_changes": [ ],
      "id": 6,
      "application_version": '3.0.0',
      "application_id": 11,
      "application_name": "Freshservice",
      "application_user_id": 2,
      "config_item_id": 10,
      "config_item_display_id": 400,
      "config_item_name": 'Asset error creation report'
    }
  end

  def application_installation_destroy_content_without_version
    {
      "actor_name": 'Support',
      "changes": { },
      "system_changes": [ ],
      "id": 6,
      "application_version": '3.0.0',
      "application_id": 11,
      "application_name": "Freshservice",
      "application_user_id": 2,
      "config_item_id": 10,
      "config_item_display_id": 400,
      "config_item_name": 'Asset error creation report'
    }
  end

  def relationship_primary_create_content
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "secondary_id": [nil, 2],
        "secondary_type": [nil, 'User'],
        "relationship_id": [nil, 8],
        "primary_id": [nil, 3],
        "primary_type": [nil, 'Cmdb::ConfigItem'],
        "created_at": [nil, '2021-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2021-08-23T14:53:32+05:30'],
        "id": [nil, 97]
      },
      "system_changes": [],
      "primary_display_id": 475,
      "primary_name": 'Logitech Mouse',
      "secondary_name": 'Andrea',
      "downstream_relation": 'Submitted By',
      "upstream_relation": 'Submits'
    }
  end

  def relationship_secondary_create_content
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "primary_id": [nil, 7],
        "primary_type": [nil, 'User'],
        "relationship_id": [nil, 5],
        "secondary_id": [nil, 3],
        "secondary_type": [nil, 'Cmdb::ConfigItem'],
        "created_at": [nil, '2021-08-23T15:01:15+05:30'],
        "updated_at": [nil, '2021-08-23T15:01:15+05:30'],
        "id": [nil, 98]
      },
      "system_changes": [],
      "primary_name": 'Andrae',
      "secondary_display_id": 475,
      "secondary_name": 'Logitech Mouse',
      "downstream_relation": 'Connected by',
      "upstream_relation": 'Connected to'
    }
  end

  def relationship_create_content_application_secondary
    {
      "downstream_relation": 'Depends On',
      "system_changes": [],
      "changes":
        {
          "secondary_id": [nil, 460],
          "relationship_id": [nil, 25],
          "primary_id": [nil, 4],
          "secondary_type": [nil, 'Cmdb::ConfigItem'],
          "id": [nil, 7],
          "account_id": [nil, 1],
          "created_at": [nil, '2022-01-28T14:00:37+05:30'],
          "updated_at": [nil, '2022-01-28T14:00:37+05:30'],
          "primary_type": [nil, 'Cmdb::Application']
        },
      "actor_name": 'System',
      "upstream_relation": 'Used By',
      "secondary_name": "Andrea's Laptop",
      "primary_name": 'Freshservice',
      "secondary_display_id": 1
    }
  end

  def relationship_application_destroy_content
    {
      "actor_name": 'Support',
      "changes": {},
      "system_changes": [],
      "primary_id": 3,
      "secondary_id": 5,
      "primary_type": 'Cmdb::ConfigItem',
      "secondary_type": 'Cmdb::Application',
      "primary_name": 'Logitech Mouse',
      "primary_display_id": 475,
      "secondary_name": 'Freshservice',
      "downstream_relation": 'Used By',
      "upstream_relation": 'Depends On'
    }
  end

  def old_relationship_create_content
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "primary_id": [nil, 3],
        "primary_type": [nil, 'Cmdb::ConfigItem'],
        "created_at": [nil, '2021-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2021-08-23T14:53:32+05:30']
      },
      "system_changes": [],
      "primary_display_id": 475,
      "primary_name": 'Logitech Mouse',
      "downstream_relation": 'Submitted By'
    }
  end

  def relationship_primary_destroy_content
    {
      "actor_name": 'Support',
      "changes": {},
      "system_changes": [],
      "primary_id": 3,
      "secondary_id": 5,
      "primary_type": 'Cmdb::ConfigItem',
      "secondary_type": 'Agent',
      "primary_name": 'Logitech Mouse',
      "primary_display_id": 475,
      "secondary_name": 'Jack',
      "downstream_relation": 'Supported By',
      "upstream_relation": 'Supports'
    }
  end

  def relationship_secondary_destroy_content
    {
      "actor_name": 'Support',
      "changes": { },
      "system_changes": [ ],
      "primary_id": 7,
      "secondary_id": 3,
      "primary_type": 'User',
      "secondary_type": 'Cmdb::ConfigItem',
      "primary_name": 'Andrae',
      "secondary_name": 'Logitech Mouse',
      "secondary_display_id": 475,
      "downstream_relation": 'Connected by',
      "upstream_relation": 'Connected to'
    }
  end

  def old_relationship_destroy_content
    {
      "actor_name": 'Support',
      "changes": {},
      "system_changes": [],
      "primary_id": 3,
      "primary_type": 'Cmdb::ConfigItem',
      "primary_name": 'Logitech Mouse',
      "primary_display_id": 475,
      "downstream_relation": 'Supported By'
    }
  end

  def software_asset_associated_content
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2021-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2021-08-23T14:53:32+05:30'],
        "software_asset": { "associated": { "id": 82, "name": "Logitech Mouse"}}
      },
      "system_changes": []
    }
  end

  def software_asset_dissociated_content
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2021-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2021-08-23T14:53:32+05:30'],
        "software_asset": { "dissociated": { "id": 82, "name": "Logitech Mouse"}}
      },
      "system_changes": []
    }
  end

  def software_asset_association_deleted_content
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2021-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2021-08-23T14:53:32+05:30'],
        "software_asset": { "deleted": { "id": 82, "name": "Logitech Mouse"}}
      },
      "system_changes": []
    }
  end

  def location_activity_content
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2021-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2021-08-23T14:53:32+05:30'],
        "location_name": ['*', 'India']
      },
      "system_changes": []
    }
  end

  def department_activity_content
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2021-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2021-08-23T14:53:32+05:30'],
        "department_id": ['*', 1],
        "department_name": ['*', 'Customer Support']
      },
      "system_changes": []
    }
  end

  def asset_default_fields_activity(key, changed_value)
    response = {
      "actor_name": 'System',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2023-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2023-08-23T14:53:32+05:30'],
      },
      "system_changes": []
    }.with_indifferent_access
    response['changes'].merge!( {"#{key}": ['*', changed_value] } )
    response
  end

  def asset_assignment_fields_update_activity(field_name, changed_value, changed_value_id )
    response = {
      "actor_name": 'System',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2023-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2023-08-23T14:53:32+05:30'],
      },
      "system_changes": []
    }.with_indifferent_access
    field_id = field_name.gsub('_name', '_id')
    response['changes'].merge!( {
      field_name => ["test_data", changed_value],
      field_id => [1, changed_value_id]
    })
    response
  end

  def asset_wf_special_actions_activity
    response = {
      "actor_name": 'System',
      "changes": {},
      "system_changes": []
    }.with_indifferent_access
    response['system_changes'] = [{id: 40092, name: "Remove software installation", workspace_id: 2, properties: {current_event_name: "Department is updated "}, changes: {disable_asset_discovery: {name: "disable_asset_discovery"}, location_id: {id: 69453, name: "China"}, remove_software_associations: {name: "remove_software_associations"}}}]
    response
  end

  def asset_fields_workflow_activity(deleted_entity = false)
    response = {
      "actor_name": 'System',
      "changes": {},
      "system_changes": []
    }.with_indifferent_access
    response['system_changes'] = [
      {
        "changes": {
          "department_id": {
            "id": 27043,
            "name": "Finance"
          },
          "location_id": {
            "id": 27043,
            "name": (deleted_entity ? "none" : "India")
          },
          "impact": {
            "name": "impact",
            "value": "3"
          },
          "end_of_life": {
            "name": "end_of_life",
            "value": '2023-08-23'
          },
          "assigned_on": {
            "name": "assigned_on",
            "value": '2023-08-23T00:00:00+05:30'
          },
          "workspace_id": {
            "name": "workspace_id",
            "value": (deleted_entity ? "34567833" : "3")
          },
          "type_fields": [
            {
              "field_type": "custom_dropdown",
              "name": "asset_state_68901",
              "setter": "custom_field",
              "value": "6"
            },
            {
              "field_type": "custom_dropdown",
              "name": "test_custom_68901",
              "setter": "custom_field",
              "value": "6"
            }
          ]
        },
        "id": 39896,
        "name": "Workflow 1",
        "properties": {
          "current_event_name": "Asset is updated "
        },
        "workspace_id": 3
      }
    ]
    response
  end

  def asset_wf_webhook_activities(start_webhook = false, status = 'failure')
    response = {
      "actor_name": 'System',
      "changes": {},
      "system_changes": []
    }.with_indifferent_access
    response[:system_changes] = [{id: 40095, name: "Trigger webhook", workspace_id: 2, properties: {current_event_name: ""}}]
    if start_webhook
      response[:system_changes].first.merge!(changes: {trigger_webhook: 1})
    else
      response[:system_changes].first.merge!(webhook_v2_properties: {action_node_label: "Trigger webhook ", webhook_result: status, webhook_retry_interval: 3, attempt_no: 1})
    end
    response
  end

  def asset_type_fields_activity(values)
    response = {
      "actor_name": 'System',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2023-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2023-08-23T14:53:32+05:30'],
      },
      "system_changes": []
    }.with_indifferent_access
    response['changes'].merge!( {type_fields: type_fields_hash(values) } )
    response
  end

  def asset_custom_type_fields_activity(values)
    response = {
      "actor_name": 'System',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2023-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2023-08-23T14:53:32+05:30'],
      },
      "system_changes": []
    }.with_indifferent_access
    response['changes'].merge!( {type_fields: values } )
    response
  end

  def asset_fields_workflow_type_fields_activity
    response = {
      "actor_name": 'System',
      "changes": {},
      "system_changes": []
    }.with_indifferent_access
    response['system_changes'] = [
      {
        "changes": {
          "type_fields": [
            {
              "field_type": "custom_date",
              "name": "漢字_",
              "setter": "custom_field",
              "value": '2023-11-24T00:00:00+05:30'
            }
          ]
        },
        "id": 39896,
        "name": "Workflow 1",
        "properties": {
          "current_event_name": "Asset is updated "
        },
        "workspace_id": 3
      }
    ]
    response
  end

  def type_fields_hash(values)
    hardware_id = Cmdb::CiType.hardware.id
    computer_id = Cmdb::CiType.computer.id
    {
     "product_#{hardware_id}":["*", [7, values[:product_id]]],
     "vendor_#{hardware_id}":["*", [nil, values[:vendor_id]]],
     "cost_#{hardware_id}":["*", [nil, values[:cost]]],
     "domain_#{hardware_id}":["*", [nil, values[:domain]]],
     "asset_state_#{hardware_id}":["*", [3, values[:asset_state]]],
     "last_audit_date_#{hardware_id}": ['*', ['*', values[:last_audit_date]]],
     "cloud_last_audit_date_#{hardware_id}": ['*', ['*', values[:cloud_last_audit_date]]],
     "serial_number_#{hardware_id}": ["*", ["test", values[:serial_number]]],
     "os_#{computer_id}":["*", ["Microsoft Windows Server 2016 Standard", values[:os]]],
     "memory_#{computer_id}":["*", ["6.0", values[:memory]]],
     "cpu_speed_#{computer_id}":["*", ["2.4", values[:cpu_speed]]],
     "computer_ip_address_#{computer_id}": ["*", ["192.168.145.145", values[:computer_ip_address]]],
     "system_oid_32":["*", ["*", values[:system_oid]]],
      "sla_22":["*", ["*", values[:sla]]],
      "warranty_33":["*", ["*", values[:warranty]]],
      "aws_region_22":["*", ["*", values[:aws_region]]],
      "aws_account_12":["*", ["*", values[:aws_account]]],
      "health_22":["*", ["*", values[:health]]]

    }
  end

  def tpcr_association_asset_activity(mod, id, subject, action)
    {
      "actor_name": 'System',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2023-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2023-08-23T14:53:32+05:30'],
        "#{mod}": {
            "#{action}": {
              id: "#{id}",
              display_id: "#{id}",
              subject: "#{subject}"
           }
        },
      "system_changes": []
      }
    }
  end

  def asset_discovery_disabled_activity
    {
      "actor_name": 'System',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2023-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2023-08-23T14:53:32+05:30'],
        "is_discovery_enabled": [true, false]
      },
      "system_changes": []
    }
  end

  def asset_discovery_enabled_activity
    {
      "actor_name": 'System',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2023-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2023-08-23T14:53:32+05:30'],
        "is_discovery_enabled": [false, true]
      },
      "system_changes": []
    }
  end

  def asset_create_activity_content(config_item = nil)
    if config_item.nil? # for testing transformer alone with hardcorded data.
      {
        "actor_name": 'Support',
        "changes": {
          "account_id": [nil, 1],
          "created_at": [nil, '2021-08-23T14:53:32+05:30'],
          "updated_at": [nil, '2021-08-23T14:53:32+05:30'],
          "name": ['*', 'Logitech Mouse'],
          "asset_tag": [nil, 'test'],
          "display_id": [nil, 10]
        },
        "system_changes": []
      }
    else
      {
        "actor_name": 'Support',
        "changes": {
         "account_id": [nil, Account.current.id],
         "created_at": [nil, config_item.created_at],
         "updated_at": [nil, config_item.updated_at],
         "name": ['*', config_item.name],
         "display_id": [nil, config_item.display_id],
         "asset_tag": [nil, config_item.asset_tag]
        },
      "system_changes": []
      }
    end
  end

  def asset_create_activity_content_with_eol(config_item = nil)
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2021-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2021-08-23T14:53:32+05:30'],
        "name": ['*', 'Logitech Mouse'],
        "end_of_life": [nil, '2022-06-15'],
        "display_id": [nil, 10]
      },
      "system_changes": []
    }
  end

  def asset_update_activity_content_with_eol(config_item = nil)
    {
      "actor_name": 'Support',
      "changes": {
        "end_of_life": %w[2022-06-15 2023-06-22]
      },
      "system_changes": []
    }
  end

  def asset_create_activity_content_with_workspace(config_item = nil, workspace_id: nil)
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2021-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2021-08-23T14:53:32+05:30'],
        "name": ['*', 'Logitech Mouse'],
        "workspace_id": [nil, workspace_id || Workspace.primary_workspace&.display_id],
        "display_id": [nil, 10]
      },
      "system_changes": []
    }
  end

  def asset_update_activity_content_with_workspace(config_item = nil, workspace_id: nil)
    {
      "actor_name": 'Support',
      "changes": {
        "workspace_id": [Workspace.primary_workspace&.display_id, workspace_id || @account.workspaces&.last&.display_id]
      },
      "system_changes": []
    }
  end

  def asset_empty_activity_content
    {
      "actor_name": 'Support',
      "changes": {},
      "system_changes": []
    }
  end

  def asset_create_activity_with_additional_data_content
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2021-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2021-08-23T14:53:32+05:30'],
        "name": ['*', 'Logitech Mouse'],
        "display_id": [nil, 10],
        "asset_tag": ['*', '#Asset 12']
      },
      "system_changes": []
    }
  end

  def timesheet_custom_field_changes
    timesheet_update_changes.merge({ custom_fields: { 'customfield1' => ['*', 123], 'customfield2' => ['*', 456.78], 'customfield3' => [ '*', 'modified field'] }})
  end

  def timesheet_start_timer
    {
      "timer_running": [ true, false ],
      "executed_at": [ nil, '2019-03-19T00:00:00+05:30' ],
      "user_id": [ nil, 9 ],
      "user_name": 'Rachel'
    }
  end

  def timesheet_stop_timer
    {
      "timer_running": [ false, true ],
      "executed_at": [ nil, '2019-03-19T00:00:00+05:30' ],
      "user_id": [ nil, 9 ],
      "user_name": 'Rachel'
    }
  end

  def health_update_activity(services_ci_id)
    {
      "actor_name": 'Support',
      "changes": {
        "account_id": [nil, 1],
        "created_at": [nil, '2021-08-23T14:53:32+05:30'],
        "updated_at": [nil, '2021-08-23T14:53:32+05:30'],
        "type_fields": { "health_#{services_ci_id}": [nil, [1, 2]] }
      },
      "system_changes": []
    }
  end

  def impct_service_added_to_ticket
    {
      "services": {
        "added": [ { "id": 1, "name": 'Business service' } ]
      }
    }
  end

  def non_impct_service_added_to_ticket
    {
      "assets": {
        "added": [ { "id": 1, "name": 'Business service' } ]
      }
    }
  end

  def impct_service_removed_from_ticket
    {
      "services": {
        "removed": { "id": 1, "name": 'Business service' }
      }
    }
  end

  def approvals_cancelled_through_workflow
    {
      'links': [],
      'data': [
        {
          'actor': {
            'id': 18461,
            'name': 'System',
            'type': 0
          },
          'timestamp': 1717502261671,
          'object': {
            'type': 'change',
            'id': 3
          },
          'account_id': '4101801123',
          'content': {
            'actor_name': 'System',
            'child_id': 2001,
            'changes': {
              'state': %w[* Cancelled],
              'change_status_token': %w[* cancelled],
              'change': {
                'approval_status': %w[* approved]
              },
              'member_name': [
                '*',
                'John Doe'
              ],
              'member_id': [
                0,
                1846320
              ],
              'updated_at': %w[2024-06-04T06:54:06-04:00 2024-06-04T07:57:41-04:00],
              'approval_status': [
                0,
                3
              ],
              'update_through_workflow': true
            },
            'system_changes': []
          },
          'action': 'approval_update'
        }
      ]
    }.deep_stringify_keys!
  end

  def approval_update_through_workflow_activity
    {
      'links': [],
      'data': [
        {
          'actor': {
            'id': 0,
            'name': 'Change Workflow',
            'type': 16
          },
          'timestamp': 1717502261656,
          'object': {
            'type': 'change',
            'id': 3
          },
          'account_id': '4101801567',
          'content': {
            'changes': {
              'approval_status': [
                '*',
                {
                  'id': 1,
                  'name': 'Approved'
                }
              ],
              'updated_at': %w[2024-06-04T07:57:40-04:00 2024-06-04T07:57:41-04:00]
            },
            'actor_name': 'Change Workflow',
            'system_changes': {
              'name': 'Test Audit logs',
              'changes': {
                'approval_status': {
                  'id': '1',
                  'name': 'Approved'
                },
                'system_cancelled_approvals': [
                  {
                    'member_name': [nil, 'John Doe'],
                    'member_id': [nil, 11]
                  },
                  {
                    'member_name': [nil, 'Jane Doe'],
                    'member_id': [nil, 12]
                  }
                ]
              },
              'id': 19893,
              'properties': {
                'current_event_name': 'Risk is changed from any to any '
              },
              'workspace_id': 2
            }
          },
          'action': 'change_update'
        }] }.deep_stringify_keys!
  end

  def get_module_name
    raise StandardError.new("get_module_name method not defined in #{self.class.name}")
  end

  def activity_transformer
    case get_module_name
    when :ticket
      ActivitiesLog::Transformers::TicketTransformer
    when :problem
      ActivitiesLog::Transformers::ProblemTransformer
    when :change
      ActivitiesLog::Transformers::ChangeTransformer
    when :asset
      ActivitiesLog::Transformers::AssetTransformer
    end
  end

  def transformed?(response, value, sub_content_val = nil)
    transformed = activity_transformer.new(response).transform
    content = transformed[0][:content]
    sub_content = transformed[0][:sub_contents]
    expect(content).to include(value)
    expect(sub_content).to eq(sub_content_val) if sub_content_val.present?
  end

  def actor_transformed?(response, value, position = 0)
    transformed = activity_transformer.new(response).transform
    actor = transformed[position][:actor][:name]
    expect(actor).to eq(value)
  end

  def actor_id_transformed?(response, value, position = 0)
    transformed = activity_transformer.new(response).transform
    actor = transformed[position][:actor][:id]
    expect(actor).to eq(value)
  end

  def system_transformed?(response, value = nil, sub_content_val = nil)
    transformed = activity_transformer.new(response).transform
    expect(transformed).not_to be_nil
    expect(transformed).not_to be_empty
    sub_content = transformed[0][:sub_contents]
    expect(sub_content).to eq(sub_content_val) if sub_content_val.present?
  end

  def system_actor
    { 'id': '0', 'name': 'System', 'type': 1 }
  end

  def agent_actor
    { 'id': @agent.id, 'name': @agent.name, 'type': 0 }
  end
end
