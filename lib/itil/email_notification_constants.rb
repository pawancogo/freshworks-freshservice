module Itil::EmailNotificationConstants
  # Admin settings for email notifications
  # Note: If new visibility is added, required sandbox frameworks changes to support sync scenario
  VISIBILITY = {
    AGENT_AND_REQUESTER: 1,
    AGENT_ONLY: 2,
    REQUESTER_ONLY: 3,
    REPLY_TEMPLATE: 4,
    CC_NOTIFICATION: 5,
    WORKSPACE_NOTIFICATION: 6,
    STAKEHOLDER_NOTIFICATION: 7
  }

  INSTANCE_CONFIG_API_NAME = {
    NOTIFICATION_TYPE: 0,
    VISIBILITY: 1,
    LANGUAGE: 2
  }

  #problems
  PROBLEM_ASSIGNED_TO_AGENT = 201
  NEW_INCIDENT_ASSOCIATED_TO_PROBLEM = 202
  INCIDENT_DETACHED_FROM_PROBLEM = 203
  PROBLEM_CREATED = 204
  PROBLEM_CLOSED = 205
  NOTIFY_INCIDENT_AGENT_WHEN_PROBLEM_CLOSED = 206
  NOTIFY_INCIDENT_REQUESTER_WHEN_PROBLEM_CLOSED = 207
  NOTIFY_REQUESTER_WHEN_PROBLEM_CLOSED = 208
  NOTE_ADDED_NOTIFICATION_FOR_PROBLEMS = 209
  PROBLEM_ADDED_AS_WATCHER = 210
  PROBLEM_REMOVED_AS_WATCHER = 211
  PROBLEM_COMPLETION_SLA_VIOLATION = 212
  PROBLEM_TASK_DEPENDENCY_MODIFICATION = 213

  PROBLEM_MAIL_NOTIFICATION = [
    [:problem_assigned_to_agent, PROBLEM_ASSIGNED_TO_AGENT, VISIBILITY[:AGENT_ONLY]],
    [:incident_associated_to_problem, NEW_INCIDENT_ASSOCIATED_TO_PROBLEM, VISIBILITY[:AGENT_ONLY]],
    [:incident_detached_from_problem, INCIDENT_DETACHED_FROM_PROBLEM, VISIBILITY[:AGENT_ONLY]],
    [:problem_created, PROBLEM_CREATED, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:problem_closed, PROBLEM_CLOSED, VISIBILITY[:AGENT_ONLY]],
    [:notify_incident_agent_when_problem_closed, NOTIFY_INCIDENT_AGENT_WHEN_PROBLEM_CLOSED, VISIBILITY[:AGENT_ONLY]],
    [:notify_incident_requester_when_problem_closed, NOTIFY_INCIDENT_REQUESTER_WHEN_PROBLEM_CLOSED, VISIBILITY[:REQUESTER_ONLY]],
    [:notify_requester_when_problem_closed, NOTIFY_REQUESTER_WHEN_PROBLEM_CLOSED, VISIBILITY[:REQUESTER_ONLY]],
    [:note_added_notification_for_problem, NOTE_ADDED_NOTIFICATION_FOR_PROBLEMS, VISIBILITY[:AGENT_ONLY]],
    [:problem_added_as_watcher, PROBLEM_ADDED_AS_WATCHER, VISIBILITY[:AGENT_ONLY]],
    [:problem_removed_as_watcher, PROBLEM_REMOVED_AS_WATCHER, VISIBILITY[:AGENT_ONLY]],
    [:problem_completion_sla_violation, PROBLEM_COMPLETION_SLA_VIOLATION, VISIBILITY[:AGENT_ONLY]],
    [:problem_task_dependency_modification, PROBLEM_TASK_DEPENDENCY_MODIFICATION, VISIBILITY[:AGENT_ONLY]]
  ]

  #changes
  CHANGE_ASSIGNED_TO_AGENT = 301
  NEW_INCIDENT_ASSOCIATED_TO_CHANGE = 302
  INCIDENT_DETACHED_FROM_CHANGE = 303
  NEW_PROBLEM_ASSOCIATED_TO_CHANGE = 304
  PROBLEM_DETACHED_FROM_CHANGE = 305
  CHANGE_CREATED = 306
  CHANGE_CLOSED = 307
  CHANGE_APPROVED_OR_REJECTED = 308
  SUBMIT_CHANGE_TO_CAB = 309
  NOTIFY_PROBLEM_AGENT_WHEN_CHANGE_CLOSED = 310
  NOTIFY_PROBLEM_REQUESTER_WHEN_CHANGE_CLOSED = 311
  NOTIFY_REQUESTER_WHEN_CHANGE_CLOSED = 312
  CAB_MEMBER_NOTIFICATION = 313
  NOTE_ADDED_NOTIFICATION_FOR_CHANGES = 314
  CC_EMAIL_ADDED_TO_CHANGE = 315
  CC_NOTE_ADDED_TO_CHANGES = 316
  CHANGE_COMPLETION_SLA_VIOLATION = 317
  CHANGE_TASK_DEPENDENCY_MODIFICATION = 318
  CHANGE_ADDED_AS_WATCHER = 319
  CHANGE_REMOVED_AS_WATCHER = 320

  CHANGE_MAIL_NOTIFICATION = [
    [:change_assigned_to_agent, CHANGE_ASSIGNED_TO_AGENT, VISIBILITY[:AGENT_ONLY]],
    [:incident_associated_to_change, NEW_INCIDENT_ASSOCIATED_TO_CHANGE, VISIBILITY[:AGENT_ONLY]],
    [:incident_detached_from_change, INCIDENT_DETACHED_FROM_CHANGE, VISIBILITY[:AGENT_ONLY]],
    [:problem_associated_to_change, NEW_PROBLEM_ASSOCIATED_TO_CHANGE, VISIBILITY[:AGENT_ONLY]],
    [:problem_detached_from_change, PROBLEM_DETACHED_FROM_CHANGE, VISIBILITY[:AGENT_ONLY]],
    [:change_created, CHANGE_CREATED, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:change_closed, CHANGE_CLOSED, VISIBILITY[:AGENT_ONLY]],
    [:change_approved_or_rejected, CHANGE_APPROVED_OR_REJECTED, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:submit_change_to_cab, SUBMIT_CHANGE_TO_CAB, VISIBILITY[:AGENT_ONLY]],
    [:notify_problem_agent_when_change_closed, NOTIFY_PROBLEM_AGENT_WHEN_CHANGE_CLOSED, VISIBILITY[:AGENT_ONLY]],
    [:notify_problem_requester_when_change_closed, NOTIFY_PROBLEM_REQUESTER_WHEN_CHANGE_CLOSED, VISIBILITY[:REQUESTER_ONLY]],
    [:notify_requester_when_change_closed, NOTIFY_REQUESTER_WHEN_CHANGE_CLOSED, VISIBILITY[:REQUESTER_ONLY]],
    [:cab_member_notification, CAB_MEMBER_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:note_added_notification_for_change, NOTE_ADDED_NOTIFICATION_FOR_CHANGES, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:cc_email_added_to_change, CC_EMAIL_ADDED_TO_CHANGE, VISIBILITY[:CC_NOTIFICATION]],
    [:note_added_to_change, CC_NOTE_ADDED_TO_CHANGES, VISIBILITY[:CC_NOTIFICATION]],
    [:change_completion_sla_violation, CHANGE_COMPLETION_SLA_VIOLATION, VISIBILITY[:AGENT_ONLY]],
    [:change_task_dependency_modification, CHANGE_TASK_DEPENDENCY_MODIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:change_added_as_watcher, CHANGE_ADDED_AS_WATCHER, VISIBILITY[:AGENT_ONLY]],
    [:change_removed_as_watcher, CHANGE_REMOVED_AS_WATCHER, VISIBILITY[:AGENT_ONLY]]
  ]

  #releases
  RELEASE_ASSIGNED_TO_AGENT = 401
  NEW_CHANGE_ASSOCIATED_TO_RELEASE = 402
  CHANGE_DETACHED_FROM_RELEASE = 403
  RELEASE_CREATED = 404
  RELEASE_CLOSED = 405
  NOTIFY_CHANGE_AGENT_WHEN_RELEASE_CLOSED = 406
  NOTIFY_CHANGE_REQUESTER_WHEN_RELEASE_CLOSED = 407
  NOTIFY_REQUESTER_WHEN_RELEASE_CLOSED = 408
  NOTE_ADDED_NOTIFICATION_FOR_RELEASES = 409
  RELEASE_TASK_DEPENDENCY_MODIFICATION = 410
  RELEASE_ADDED_AS_WATCHER = 411
  RELEASE_REMOVED_AS_WATCHER = 412

  RELEASE_MAIL_NOTIFICATION = [
    [:release_assigned_to_agent, RELEASE_ASSIGNED_TO_AGENT, VISIBILITY[:AGENT_ONLY]],
    [:change_associated_to_release, NEW_CHANGE_ASSOCIATED_TO_RELEASE, VISIBILITY[:AGENT_ONLY]],
    [:change_detached_from_release, CHANGE_DETACHED_FROM_RELEASE, VISIBILITY[:AGENT_ONLY]],
    [:release_created, RELEASE_CREATED, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:release_closed, RELEASE_CLOSED, VISIBILITY[:AGENT_ONLY]],
    [:notify_change_agent_when_release_closed, NOTIFY_CHANGE_AGENT_WHEN_RELEASE_CLOSED, VISIBILITY[:AGENT_ONLY]],
    [:notify_change_requester_when_release_closed, NOTIFY_CHANGE_REQUESTER_WHEN_RELEASE_CLOSED, VISIBILITY[:REQUESTER_ONLY]],
    [:notify_requester_when_release_closed, NOTIFY_REQUESTER_WHEN_RELEASE_CLOSED, VISIBILITY[:REQUESTER_ONLY]],
    [:note_added_notification_for_release, NOTE_ADDED_NOTIFICATION_FOR_RELEASES, VISIBILITY[:AGENT_ONLY]],
    [:release_task_dependency_modification, RELEASE_TASK_DEPENDENCY_MODIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:release_added_as_watcher, RELEASE_ADDED_AS_WATCHER, VISIBILITY[:AGENT_ONLY]],
    [:release_removed_as_watcher, RELEASE_REMOVED_AS_WATCHER, VISIBILITY[:AGENT_ONLY]]
  ]

  #tasks
  TASK_ASSIGNED_TO_AGENT = 501
  TASK_REASSIGNED_TO_AGENT = 502
  TASK_RESCHEDULED = 503
  TASK_CLOSED = 504
  TASK_REMINDER_MAIL = 505
  TASK_ASSIGNED_TO_GROUP = 506
  TASK_RESOLUTION_TIME_OLA_VIOLATION = 507
  TASK_STATUS_MODIFICATION = 508


  #Project Tasks
  TASK_WATCHER_ADDED = 811
  TASK_COMMENT_ADDED = 812
  TASK_DEPENDENCY_ADDED = 813
  TASK_DEPENDENCY_REMOVED = 814
  TASK_PREDECESSOR_COMPLETE = 815
  PROJECT_TASK_RESCHEDULED = 816
  PROJECT_TASK_REMINDER_MAIL = 817
  TASK_COMMENT_MENTIONS = 818

  TASK_MAIL_NOTIFICATION = [
    [:task_assigned_to_agent, TASK_ASSIGNED_TO_AGENT, VISIBILITY[:AGENT_ONLY]],
    [:task_assigned_to_group, TASK_ASSIGNED_TO_GROUP, VISIBILITY[:AGENT_ONLY]],
    [:task_resolution_time_ola_violation, TASK_RESOLUTION_TIME_OLA_VIOLATION, VISIBILITY[:AGENT_ONLY]],
    [:task_reassigned_to_agent, TASK_REASSIGNED_TO_AGENT, VISIBILITY[:AGENT_ONLY]],
    [:task_rescheduled, TASK_RESCHEDULED, VISIBILITY[:AGENT_ONLY]],
    [:task_closed, TASK_CLOSED, VISIBILITY[:AGENT_ONLY]],
    [:task_reminder, TASK_REMINDER_MAIL, VISIBILITY[:AGENT_ONLY]],
    [:added_as_task_watcher, TASK_WATCHER_ADDED, VISIBILITY[:AGENT_ONLY]],
    [:new_comment_added, TASK_COMMENT_ADDED ,VISIBILITY[:AGENT_ONLY]],
    [:mentioned_in_task_comment, TASK_COMMENT_MENTIONS ,VISIBILITY[:AGENT_ONLY]],
    [:dependent_task_added, TASK_DEPENDENCY_ADDED ,VISIBILITY[:AGENT_ONLY]],
    [:dependent_task_removed, TASK_DEPENDENCY_REMOVED ,VISIBILITY[:AGENT_ONLY]],
    [:predecessor_task_is_complete, TASK_PREDECESSOR_COMPLETE ,VISIBILITY[:AGENT_ONLY]],
    [:project_task_rescheduled,PROJECT_TASK_RESCHEDULED,VISIBILITY[:AGENT_ONLY]],
    [:project_task_reminder_mail, PROJECT_TASK_REMINDER_MAIL, VISIBILITY[:AGENT_ONLY]],
    [:task_status_modification, TASK_STATUS_MODIFICATION, VISIBILITY[:AGENT_ONLY]]
  ]


  ITIL_AGENT_MANDATORY_LIST = [
    :contract_expiry_notification, :contract_renewal_notification, :contract_submit_notification, :contract_approval_notification,
    :added_as_task_watcher, :pir_approval
  ]

  WORKSPACE_MANDATORY_LIST = [:workspace_deleted]

  #tickets
  NOTE_ADDED_NOTIFICATION_FOR_TICKETS = 101
  ADDED_AS_WATCHER = 100
  REMOVED_AS_WATCHER = 102
  SERVICE_REQUEST_APPROVAL = 99
  SERVICE_REQUEST_APPROVED_OR_REJECTED = 98
  REQUESTED_ITEM_STAGE_CHANGE = 97
  TICKET_TASK_DEPENDENCY_MODIFICATION = 103
  PIR_APPROVAL = 104
  PIR_SHARED = 105

  APPROVAL_MAIL_NOTIFICATION = [
    [:service_request_approval, SERVICE_REQUEST_APPROVAL, VISIBILITY[:AGENT_ONLY]],
    [:pir_approval, PIR_APPROVAL, VISIBILITY[:AGENT_ONLY]],
    [:service_request_approved_or_rejected, SERVICE_REQUEST_APPROVED_OR_REJECTED, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:requested_item_stage_change, REQUESTED_ITEM_STAGE_CHANGE, VISIBILITY[:REQUESTER_ONLY]],
    [:note_added_notification_for_ticket, NOTE_ADDED_NOTIFICATION_FOR_TICKETS, VISIBILITY[:AGENT_ONLY]]
  ]

  WATCHER_NOTIFICATION = [
    [:added_as_watcher, ADDED_AS_WATCHER, VISIBILITY[:AGENT_ONLY]],
    [:removed_as_watcher, REMOVED_AS_WATCHER, VISIBILITY[:AGENT_ONLY]]
  ]

  # asset notification
  HARDWARE_ASSET_EXPIRY_NOTIFICATION = 601
  SOFTWARE_ASSET_EXPIRY_NOTIFICATION = 602

  ASSET_EXPIRY_NOTIFICATION = [
    [:hardware_expired_notification, HARDWARE_ASSET_EXPIRY_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:software_expired_notification, SOFTWARE_ASSET_EXPIRY_NOTIFICATION, VISIBILITY[:AGENT_ONLY]]
  ]

  # contract
  CONTRACT_EXPIRY_NOTIFICATION = 701
  CONTRACT_SUBMIT_NOTIFICATION = 702
  CONTRACT_APPROVAL_NOTIFICATION = 703
  CONTRACT_RENEWAL_NOTIFICATION = 704

  CONTRACT_NOTIFICATION =  [
    [:contract_expiry_notification, CONTRACT_EXPIRY_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:contract_submit_notification, CONTRACT_SUBMIT_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:contract_approval_notification, CONTRACT_APPROVAL_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:contract_renewal_notification, CONTRACT_RENEWAL_NOTIFICATION, VISIBILITY[:AGENT_ONLY]]
  ]

  # PROJECTS
  PROJECT_ASSIGNED = 801
  PROJECT_REASSIGNED = 802
  PROJECT_COMPLETED = 803
  PROJECT_DELETED = 804
  PROJECT_RESCHEDULED = 805
  PROJECT_MEMBER_ADDED = 806
  PROJECT_MEMBER_REMOVED = 807

  PROJECT_MAIL_NOTIFICATION = [
    [:project_assigned, PROJECT_ASSIGNED, VISIBILITY[:AGENT_ONLY]],
    [:project_reassigned, PROJECT_REASSIGNED, VISIBILITY[:AGENT_ONLY]],
    [:project_completed, PROJECT_COMPLETED, VISIBILITY[:AGENT_ONLY]],
    [:project_deleted, PROJECT_DELETED, VISIBILITY[:AGENT_ONLY]],
    [:project_rescheduled, PROJECT_RESCHEDULED, VISIBILITY[:AGENT_ONLY]],
    [:project_member_added, PROJECT_MEMBER_ADDED, VISIBILITY[:AGENT_ONLY]],
    [:project_member_removed, PROJECT_MEMBER_REMOVED, VISIBILITY[:AGENT_ONLY]]
  ]

  # Freshrelease Project Management
  FR_PROJECT_ASSIGNED = 1101
  FR_PROJECT_REASSIGNED = 1102
  FR_PROJECT_RESCHEDULED = 1103
  FR_PROJECT_START_DATE_REMINDER = 1104
  FR_PROJECT_END_DATE_REMINDER = 1105
  FR_PROJECT_COMPLETED = 1106
  FR_PROJECT_ARCHIVED = 1107
  FR_PROJECT_MEMBER_ADDED = 1108
  FR_PROJECT_MEMBER_REMOVED = 1109
  FR_PROJECT_TASK_ASSIGNED = 1110
  FR_PROJECT_TASK_REASSIGNED = 1111
  FR_PROJECT_TASK_RESCHEDULED = 1112
  FR_PROJECT_TASK_COMMENT_ADDED = 1113
  FR_PROJECT_TASK_MENTIONED = 1114
  FR_PROJECT_TASK_WATCHER_ADDED = 1115
  FR_PROJECT_TASK_WATCHER_REMOVED = 1116
  FR_PROJECT_TASK_START_DATE_REMINDER = 1117
  FR_PROJECT_TASK_END_DATE_REMINDER = 1118

  FR_PROJECT_NOTIFICATION = [
      [:fr_project_assigned, FR_PROJECT_ASSIGNED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_reassigned, FR_PROJECT_REASSIGNED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_rescheduled, FR_PROJECT_RESCHEDULED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_start_date_reminder, FR_PROJECT_START_DATE_REMINDER, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_end_date_reminder, FR_PROJECT_END_DATE_REMINDER, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_completed, FR_PROJECT_COMPLETED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_archived, FR_PROJECT_ARCHIVED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_member_added, FR_PROJECT_MEMBER_ADDED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_member_removed, FR_PROJECT_MEMBER_REMOVED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_task_assigned, FR_PROJECT_TASK_ASSIGNED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_task_reassigned, FR_PROJECT_TASK_REASSIGNED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_task_rescheduled, FR_PROJECT_TASK_RESCHEDULED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_task_comment_added, FR_PROJECT_TASK_COMMENT_ADDED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_task_mentioned, FR_PROJECT_TASK_MENTIONED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_task_watcher_added, FR_PROJECT_TASK_WATCHER_ADDED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_task_watcher_removed, FR_PROJECT_TASK_WATCHER_REMOVED, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_task_start_date_reminder, FR_PROJECT_TASK_START_DATE_REMINDER, VISIBILITY[:AGENT_ONLY]],
      [:fr_project_task_end_date_reminder, FR_PROJECT_TASK_END_DATE_REMINDER, VISIBILITY[:AGENT_ONLY]]
  ]

  FR_PROJECT_TASK_NOTIFICATIONS_LIST = [
    FR_PROJECT_TASK_ASSIGNED,
    FR_PROJECT_TASK_REASSIGNED,
    FR_PROJECT_TASK_RESCHEDULED,
    FR_PROJECT_TASK_COMMENT_ADDED,
    FR_PROJECT_TASK_MENTIONED,
    FR_PROJECT_TASK_WATCHER_ADDED,
    FR_PROJECT_TASK_WATCHER_REMOVED,
    FR_PROJECT_TASK_START_DATE_REMINDER,
    FR_PROJECT_TASK_END_DATE_REMINDER
  ]

  FR_PROJECT_PREFORMATTED_NOTIFICATIONS_LIST = [
    :issue_update,
    :issue_followers,
    :daily_overview,
    :weekly_overview,
    :notify_project_clone,
    :notify_jira_import_successful,
    :notify_jira_import_failed,
    :notify_test_case_import_successful,
    :notify_test_case_import_failed,
    :notify_project_group_automated_mail,
    :notify_issue_import_failed,
    :notify_issue_import_successful,
    :notify_delayed_pulse,
    :notify_csv_export,
    :notify_empty_data_csv_export,
    :test_run_clone,
    :predecessor_issue_dependency_added,
    :successor_issue_dependency_added,
    :predecessor_issue_dependency_removed,
    :successor_issue_dependency_removed,
    :predecessor_issue_dependencies_completed,
    :predecessor_issue_dependency_rescheduled,
    :fr_collab_at_mention,
    :fr_collab_discussion_started
  ]

  # Employee Onboarding Email Configuration.
  # TODO: EOB GA - V2 : Edit comment
  # There can be 2 additional actors along with the initiator. As per NEO V1 : X -> Reporting manager, Y -> Employee. This can be anything when NEO V2.

  NEO_MAIL_NOTIFICATION_ACTOR_X = 901 # Reporting manager
  NEO_MAIL_NOTIFICATION_ACTOR_Y = 902 # Employee

  OFFBOARDING_MAIL_NOTIFICATION_ACTOR_X = 1501 # Reporting manager
  OFFBOARDING_MAIL_NOTIFICATION_ACTOR_Y = 1502 # Initiator
  JRN_ACTIVITY_APPROVAL = 1711

  EMP_ONBOARDING_OFFBOARDING_NOTIFICATION = [NEO_MAIL_NOTIFICATION_ACTOR_X, NEO_MAIL_NOTIFICATION_ACTOR_Y, OFFBOARDING_MAIL_NOTIFICATION_ACTOR_X, OFFBOARDING_MAIL_NOTIFICATION_ACTOR_Y]

  EMP_ONBOARDING_NOTIFICATION_BY_ACTOR = {
    2 => NEO_MAIL_NOTIFICATION_ACTOR_X,
    3 => NEO_MAIL_NOTIFICATION_ACTOR_Y
  }


  #DISABLE NOTIFICATIONS 
  ITIL_DISABLE_NOTIFICATION =
  {
    CHANGE_ASSIGNED_TO_AGENT => { :requester_notification => false, :agent_notification => false },
    CHANGE_CREATED => { :requester_notification => false, :agent_notification => false },
    CHANGE_CLOSED => { :requester_notification => false, :agent_notification => false },
    CHANGE_APPROVED_OR_REJECTED => { :requester_notification => false, :agent_notification => false },
    NOTIFY_REQUESTER_WHEN_CHANGE_CLOSED => { :requester_notification => false, :agent_notification => false },
    PROBLEM_ASSIGNED_TO_AGENT => { :requester_notification => false, :agent_notification => false },
    PROBLEM_CREATED => { :requester_notification => false, :agent_notification => false },
    PROBLEM_CLOSED => { :requester_notification => false, :agent_notification => false },
    NOTIFY_REQUESTER_WHEN_PROBLEM_CLOSED => { :requester_notification => false, :agent_notification => false },
    RELEASE_ASSIGNED_TO_AGENT => { :requester_notification => false, :agent_notification => false },
    RELEASE_CREATED => { :requester_notification => false, :agent_notification => false },
    RELEASE_CLOSED => { :requester_notification => false, :agent_notification => false },
    NOTIFY_REQUESTER_WHEN_RELEASE_CLOSED => { :requester_notification => false, :agent_notification => false },
    NOTE_ADDED_NOTIFICATION_FOR_PROBLEMS => { :requester_notification => false, :agent_notification => false },
    NOTE_ADDED_NOTIFICATION_FOR_CHANGES => { :requester_notification => false, :agent_notification => false },
    NOTE_ADDED_NOTIFICATION_FOR_RELEASES => { :requester_notification => false, :agent_notification => false },
    TASK_ASSIGNED_TO_AGENT => { :requester_notification => false, :agent_notification => false }
  }

  REMINDER_MODULES = [
    [ 1, :ticket,           SERVICE_REQUEST_APPROVAL      ],
    [ 2, :change,           CAB_MEMBER_NOTIFICATION       ],
    [ 3, :contractrenewal,  CONTRACT_SUBMIT_NOTIFICATION  ],
    [ 4, :onboardingrequest, EMP_ONBOARDING_NOTIFICATION_BY_ACTOR ],
    [ 5, :offboardingrequest, OFFBOARDING_MAIL_NOTIFICATION_ACTOR_X ],
    [ 6, :postincidentreport, PIR_APPROVAL ],
    [ 7, :journeyrequestactivity, JRN_ACTIVITY_APPROVAL ]
  ]

  REMINDER_NOTIFICATION_BY_TYPE = Hash[REMINDER_MODULES.map { |i| [i[1], i[2]] }]
  REMINDER_MODULES_BY_ID = Hash[REMINDER_MODULES.map { |i| [i[0], i[1]] }]

  AGENT_INVITE_NOTIFICATION = {
    agent_subject_template: '{{portal_name}} agent invitation',
    agent_template: 'Hi {{agent.name_for_email}},<br /><br />Your {{service_desk_name}} account has been created.<br /><br />Click <a href="{{service_desk_url}}">here</a> to go to your account. <br /><br />If the above URL does not work, try copying and pasting it into your browser. Please feel free to contact us, if you continue to face any problems.<br /><br />Regards,<br />{{service_desk_name}}'
  }

  REQUESTER_INVITE_NOTIFICATION = {
    requester_subject_template: '{{portal_name}} requester invitation',
    requester_template: 'Hi {{requester.name_for_email}},<br /><br />Your {{service_desk_name}} account has been created.<br /><br />Click <a href="{{service_desk_url}}">here</a> to go to your account. <br /><br />If the above URL does not work, try copying and pasting it into your browser. Please feel free to contact us, if you continue to face any problems.<br /><br />Regards,<br />{{service_desk_name}}'
  }

  DEFAULT_AGENT_REPLY_TEMPLATES = [
    '<p>Hi {{ticket.requester.name}},<br /><br />Ticket: {{ticket.url}}<br/></p>',
    '<p>Hi {{ticket.requester.name}},<br><br>Ticket: {{ticket.url}}<br></p>'
  ].freeze

  TEMPLATE_WITH_CURSOR = '<p style="margin:0;">Hi {{ticket.requester.name}},</p><p style="margin:0;"><br /></p><p style="margin:0;"><img id="cursor" width="0" height="0" rel="cursor" src="data:image/gif;base64,R0lGODlhAQABAIAAAP///wAAACH5BAEAAAAALAAAAAABAAEAAAICRAEAOw==" style="display: none;"><br /></p><p style="margin:0;"><br />Ticket: {{ticket.url}}<br /></p>'
  # Purchase_orders
  PURCHASE_ORDER_OVERDUE_NOTIFICATION = 1001
  PURCHASE_ORDER_APPROVAL_STATUS_NOTIFICATION = 1002
  REQUEST_FOR_PURCHASE_ORDER_APPROVAL = 1003
  PURCHASE_ORDER_ORDERED = 1004
  PURCHASE_ORDER_RECEIVED = 1005
  PURCHASE_ORDER_CANCELLED = 1006
  PURCHASE_ORDER_ASSOCIATED_TO_SR = 1007

  PURCHASE_ORDER_NOTIFICATION = [
      [:purchase_order_overdue_notification, PURCHASE_ORDER_OVERDUE_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
      [:purchase_order_approval_status_notification, PURCHASE_ORDER_APPROVAL_STATUS_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
      [:request_for_purchase_order_approval, REQUEST_FOR_PURCHASE_ORDER_APPROVAL, VISIBILITY[:AGENT_ONLY]],
      [:purchase_order_ordered, PURCHASE_ORDER_ORDERED, VISIBILITY[:AGENT_ONLY]],
      [:purchase_order_received, PURCHASE_ORDER_RECEIVED, VISIBILITY[:AGENT_ONLY]],
      [:purchase_order_cancelled, PURCHASE_ORDER_CANCELLED, VISIBILITY[:AGENT_ONLY]],
      [:purchase_order_associated_to_sr, PURCHASE_ORDER_ASSOCIATED_TO_SR, VISIBILITY[:AGENT_ONLY]],
  ]

  PURCHASE_ORDER_AGENT_MANDATORY_LIST = [:purchase_order_overdue_notification, :purchase_order_approval_status_notification, :request_for_purchase_order_approval]

  PURCHASE_ORDER_REQUESTER_MANDATORY_LIST = [
      :request_for_purchase_order_approval
  ]

  OCS_MANADATROY_TEMPLATE_LIST = %i[ocs_ep_notification ocs_ep_stakeholder_notification]

  # OCS - On Call Service - Notifcations
  OCS_SHIFT_START_NOTIFICATION = 1201
  OCS_SHIFT_MODIFICATION_NOTIFICATION = 1202
  OCS_SHIFT_OVERRIDE_NOTIFICATION = 1203
  OCS_EP_STAKEHOLDER_NOTIFICATION = 1204
  OCS_INCIDENT_ACK_NOTIFICATION = 1205
  OCS_ESCALATION_NOTIFICATION = 1206
  OCS_EP_NOTIFICATION = 1207

  OCS_EP_NOTIFICATION_BODY_STATIC_FOOTER = <<~HTML.freeze
      <div class="ocs-email-uneditable-content">
        <div style="padding-left: 10px; border-left: 2px solid #00C6FE;">
          <p style="margin-bottom: 4px;"><b>You can click the below URL to view the incident:</b></p>
          <p style="margin-bottom: 4px;"><b><a href="{{incident.url}}">{{incident.url}}</a></b></p>
          <p style="margin-bottom: 4px;"><b>or respond to this incident:</b></p>
          <a href="{{ack_endpoint}}" role="button" target="_blank" style="display: inline-block; padding: 4px 12px; font-size: 14px; line-height: 22px; vertical-align: middle; background: linear-gradient(180deg,#FFF 0,#F5F7F9 100%); border: 1px solid #CFD7DF; border-radius: 4px; color: #12344D!important; font-weight: 600; margin-right: 8px;text-decoration:none">Acknowledge</a>
          <a href="{{resolve_endpoint}}" role="button" target="_blank" style="display: inline-block; padding: 4px 12px; font-size: 14px; line-height: 22px; vertical-align: middle; background: linear-gradient(180deg,#FFF 0,#F5F7F9 100%); border: 1px solid #CFD7DF; border-radius: 4px; color: #12344D!important; font-weight: 600; margin-right: 8px;text-decoration:none">Mark as resolved</a>
          <a href="{{escalate_endpoint}}" role="button" target="_blank" style="display: inline-block; padding: 4px 12px; font-size: 14px; line-height: 22px; vertical-align: middle; background: linear-gradient(180deg,#FFF 0,#F5F7F9 100%); border: 1px solid #CFD7DF; border-radius: 4px; color: #12344D!important; font-weight: 600; margin-right: 8px;text-decoration:none">Escalate to next level</a>
        </div>
        <br>
        <p>Do not reply to this mail as this is a system generated email.</p>
      </div>
    HTML

  OCS_NOTIFICATION = [
    [:ocs_shift_start_notification, OCS_SHIFT_START_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:ocs_shift_modification_notification, OCS_SHIFT_MODIFICATION_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:ocs_shift_override_notification, OCS_SHIFT_OVERRIDE_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:ocs_ep_stakeholder_notification, OCS_EP_STAKEHOLDER_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:ocs_incident_ack_notification, OCS_INCIDENT_ACK_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:ocs_escalation_notification, OCS_ESCALATION_NOTIFICATION, VISIBILITY[:AGENT_ONLY]],
    [:ocs_ep_notification, OCS_EP_NOTIFICATION, VISIBILITY[:AGENT_ONLY]]
    ].freeze

  # workspace notification
  AGENT_ADDED_TO_WORKSPACE = 1301
  AGENT_REMOVED_FROM_WORKSPACE = 1302
  WORKSPACE_DELETED = 1303

  WORKSPACE_NOTIFICATION = [
    [:agent_added_to_workspace, AGENT_ADDED_TO_WORKSPACE, VISIBILITY[:WORKSPACE_NOTIFICATION]],
    [:agent_removed_from_workspace, AGENT_REMOVED_FROM_WORKSPACE, VISIBILITY[:WORKSPACE_NOTIFICATION]],
    [:workspace_deleted, WORKSPACE_DELETED, VISIBILITY[:WORKSPACE_NOTIFICATION]]
  ]

  # Status Page - Subscriber Notifications
  STATUS_PAGE_NEW_INCIDENT_PUBLISHED = 1401
  STATUS_PAGE_UPDATE_POSTED_TO_INCIDENT = 1402
  STATUS_PAGE_INCIDENT_RESOLVED = 1403
  STATUS_PAGE_MAINTENANCE_SCHEDULED = 1404
  STATUS_PAGE_MAINTENANCE_START_REMINDER = 1405
  STATUS_PAGE_MAINTENANCE_START = 1406
  STATUS_PAGE_UPDATE_POSTED_TO_MAINTENANCE = 1407
  STATUS_PAGE_MAINTENANCE_COMPLETED = 1408

  STATUS_PAGE_NOTIFICATION = [
    [:new_incident_published, STATUS_PAGE_NEW_INCIDENT_PUBLISHED, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:update_posted_to_incident, STATUS_PAGE_UPDATE_POSTED_TO_INCIDENT, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:incident_resolved, STATUS_PAGE_INCIDENT_RESOLVED, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:maintenance_scheduled, STATUS_PAGE_MAINTENANCE_SCHEDULED, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:maintenance_start_reminder, STATUS_PAGE_MAINTENANCE_START_REMINDER, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:maintenance_start, STATUS_PAGE_MAINTENANCE_START, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:maintenance_completed, STATUS_PAGE_MAINTENANCE_COMPLETED, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:update_posted_to_maintenance, STATUS_PAGE_UPDATE_POSTED_TO_MAINTENANCE, VISIBILITY[:AGENT_AND_REQUESTER]]
  ]

  PORTAL_ACCESS_MODIFIED = 1601
  PORTAL_ACCESS_REMOVED = 1602

  # Journey Notifications
  JRN_INITIATED = 1701
  JRN_STATUS_CHANGED = 1702
  JRN_ASSIGNED_TO_OWNER_GROUP = 1703
  JRN_ASSIGNED_TO_OWNER = 1704
  JRN_UNATTENDED_IN_GROUP = 1705
  JRN_TASK_UNASSIGNED = 1706
  JRN_TASK_ASSINED = 1707
  JRN_TASK_REASSINED = 1708
  JRN_TASK_REMINDER = 1709
  JRN_TASK_STATUS_CHANGED = 1710

  JRN_PLACEHOLDER = 'journey'.freeze
  JRN_TASK_PLACEHOLDER = 'task.journey'.freeze
  JRN_APPROVAL_PLACEHOLDER = 'request.journey'.freeze
  SERVICE_DESK_NAME = '{{service_desk_name}}'.freeze

  # I18n keys for email notification placeholders (avoid S1192 duplication)
  PLACEHOLDER_I18N_APPROVAL_COMMENTS = 'itil.email_notifications.placeholders.approval_comments'.freeze
  PLACEHOLDER_I18N_LAST_APPROVER_NAME = 'itil.email_notifications.placeholders.last_approver_name'.freeze
  PLACEHOLDER_I18N_JOURNEY_ID = 'itil.email_notifications.placeholders.journey.id'.freeze
  PLACEHOLDER_I18N_JOURNEY_TITLE = 'itil.email_notifications.placeholders.journey.title'.freeze
  PLACEHOLDER_I18N_JOURNEY_URL = 'itil.email_notifications.placeholders.journey.url'.freeze
  PLACEHOLDER_I18N_SERVICE_DESK_NAME = 'itil.email_notifications.placeholders.task.helpdesk'.freeze
  PLACEHOLDER_I18N_SERVICE_DESK_NAME_TOOLTIPS = 'itil.email_notifications.tooltips.task.helpdesk'.freeze

  JOURNEY_NOTIFICATION = [
    [:journey_initiated, JRN_INITIATED, VISIBILITY[:REQUESTER_ONLY]],
    [:journey_status_changed, JRN_STATUS_CHANGED, VISIBILITY[:AGENT_AND_REQUESTER]],
    [:journey_assigned_to_owner_group, JRN_ASSIGNED_TO_OWNER_GROUP, VISIBILITY[:AGENT_ONLY]],
    [:journey_assigned_to_owner, JRN_ASSIGNED_TO_OWNER, VISIBILITY[:AGENT_ONLY]],
    [:journey_unattended_in_group, JRN_UNATTENDED_IN_GROUP, VISIBILITY[:AGENT_ONLY]],
    [:journey_task_unassigned, JRN_TASK_UNASSIGNED, VISIBILITY[:AGENT_ONLY]],
    [:journey_task_assigned, JRN_TASK_ASSINED, VISIBILITY[:STAKEHOLDER_NOTIFICATION]],
    [:journey_task_reassigned, JRN_TASK_REASSINED, VISIBILITY[:STAKEHOLDER_NOTIFICATION]],
    [:journey_task_reminder, JRN_TASK_REMINDER, VISIBILITY[:STAKEHOLDER_NOTIFICATION]],
    [:journey_task_status_changed, JRN_TASK_STATUS_CHANGED, VISIBILITY[:STAKEHOLDER_NOTIFICATION]],
    [:approval_request, JRN_ACTIVITY_APPROVAL, VISIBILITY[:STAKEHOLDER_NOTIFICATION]]
  ]

  JOURNEY_SCHEDULED_NOTIFICATIONS = [JRN_TASK_REMINDER, JRN_TASK_UNASSIGNED]

  JOURNEY_GROUP_NOTIFICATIONS = [JRN_ASSIGNED_TO_OWNER_GROUP, JRN_UNATTENDED_IN_GROUP]

  JOURNEY_INITIATOR_NOTIFICATIONS = [JRN_INITIATED, JRN_STATUS_CHANGED].freeze

  JOURNEY_OWNER_NOTIFICATIONS = [JRN_ASSIGNED_TO_OWNER_GROUP, JRN_ASSIGNED_TO_OWNER, JRN_UNATTENDED_IN_GROUP].freeze

  # Task assignee / reminder / status / activity-approval emails (stakeholder visibility in JOURNEY_NOTIFICATION).
  JOURNEY_STAKEHOLDER_NOTIFICATIONS = [
    JRN_TASK_ASSINED,
    JRN_TASK_REASSINED,
    JRN_TASK_REMINDER,
    JRN_TASK_STATUS_CHANGED,
    JRN_ACTIVITY_APPROVAL
  ].freeze

  # Journey owner, group-queue, and task-unassigned agent notifications — portal resolution uses :agent.
  JOURNEY_AGENT_RECIPIENT_NOTIFICATIONS = (JOURNEY_OWNER_NOTIFICATIONS + [JRN_TASK_UNASSIGNED]).freeze
end
