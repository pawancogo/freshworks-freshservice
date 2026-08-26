# frozen_string_literal: true
module ActivitiesLog::Transformers::OcsActivitiesHelper
  def construct_ocs_activity_response(actor, content, payload_type)
    {
     'links' => [],
     'data' => [
       {
         'actor' => actor,
         'timestamp' => 3.days.ago.to_f,
         'object' => { 'type' => 'ticket', 'id' => 1 },
         'account_id' => '1',
         'content' => content,
         'payload_type' => payload_type
       }
     ]
    }
  end

  def construct_ocs_notification_log_create(channel, stakeholder: false, mobile: nil, phone: nil)
    content = {
     "actor_name": system_actor[:name],
     "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": 1, "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969', "stakeholder_notification": false },
     "properties": {
        "notification_status": {"id":  1, "name": 'Started'},
        "id": '65ff1813-40c9-45d7-8f21-46b0de32635',
        "level": 1,
        "position": 1,
        "iteration": 1,
        "account_id": 1,
        "channel": {"id":  channel, "name": 'channel'},
        "notifier_id": 99,
        "ticket_display_id": 109
      },
     "associations": {
      "schedule": { "id": 119, "name": 'Test Schedule' },
      "shift": { "id": 129, "name": 'Test Shift' },
      "notifier": { "id": '99', "name": 'Xavi Alonso', "phone": phone, "email": 'xavi@xyz.com', "mobile": mobile, "stakeholder": stakeholder }
    },
     "changes": { "notification_status": [nil, {"id":  1, "name": 'Started'}], "id": [nil, '65ff1813-40c9-45d7-8f21-46b0de32635'],
        "level": [nil, 1], "position": [nil, 1], "iteration": [nil, 1],
        "account_id": [nil, 1], "channel": [nil, {"id":  channel, "name": 'channel'}],  "notifier_id": [nil, 99], "ticket_display_id": [nil, 109]
    }
  }
    construct_ocs_activity_response(system_actor, content, 'notification_log_create')
  end

  def construct_ocs_notification_log_agent_create_sms(channel, mobile: nil, phone: nil)
    content = {
      "actor_name": system_actor[:name],
      "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": 1, "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969', "stakeholder_notification": false },
      "properties": {
        "notification_status": { "id": 1, "name": 'Started' },
        "id": '65ff1813-40c9-45d7-8f21-46b0de32635',
        "level": 1,
        "position": 1,
        "iteration": 1,
        "account_id": 1,
        "channel": { "id": channel, "name": 'sms' },
        "notifier_id": 99,
        "log_type": "agent",
        "ticket_display_id": 109
      },
      "associations": {
        "ticket": {
          "display_id": 109,
          "human_display_id": "INC-109",
          "id": 137041,
          "priority": 4,
          "subject": "dgfhejkl;luykjhg"
        },
        "notifier": { "id": '99', "name": 'Xavi Alonso', "phone": phone, "email": 'xavi@xyz.com', "mobile": mobile, "stakeholder": false }
      },
      "changes": { "notification_status": [nil, { "id": 1, "name": 'Started' }], "id": [nil, '65ff1813-40c9-45d7-8f21-46b0de32635'],
                   "level": [nil, 1], "position": [nil, 1], "iteration": [nil, 1],
                   "account_id": [nil, 1], "channel": [nil, { "id": channel, "name": 'channel' }], "notifier_id": [nil, 99], "ticket_display_id": [nil, 109]
      }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_log_create')
  end

  def construct_ocs_notification_log_agent_create_phone(channel, mobile: nil, phone: nil)
    content = {
      "actor_name": system_actor[:name],
      "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": 1, "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969'},
      "properties": {
        "notification_status": { "id": 1, "name": 'Started' },
        "id": '65ff1813-40c9-45d7-8f21-46b0de32635',
        "level": 1,
        "account_id": 1,
        "channel": { "id": channel, "name": 'channel' },
        "notifier_id": 99,
        "ticket_display_id": 109,
        "log_type": "agent"
      },
      "associations": {
        "ticket": {
          "display_id": 109,
          "human_display_id": "INC-109",
          "id": 137041,
          "priority": 4,
          "subject": "dgfhejkl;luykjhg"
        },
        "notifier": { "id": '99', "name": 'Xavi Alonso', "phone": phone, "email": 'xavi@xyz.com', "mobile": mobile, "stakeholder": false }
      },
      "changes": { "notification_status": [nil, { "id": 1, "name": 'Started' }], "id": [nil, '65ff1813-40c9-45d7-8f21-46b0de32635'],
                   "level": [nil, 1], "position": [nil, 1], "iteration": [nil, 1],
                   "account_id": [nil, 1], "channel": [nil, { "id": channel, "name": 'channel' }], "notifier_id": [nil, 99], "ticket_display_id": [nil, 109]
      }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_log_create')
  end

  def construct_ocs_notification_log_agent_create_email(channel, mobile: nil, phone: nil)
    content = {
      "actor_name": system_actor[:name],
      "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": 1, "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969', "stakeholder_notification": false },
      "properties": {
        "notification_status": { "id": 1, "name": 'Started' },
        "id": '65ff1813-40c9-45d7-8f21-46b0de32635',
        "level": 1,
        "account_id": 1,
        "channel": { "id": channel, "name": 'email' },
        "notifier_id": 99,
        "ticket_display_id": 109,
        "log_type": "agent"
      },
      "associations": {
        "ticket": {
          "display_id": 109,
          "human_display_id": "INC-109",
          "id": 137041,
          "priority": 4,
          "subject": "dgfhejkl;luykjhg"
        },
        "notifier": { "id": '99', "name": 'Xavi Alonso', "phone": phone, "email": 'xavi@xyz.com', "mobile": mobile, "stakeholder": false }
      },
      "changes": { "notification_status": [nil, { "id": 1, "name": 'Started' }], "id": [nil, '65ff1813-40c9-45d7-8f21-46b0de32635'],
                   "level": [nil, 1], "position": [nil, 1], "iteration": [nil, 1],
                   "account_id": [nil, 1], "channel": [nil, { "id": channel, "name": 'channel' }], "notifier_id": [nil, 99], "ticket_display_id": [nil, 109]
      }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_log_create')
  end

  def construct_ocs_notification_log_agent_create_push_notification(channel, mobile: nil, phone: nil)
    content = {
      "actor_name": system_actor[:name],
      "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": 1, "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969'},
      "properties": {
        "notification_status": { "id": 1, "name": 'Started' },
        "id": '65ff1813-40c9-45d7-8f21-46b0de32635',
        "level": 1,
        "account_id": 1,
        "log_type": "agent",
        "channel": { "id": channel, "name": 'Push notification' },
        "notifier_id": 99,
        "ticket_display_id": 109
      },
      "event_info": {
        "actions": [
          {
            "action_key": "eyJhbGciOiJIUzI1NiJ9.eyJpc3MiOiJvbmNhbGxfcHVzaF9ub3RpZmljYXRpb24iLCJpYXQiOjE3MjkyNzMzMzYsImV4cCI6MTcyOTg3ODEzMiwiYWN0aW9uIjoiQWNrbm93bGVkZ2UiLCJub3RpZmljYXRpb25Mb2dLZXkiOiI1NTQ5MDoxNmMwOWQ0Yy1iNjg4LTQ2YmYtYWUyNy02NGQwZmQ5ZmRhMGIifQ.a9HMJd9BcYhq4hKV1CVv0rTUDvEAXnSyZzTudwIf2xc",
            "id": 2,
            "name": "Acknowledge",
            "url": "/api/_/oncall/notification-events/mobile"
          }
        ],
        "ip_address": "10.205.241.132",
        "message_uuid": "c81a9aab-6b38-4dd6-95af-e52e5de72790",
        "ocs_account_id": 342,
        "updated_at": "2024-10-18T17:42:16.069356212Z"
      },
      "associations": {
        "ticket": {
          "display_id": 109,
          "human_display_id": "INC-109",
          "id": 137041,
          "priority": 4,
          "subject": "dgfhejkl;luykjhg"
        },
        "notifier": { "id": '99', "name": 'Xavi Alonso', "phone": phone, "email": 'xavi@xyz.com', "mobile": mobile, "stakeholder": false }
      },
      "changes": { "notification_status": [nil, { "id": 1, "name": 'Started' }], "id": [nil, '65ff1813-40c9-45d7-8f21-46b0de32635'],
                   "level": [nil, 1],
                   "account_id": [nil, 1], "channel": [nil, { "id": channel, "name": 'channel' }], "notifier_id": [nil, 99], "ticket_display_id": [nil, 109]
      }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_log_create')
  end

  def construct_ocs_notification_log_create_activity_for_blocked_users(channel:, is_stakeholder:, mobile:, phone:, mins_until_unblock:, default_threshold:)
    content = {
      "actor_name": system_actor[:name],
      "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": 1, "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969', "stakeholder_notification": is_stakeholder,
                    "notification_blockage_info": construct_notification_blockage_event_info(
                      mins_until_unblock: mins_until_unblock,
                      default_threshold: default_threshold,
                      reason_id: nil,
                      reason_name: nil
                    )},
      "properties": {
         "notification_status": {"id":  18, "name": 'Blocked'},
         "id": '65ff1813-40c9-45d7-8f21-46b0de32635',
         "level": 1,
         "position": 1,
         "iteration": 1,
         "account_id": 1,
         "channel": {"id":  channel, "name": 'channel'},
         "notifier_id": 99,
         "ticket_display_id": 109
       },
      "associations": {
       "schedule": { "id": 119, "name": 'Test Schedule' },
       "shift": { "id": 129, "name": 'Test Shift' },
       "notifier": { "id": '99', "name": 'Xavi Alonso', "phone": phone, "email": 'xavi@xyz.com', "mobile": mobile, "stakeholder": is_stakeholder }
     },
      "changes": { "notification_status": [nil, {"id":  1, "name": 'Started'}], "id": [nil, '65ff1813-40c9-45d7-8f21-46b0de32635'],
         "level": [nil, 1], "position": [nil, 1], "iteration": [nil, 1],
         "account_id": [nil, 1], "channel": [nil, {"id":  channel, "name": 'channel'}],  "notifier_id": [nil, 99], "ticket_display_id": [nil, 109]
     }
   }
    construct_ocs_activity_response(system_actor, content, 'notification_log_create')
  end

  def construct_ocs_agent_notification_log_create_activity_for_blocked_users(channel:, is_stakeholder:, mobile:, phone:, mins_until_unblock:, default_threshold:, reason_id:, reason_name:, log_type: 'agent')
    content = {
      "actor_name": system_actor[:name],
      "event_info": { "ip_address": '127.0.0.1',
                      "ocs_account_id": 1,
                      "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969',
                      "stakeholder_notification": is_stakeholder,
                      "notification_blockage_info": construct_notification_blockage_event_info(mins_until_unblock: mins_until_unblock,
                                                                                               default_threshold: default_threshold,
                                                                                               reason_id: reason_id,
                                                                                               reason_name: reason_name),
                      "blocked_user": true },
      "properties": {
        "notification_status": { "id": 18, "name": 'blocked' },
        "id": '65ff1813-40c9-45d7-8f21-46b0de32635',
        "level": 1,
        "position": 1,
        "iteration": 1,
        "account_id": 1,
        "log_type": log_type,
        "channel": { "id": channel, "name": 'channel' },
        "notifier_id": 99,
        "ticket_display_id": 109
      },
      "associations": {
        "schedule": { "id": 119, "name": 'Test Schedule' },
        "shift": { "id": 129, "name": 'Test Shift' },
        "notifier": { "id": '99', "name": 'Xavi Alonso', "phone": phone, "email": 'xavi@xyz.com', "mobile": mobile, "stakeholder": is_stakeholder }
      },
      "changes": { "notification_status": [nil, { "id": 1, "name": 'Started' }], "id": [nil, '65ff1813-40c9-45d7-8f21-46b0de32635'],
                   "level": [nil, 1], "position": [nil, 1], "iteration": [nil, 1],
                   "account_id": [nil, 1], "channel": [nil, { "id": channel, "name": 'channel' }], "notifier_id": [nil, 99], "ticket_display_id": [nil, 109]
      }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_log_create')
  end

  def construct_notification_blockage_event_info(mins_until_unblock:, default_threshold:, reason_id:, reason_name:)
    {
      "mins_until_unblock" => mins_until_unblock,
      "default_threshold" => default_threshold
    }.tap do |info|
      info["reason"] = { "id" => reason_id, "name" => reason_name } if reason_id && reason_name
    end
  end

  def construct_ocs_notification_cycle_create
    content = {
     "actor_name": system_actor[:name],
     "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": 1, "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969' },
     "properties": {
      "incident_id": 109,
      "schedule_id": 119,
      "account_id": 1,
      "incident_display_id": 109, "incident_subject": 'Test Incident',
      "incident_priority": 2, "incident_human_display_id": '#INC-109',
      "start_time": 523285670.296733,
      "notification_status": { "id": 1, "name": 'Started' },
      "shift": { "id": 129, "level": 1 } },
     "associations": {
      "schedule": { "id": 1, "name": 'Freshservice' },
      "escalation_policy": { "id": 1, "name": 'Urgent EP' },
      "shift": { "id": 129, "name": 'NagiOS' },
      "notification_rule": {"id": 1} },
     "changes": {
        "incident_id": [nil, 109],
        "schedule_id": [nil, 119],
        "account_id": [ nil, 1],
        "incident_display_id": [nil, 109],
        "incident_subject": [nil, 'Test Incident'],
        "incident_priority": [nil, 2],
        "incident_human_display_id": [nil, '#INC-109'],
        "start_time": [nil, 523285670.296733],
        "shift": [nil, {"id": 129, "level": 1}],
        "notification_status": [nil, {"id": 129, "name": 'Started'}]
      }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_cycle_create')
  end

  def construct_ocs_notification_cycle_create_for_esm_accounts
    content = {
      "actor_name": system_actor[:name],
      "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": 1, "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969' },
      "properties": {
        "incident_id": 109,
        "schedule_id": 119,
        "account_id": 1,
        "incident_display_id": 109, "incident_subject": 'Test Incident',
        "incident_priority": 2, "incident_human_display_id": '#INC-109',
        "start_time": 523285670.296733,
        "notification_status": { "id": 1, "name": 'Started' },
        "shift": { "id": 129, "level": 1 } },
      "associations": {
        "schedule": { "id": 1, "name": 'Freshservice', "product_workspace_id": 2 },
        "shift": { "id": 129, "name": 'NagiOS' },
        "escalation_policy": { "id": 1, "name": 'Urgent EP' },
        "notification_rule": {"id": 1} },
      "changes": {
        "incident_id": [nil, 109],
        "schedule_id": [nil, 119],
        "account_id": [ nil, 1],
        "incident_display_id": [nil, 109],
        "incident_subject": [nil, 'Test Incident'],
        "incident_priority": [nil, 2],
        "incident_human_display_id": [nil, '#INC-109'],
        "start_time": [nil, 523285670.296733],
        "shift": [nil, {"id": 129, "level": 1}],
        "notification_status": [nil, {"id": 129, "name": 'Started'}]
      }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_cycle_create')
  end

  def construct_ocs_notification_cycle_agent_create_for_esm_accounts
    content = {
      "actor_name": system_actor[:name],
      "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": 1, "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969' },
      "properties": {
        "incident_id": 109,
        "schedule_id": 119,
        "account_id": 1,
        "incident_display_id": 109, "incident_subject": 'Test Incident',
        "incident_priority": 2, "incident_human_display_id": '#INC-109',
        "cycle_type": "agent",
        "start_time": 523285670.296733,
        "notification_status": { "id": 1, "name": 'Started' },
        "shift": { "id": 129, "level": 1 } },
      "associations": {
        "schedule": { "id": 1, "name": 'Freshservice', "product_workspace_id": 2 },
        "shift": { "id": 129, "name": 'NagiOS' },
        "escalation_policy": { "id": 1, "name": 'Urgent EP' },
        "notification_rule": { "id": 1 } },
      "changes": {
        "incident_id": [nil, 109],
        "schedule_id": [nil, 119],
        "account_id": [nil, 1],
        "incident_display_id": [nil, 109],
        "incident_subject": [nil, 'Test Incident'],
        "incident_priority": [nil, 2],
        "incident_human_display_id": [nil, '#INC-109'],
        "start_time": [nil, 523285670.296733],
        "shift": [nil, { "id": 129, "level": 1 }],
        "notification_status": [nil, { "id": 129, "name": 'Started' }]
      }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_cycle_create')
  end

  def construct_ocs_notification_log_agent_failed_update_error(actor, channel:, error_message: {}, phone: nil, mobile: nil, email: nil)
    content = {
     "actor_name": actor[:name],
     "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": '1', "notification_channel": { "id": channel, "name": 'Phone' }, "error_message": error_message },
     "properties": {
      "incident_id": 109,
      "schedule_id": 119,
      "account_id": 1,
      "channel": { "id": channel, "name": Ocs::ActivityTransformer.const_get('OCS_CHANNEL_TYPE_BY_ID')[channel] },
      "incident_display_id": 109,
      "incident_subject": 'Test Incident',
      "incident_priority": 2,
      "log_type": "agent",
      "incident_human_display_id": '#INC-109',
      "start_time": 523285670.296733,
      "notification_status": {"id":  12, "name": 'Failed'},
    },
     "associations": {
      "ticket": { "id": 109, "display_id": 109, "human_display_id": '#INC-109', "priority":  2, "subject": 'Test Incident' },
      "notifier": { "id": '99', "name": 'Xavi Alonso', "phone": phone, "email": email, "mobile": mobile, "stakeholder": false }
    },
     "changes": { "notification_status": [nil, {"id": 12, "name": 'Failed'}] }
    }
    construct_ocs_activity_response(actor, content, 'notification_log_create')
  end

  def construct_ocs_notification_cycle_update(status, actor, changes: {}, event_info: {}, level: 1)
    content = {
      "actor_name": actor[:name],
      "event_info": event_info.empty? ? { "ip_address": '127.0.0.1', "ocs_account_id": '1', "notification_channel": 'Web', "shift_id": 1 } : event_info,
      "properties": {
        "incident_id": 109,
        "schedule_id": 119,
        "account_id": 1,
        "incident_display_id": 109,
        "incident_subject": 'Test Incident',
        "incident_priority": 2,
        "incident_human_display_id": '#INC-109',
        "start_time": 523285670.296733,
        "notification_status": { "id": 1, "name": status },
        "shift": { "id": 129, "level": level }
      },
      "associations": {
        "schedule": { "id": 119, "name": 'Test Schedule', 'product_workspace_id': Workspace.primary_workspace_display_id },
        "shift": { "id": 129, "name": 'Test Shift' },
        "escalation_policy": { "id": 1, "name": 'Urgent EP' },
        "ticket": { "id": 109, "display_id": 109, "human_display_id": '#INC-109', "priority": 2, "subject": 'Test Incident' },
        "performer": { "id": '99', "name": 'Xavi Alonso', "phone": '9876543210', "email": 'xavi@xyz.com', "mobile": '6723475237', "stakeholder": false }
      },
      "changes": changes.empty? ? { "notification_status": [nil, { "id": 129, "name": status }] } : changes
    }
    construct_ocs_activity_response(actor, content, 'notification_cycle_update')
  end

  def construct_ocs_notification_cycle_update_agent(status, actor, changes: {}, event_info: {}, level: 1)
    content = {
      "actor_name": actor[:name],
      "event_info": event_info.empty? ? { "ip_address": '127.0.0.1', "ocs_account_id": '1', "notification_channel": 'Web', "shift_id": 1 } : event_info,
      "properties": {
        "incident_id": 109,
        "schedule_id": 119,
        "account_id": 1,
        "incident_display_id": 109,
        "incident_subject": 'Test Incident',
        "cycle_type": "agent",
        "incident_priority": 2,
        "incident_human_display_id": '#INC-109',
        "start_time": 523285670.296733,
        "notification_status": { "id": 1, "name": status },
        "shift": { "id": 129, "level": level }
      },
      "associations": {
        "ticket": { "id": 109, "display_id": 109, "human_display_id": '#INC-109', "priority": 2, "subject": 'Test Incident' },
        "performer": { "id": '99', "name": 'Xavi Alonso', "phone": '9876543210', "email": 'xavi@xyz.com', "mobile": '6723475237', "stakeholder": false }
      },
      "changes": changes.empty? ? { "notification_status": [nil, { "id": 129, "name": status }] } : changes
    }
    construct_ocs_activity_response(actor, content, 'notification_cycle_update')
  end

  def construct_ocs_notification_cycle_update_fail(status, actor, channel, error_message:, phone: nil, mobile: nil, email: nil)
    content = {
     "actor_name": actor[:name],
     "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": '1', "notification_channel": {"id": channel , "name":  'Phone'}, "shift_id": 1, "error_message": error_message },
     "properties": {
      "incident_id": 109,
      "schedule_id": 119,
      "account_id": 1,
      "incident_display_id": 109,
      "incident_subject": 'Test Incident',
      "incident_priority": 2,
      "incident_human_display_id": '#INC-109',
      "start_time": 523285670.296733,
      "notification_status": {"id":  1, "name": status},
      "shift": { "id": 129, "level": 1 }
    },
     "associations": {
      "schedule": { "id": 119, "name": 'Test Schedule' },
      "shift": { "id": 129, "name": 'Test Shift' },
      "performer": { "id": '99', "name": 'Xavi Alonso', "phone": phone, "email": email, "mobile": mobile, "stakeholder": false }
    },
     "changes": {}
    }
    construct_ocs_activity_response(actor, content, 'notification_cycle_update')
  end

  def construct_ocs_notification_log_agent_update(status, channel, first_response: false, actor: agent_actor, event_info: {})
    content = {
      "actor_name": actor[:name],
      "event_info": event_info.empty? ? { "ip_address": '127.0.0.1', "ocs_account_id": 1, "is_first_acknowledgement": first_response } : event_info,
      "properties": {
        "notification_status": { "id": 2, "name": status },
        "id": '65ff1813-40c9-45d7-8f21-46b0de32635',
        "level": 1,
        "position": 1,
        "iteration": 1,
        "account_id": 1,
        "log_type": "agent",
        "channel": { "id": channel, "name": 'channel' },
        "notifier_id": 99,
        "ticket_display_id": 109
      },
      "associations": {
        "ticket": { "id": 109, "display_id": 109, "human_display_id": '#INC-109', "priority": 2, "subject": 'Test Incident' },
        "notifier": { "id": '99', "name": 'Xavi Alonso', "phone": '9876543210', "email": 'xavi@xyz.com', "mobile": '6723475237', "stakeholder": false }
      },
      "changes": { "notification_status": [{ "id": 1, "name": 'Started' }, { "id": 2, "name": status }],
                   "shift": [{ "id": 129, "level": 2 }, { "id": 129, "level": 3 }] }
    }
    construct_ocs_activity_response(actor, content, 'notification_log_update')
  end

  def construct_ocs_notification_log_update(status, channel, first_response: false, actor: agent_actor, event_info: {})
    content = {
     "actor_name": actor[:name],
     "event_info": event_info.empty? ? { "ip_address": '127.0.0.1', "ocs_account_id": 1, "first_response": first_response } : event_info,
     "properties": {
      "notification_status": {"id": 2, "name": status},
      "id": '65ff1813-40c9-45d7-8f21-46b0de32635',
      "level": 1,
      "position": 1,
      "iteration": 1,
      "account_id": 1,
      "channel": {"id":  channel, "name":  'channel'},
      "notifier_id": 99,
      "ticket_display_id": 109
    },
     "associations": {
      "schedule": { "id": 119, "name": 'Test Schedule' },
      "shift": { "id": 129, "name": 'Test Shift' },
      "notifier": { "id": '99', "name": 'Xavi Alonso', "phone": '9876543210', "email": 'xavi@xyz.com', "mobile": '6723475237', "stakeholder": false }
    },
     "changes": { "notification_status": [{"id":  1, "name": 'Started'}, {"id": 2, "name": status}],
                "shift": [{"id":  129, "level":  2}, {"id":  129, "level":  3}] }
    }
    construct_ocs_activity_response(actor, content, 'notification_log_update')
  end

  def shift_changes_next_level
    { "shift": [{"id": 129, "level": 1}, {"id": 129, "level": 2}] }
  end

  def shift_changes_cycle_start
    { "shift": [nil, {"id": 129, "level": 1}] }
  end

  def cycle_update_event_info
    {
      "ip_address": '127.0.0.1',
      "ocs_account_id": 1,
      "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969',
      "notification_channel": {"id": 4, "name": 'Web'}
    }
  end

  def cycle_update_event_info_fail
    {
      "ip_address": '127.0.0.1',
      "ocs_account_id": 1,
      "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969',
      "notification_channel": {"id": 4, "name": 'Web'},
      "status_info": 'unanswered_call'
    }
  end

  def construct_ocs_notification_cycle_agent_destroy
    content = {
      "actor_name": system_actor[:name],
      "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": '1', "notification_channel": 'SMS', "shift_id": 1 },
      "properties": {
        "incident_id": 109,
        "schedule_id": 119,
        "account_id": 1,
        "incident_display_id": 109,
        "incident_subject": 'Test Incident',
        "incident_priority": 2,
        "cycle_type": "agent",
        "incident_human_display_id": '#INC-109',
        "start_time": 523285670.296733,
        "notification_status": { "id": 4, "name": 'Resolve' },
        "shift": {
          "id": 129,
          "level": 2
        }
      },
      "associations": {
        "schedule": { "id": 119, "name": 'Test Schedule' },
        "shift": { "id": 129, "name": 'Test Shift' },
        "ticket": { "id": 109, "display_id": 109, "human_display_id": '#INC-109', "priority": 2, "subject": 'Test Incident' }
      },
      "changes": { "notification_status": [{ "id": 1, "name": 'Started' }, { "id": 4, "name": 'Resolve' }] }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_cycle_destroy')
  end

  def construct_ocs_notification_cycle_destroy
    content = {
     "actor_name": system_actor[:name],
     "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": '1', "notification_channel": 'SMS', "shift_id": 1 },
     "properties": {
      "incident_id": 109,
      "schedule_id": 119,
      "account_id": 1,
      "incident_display_id": 109,
      "incident_subject": 'Test Incident',
      "incident_priority": 2,
      "incident_human_display_id": '#INC-109',
      "start_time": 523285670.296733,
      "notification_status": {"id": 4, "name": 'Resolve'},
      "shift": {
        "id": 129,
        "level": 2
    }
  },
     "associations": {
      "schedule": { "id": 119, "name": 'Test Schedule' },
      "shift": { "id": 129, "name": 'Test Shift' },
      "ticket": { "id": 109, "display_id": 109, "human_display_id": '#INC-109', "priority":  2, "subject": 'Test Incident' }
    },
     "changes": { "notification_status": [{"id":  1, "name": 'Started'}, {"id": 4, "name": 'Resolve'}] }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_cycle_destroy')
  end

  def construct_ocs_notification_cycle_update_when_esc_stopped
    content = {
      "actor_name": system_actor[:name],
      "event_info": {
        "ip_address": "127.0.0.1",
        "ocs_account_id": "1",
        "notification_channel": "SMS",
        "shift_id": 1
      },
      "properties": {
        "incident_id": 109,
        "schedule_id": 119,
        "account_id": 1,
        "incident_display_id": 109,
        "incident_subject": "Test Incident",
        "incident_priority": 2,
        "incident_human_display_id": "#INC-109",
        "start_time": 523285670.296733,
        "notification_status": {
          "id": 15,
          "name": "Stopped"
        },
        "shift": {
          "id": 129,
          "level": 2
        }
      },
      "associations": {
        "schedule": {
          "id": 119,
          "name": "Test Schedule",
          "group_id": 1,
          "product_workspace_id": 2
        },
        "escalation_policy": {
          "id": 147,
          "name": "Urgent-High Priority Escalation Policy"
        },
        "shift": {
          "id": 129,
          "name": "Test Shift"
        }
      },
      "changes": {
        "shift": [
          {
            "id": 129,
            "name": "Test Shift"
          },
          nil
        ]
      }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_cycle_update')
  end

  def const_ocs_nc_dest_wh_stopped(previous_status)
    content = {
      "actor_name": system_actor[:name],
      "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": '1', "notification_channel": 'SMS', "shift_id": 1 },
      "properties": {
        "incident_id": 109,
        "schedule_id": 119,
        "account_id": 1,
        "incident_display_id": 109,
        "incident_subject": 'Test Incident',
        "incident_priority": 2,
        "incident_human_display_id": '#INC-109',
        "start_time": 523285670.296733,
        "notification_status": {"id": 15, "name": 'Stopped'},
        "shift": {
          "id": 129,
          "level": 2
        }
      },
      "associations": {
        "schedule": { "id": 119, "name": 'Test Schedule' },
        "shift": { "id": 129, "name": 'Test Shift' },
        "ticket": { "id": 109, "display_id": 109, "human_display_id": '#INC-109', "priority":  2, "subject": 'Test Incident' }
      },
      "changes": { "notification_status": [previous_status, {"id": 15, "name": 'Stopped'}] }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_cycle_destroy')
  end

  def construct_ocs_notification_log_update_invalid_status(channel, stakeholder: false, mobile: nil, phone: nil)
    content = {
      "actor_name": system_actor[:name],
      "event_info": { "ip_address": '127.0.0.1', "ocs_account_id": 1, "message_uuid": '65ff1813-40c9-45d7-8f21-46b0de078969', "stakeholder_notification": false },
      "properties": {
        "notification_status": { "id": 20, "name": 'invalid' },
        "id": '65ff1813-40c9-45d7-8f21-46b0de32635',
        "level": 1,
        "position": 1,
        "iteration": 1,
        "account_id": 1,
        "channel": { "id": channel, "name": 'channel' },
        "notifier_id": 99,
        "ticket_display_id": 109
      },
      "associations": {
        "schedule": { "id": 119, "name": 'Test Schedule' },
        "shift": { "id": 129, "name": 'Test Shift' },
        "notifier": {
          "id": '99',
          "name": 'Xavi Alonso',
          "phone": phone,
          "email": 'xavi@xyz.com',
          "mobile": mobile,
          "stakeholder": stakeholder
        }
      },
      "changes": { "notification_status": [nil, { "id": 20, "name": 'invalid' }], "id": [nil, '65ff1813-40c9-45d7-8f21-46b0de32635'],
                   "level": [nil, 1], "position": [nil, 1], "iteration": [nil, 1],
                   "account_id": [nil, 1], "channel": [nil, { "id": channel, "name": 'channel' }], "notifier_id": [nil, 99], "ticket_display_id": [nil, 109]
      }
    }
    construct_ocs_activity_response(system_actor, content, 'notification_log_update')
  end

  def system_actor
    { "id": '0', "name": 'System', "type": 1 }
  end

  def agent_actor
    { "id": @agent.id, "name": @agent.name, "type": 0 }
  end
end
