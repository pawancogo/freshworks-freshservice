# frozen_string_literal: true
module Itil::ApiRtsConstants
  # below source are triggered from new pages and skippable in validations.
  TICKET_DETAILS_SOURCE = :ticket_details
  CHANGE_DETAILS_SOURCE = :change_details
  SOLUTION_ARTICLE_SOURCE = :fs_solution_article
  MAINTENANCE_WINDOW_SOURCE = :maintenance_window
  JOURNEY_SOURCE = :journeys
  FREDDY_SOURCE = :freddy
  PIR_TEMPLATE_SOURCE = :pir_template
  POST_INCIDENT_REPORT_SOURCE = :post_incident_report
  # Page specific supported channel list.
  TICKET_LIST_AND_KANBAN = { list: %w(fs_ticket_listview_global fs_ticket_listview_agent fs_ticket_listview_groups fs_ticket_listview_group fs_ticket_listview_workspaces fs_ticket_listview_workspace), pattern: // }.deep_freeze
  TICKET_DETAILS = { list: %w(fs_ticket_update fs_ticket_requested_item), pattern: %r{collision\/[0-9]{1,}\/view$|collision\/[0-9]{1,}\/view.notify$|collision\/[0-9]{1,}\/reply$|collision\/[0-9]{1,}\/reply.notify$|fs_ticket_details_response_suggester_[0-9]{1,}_[0-9]{1,}|fs_ticket_details_follow_up_[0-9]{1,}_[0-9]{1,}|fs_ticket_details_confirm_resolution_[0-9]{1,}_[0-9]{1,}|fs_ticket_details_acknowledgement_[0-9]{1,}_[0-9]{1,}|fs_ticket_details_more_info_[0-9]{1,}_[0-9]{1,}|fs_ticket_details_summary_[0-9]{1,}$|fs_contextual_collab_conversation_summary_[0-9]{1,}_[0-9]{1,}$|fs_ticket_resolution_notes_[0-9]{1,}$|fs_writing_assistant_[0-9]+_[0-9]+_[0-9a-zA-Z\-]+$|fs_tkt_comm_update_[0-9]+$|fs_tkt_pir_update_[0-9]+} }.deep_freeze
  SOLUTION_ARTICLE = {
  list: [],
  pattern: /^new_article_[0-9]+_[0-9]+_[0-9a-zA-Z\-]+$|article_[0-9]+_[0-9]+_[0-9]+_[0-9a-zA-Z\-]+$|fs_writing_assistant_[0-9]+_[0-9]+_[0-9a-zA-Z\-]+$|author_collaboration_[0-9]+_[0-9]+$|author_collaboration_[0-9]+_[0-9]+\.notify$/
}.deep_freeze
  CHANGE_LIST = { list: %w(fs_change_list_global fs_change_list_ws fs_change_list_group fs_change_list_user), pattern: // }.deep_freeze
  CHANGE_DETAILS = { list: %w(fs_change_update), pattern: /fs_writing_assistant_[0-9]+_[0-9]+_[0-9a-zA-Z\-]+$/ }.deep_freeze
  MAINTENANCE_WINDOW = { list: [], pattern: /fs_writing_assistant_[0-9]+_[0-9]+_[0-9a-zA-Z\-]+$/ }.deep_freeze
  JOURNEY_DETAILS = { list: %w(fs_journey_request_bulk_initiate), pattern: /fs_journey_config_detail_view_[0-9]+|fs_journey_request_bulk_initiate|fs_journey_request_list_view|fs_journey_request_activity_list_view|fs_journey_request_detail_view_[0-9]+/ }.deep_freeze
  FREDDY = { list: [], pattern: /^fs_freddy_detection_.*|^fs_freddy_translation_.*/ }.deep_freeze
  PIR_TEMPLATE = { list: [], pattern: /fs_pir_template_[0-9]+_[0-9]+_[0-9a-zA-Z\-]+$/ }.deep_freeze
  POST_INCIDENT_REPORT = { list: [], pattern: /fs_tkt_pir_update_[0-9]+$/ }.deep_freeze
  # All ember RTS consuming modules (page specific)
  CHANNEL_NAMES = {
    ticket_list: TICKET_LIST_AND_KANBAN,
    ticket_board: TICKET_LIST_AND_KANBAN,
    ticket_details: TICKET_DETAILS,
    journeys: JOURNEY_DETAILS,
    fs_services: { list: %w(fs_services), pattern: // },
    fs_alerts: { list: %w(fs_alerts), pattern: // },
    fs_ams_integration_auto_payload: { list: %w(fs_ams_integration_auto_payload), pattern: // },
    fs_solution_article: SOLUTION_ARTICLE,
    change_list: CHANGE_LIST,
    change_details: CHANGE_DETAILS,
    maintenance_window: MAINTENANCE_WINDOW,
    freddy: FREDDY,
    pir_template: PIR_TEMPLATE,
    post_incident_report: POST_INCIDENT_REPORT,
  }.deep_freeze
end
