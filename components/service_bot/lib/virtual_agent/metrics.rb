# frozen_string_literal: true
require 'json'

class VirtualAgent::Metrics
  ALLOWED_EXTRA_PARAMS = [:reply_id, :source, :sent_at, :intent, :reply_using_ai, :reply_open, :resolved_in]
  SCOPE_DM = ',scope:dm'.freeze
  EVENTS_MAP = {
    freshservice: {
      response_suggester: -> (params) { ",body:#{VirtualAgent::Metrics.copilot_body(params)}" },
      ticket_summary: -> (params) { ",body:#{VirtualAgent::Metrics.ticket_summary_copilot_body(params)}" },
      ticket_resolution_notes: -> (params) { ",body:#{VirtualAgent::Metrics.copilot_body(params)}" },
      similar_incident_suggester: -> (params) { ",body:#{VirtualAgent::Metrics.copilot_body(params)}" },
      ticket_field_suggester: -> (params) { ",body:#{VirtualAgent::Metrics.copilot_body(params)}" },
      article_generator: -> (_params)  { ",body:" },
      writing_assistant: -> (params) { ",body:#{VirtualAgent::Metrics.copilot_body(params)}" },
      conversation_summary: -> (params) { ",body:#{VirtualAgent::Metrics.copilot_body(params)}" },
      email_bot: -> (params) { ",body:#{VirtualAgent::Metrics.copilot_body(params)}" },
      translation: -> (params) { ",body:#{VirtualAgent::Metrics.copilot_body(params)}" },
      auto_translate: -> (params) { ",body:#{params.slice(:module_name, :module_id, :auto_translate_disabled)}" },
      freddy_insights: ->(params) { ",body:#{params}" },
      freddy_page: ->(params) { ",body:#{params}" },
      user_privilege_access: ->(params) { ",body:#{params}" },
      kb_insights: ->(params) { ",body:#{params}" },
      insights_settings: ->(params) { ",body:#{params}" },
      insights_role_migration: ->(params) { ",body:#{params}" },
      single_click_copilot_license_assignment: ->(params) { ",body:#{params}" }
    },
    slack: {
      FS_SERVICE_BOT_SLACK_ADD_REPLY_OR_NOTE_IN_DM: -> (params) { VirtualAgent::Metrics::ReplyOrNote.new(params: params).call },
      FS_SERVICE_BOT_ADD_PRIVATE_NOTE_IN_DM: -> (params) { VirtualAgent::Metrics::Note.new(params: params).call },
      APP_MENTION: -> (_params) { ',scope:channel' },
      MESSAGE_RECEIVED: -> (params) { ",scope:#{params[:metadata][:source]}" },
      USER_APP_CONNECTED: ->  (_params) { SCOPE_DM },
      update_ticket: -> (_params) { ',scope:hm/notify' },
      approval_approve: -> (params) { ",body:#{params[:remark]},status:#{params[:approval_status]},scope:hm/notify" },
      add_private_note: -> (params) { ",body:#{params[:body]},pvt:#{params[:private]},scope:hm/notify" },
      ticket_reply: -> (params) { ",body:#{params[:body]},scope:hm/notify" },
      ticket_note: -> (_params) { ',scope:hm/notify' },
      welcome_message: -> (_params) { ',scope:hm/notify' },
      ticket_confirmation: -> (_params) { ',scope:hm/notify' },
      ticket_status_change: -> (_params) { ',scope:hm/notify' },
      sr_approval: -> (_params) { ',scope:hm/notify' },
      change_approval: -> (_params) { ',scope:hm/notify' },

      app_home_opened: -> (_params) { SCOPE_DM },
      SERVICEBOT_HOME_PAGE_LOAD: -> (_params) { SCOPE_DM },
      SERVICEBOT_APP_HOME_PAGE_APPROVALS_FILTER: -> (_params) { SCOPE_DM },
      SERVICEBOT_APP_HOME_PAGE_NEXT: -> (_params) { SCOPE_DM },
      SERVICEBOT_APP_HOME_PAGE_PREVIOUS: -> (_params) { SCOPE_DM },
      VIEW_DASHBOARD: -> (_params) { SCOPE_DM },

      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES: -> (_params) { ',scope:channel' },
      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO: -> (_params) { ',scope:channel' },
      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO: -> (_params) { SCOPE_DM },

      create_ticket_servicebot_global: -> (_params) { SCOPE_DM },
      create_ticket_servicebot: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_RAISE_A_TICKET_IN_GROUP: -> (_params) { ',scope:channel' },
      FS_SERVICE_BOT_RAISE_A_TICKET_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_CREATE_TICKET_ACTION_IN_GROUP: -> (_params) { ',scope:channel' },

      FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_GROUP: -> (_params) { ',scope:channel' },
      FS_SERVICE_BOT_TICKET_GROUP_FIELD_CHANGED_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_GROUP: -> (_params) { ',scope:channel' },
      FS_SERVICE_BOT_TICKET_AGENT_FIELD_CHANGED_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_GROUP: -> (_params) { ',scope:channel' },
      FS_SERVICE_BOT_TICKET_NESTED_FIELD_CHANGED_IN_DM: -> (_params) { SCOPE_DM },

      FS_SERVICE_BOT_RAISE_TICKET_FEEDBACK_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP: -> (_params) { ',scope:channel' },

      FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_DM_CONTINUE: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_GROUP_CONTINUE: -> (_params) { ',scope:channel' },
      FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_DM_SUBMIT: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_GROUP_SUBMIT: -> (_params) { ',scope:channel' },

      FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_GROUP: -> (_params) { ',scope:channel' },
      FS_SERVICE_BOT_SERVICE_REQUEST_NESTED_FIELD_CHANGED_IN_DM: -> (_params) { SCOPE_DM },

      FS_SERVICE_BOT_OPEN_REPLY_MODAL_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_OPEN_PRIVATE_NOTE_MODAL_IN_DM: -> (_params) { SCOPE_DM },

      FS_SERVICE_BOT_SLACK_OPEN_UPDATE_TICKET_MODAL_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SLACK_UPDATE_TICKET_PROPERTIES_IN_DM: -> (_params) { SCOPE_DM },

      FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_MORE_SOLUTION_ARTICLES_IN_DM: -> (_params) { SCOPE_DM },

      FS_SERVICE_BOT_SLACK_OPEN_APPROVAL_STATUS_MODAL_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SLACK_OPEN_REQUESTED_ITEMS_MODAL: -> (_params) { SCOPE_DM },

      FS_SERVICE_BOT_SLACK_OPEN_APPROVE_MODAL_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SLACK_OPEN_REJECT_MODAL_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SLACK_APPROVAL_REJECT_IN_DM: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SLACK_APPROVAL_APPROVE_IN_DM: -> (_params) { SCOPE_DM },

      va_not_configured: -> (_params) { ',scope:hm/notify' },

      app_mention: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      message_received: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      solution_articles: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      service_items: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      static_actions: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      smalltalk: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      unknown: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      gibberish: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      hybrid: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      MESSAGE: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      FEEDBACK: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      FORM_FALLBACK: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      UNKNOWN: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      SUGGEST_TICKET_CREATION: -> (params) { ",scope:#{params[:channel_context][:scope]}" },

      FS_SERVICE_BOT_SEARCH_SERVICE_ITEMS_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
      FS_SERVICE_BOT_MORE_SERVICE_ITEMS_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
      FS_SERVICE_BOT_SEARCH_SOLUTION_ARTICLES_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
      FS_SERVICE_BOT_MORE_SOLUTION_ARTICLES_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
      FS_SERVICE_BOT_SLACK_APPROVAL_OPEN_OTHER_DETAILS_MODAL: -> (params) { ",scope:#{params[:action_block][:scope]}" },
      FS_SERVICE_BOT_SLACK_APPROVAL_OTHER_DETAILS_NEXT: -> (params) { ",scope:#{params[:action_block][:scope]}" },
      FS_SERVICE_BOT_SLACK_APPROVAL_OTHER_DETAILS_PREV: -> (params) { ",scope:#{params[:action_block][:scope]}" }

    },
    ms_teams: {
        MESSAGE_RECEIVED: -> (params) { ",scope:#{params[:group_id] ? "group" : "dm" }" },
        ticket_reply: -> (_params) { SCOPE_DM },
        add_private_note: -> (_params) { SCOPE_DM },
        approval_approve: -> (params) { ",body:#{params[:approved_remark]}#{SCOPE_DM}" },
        approval_reject: -> (params) { ",body:#{params[:rejected_remark]}#{SCOPE_DM}" },
        approval_reply_note: -> (params) { ",body:#{params[:reply_note]}#{SCOPE_DM}" },
        approval_private_note: -> (params) { ",body:#{params[:private_note]}#{SCOPE_DM}" },
        sr_approval: -> (_params) { ',scope:hm/notify' },
        change_approval: -> (_params) { ',scope:hm/notify' },
        FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_STATUS_FORM_IN_DM: -> (_params) { SCOPE_DM },
        WORKSPACE_APP_DISCONNECTED: -> (_params) { SCOPE_DM },
        USER_APP_CONNECTED: -> (_params) { SCOPE_DM },
        USER_APP_DISCONNECTED: -> (_params) { SCOPE_DM },

        # Approval Action
        FS_SERVICE_BOT_MSTEAMS_OPEN_APPROVAL_FORM_IN_DM: -> (_params) { SCOPE_DM },
        FS_SERVICE_BOT_MSTEAMS_APPROVAL_REJECT_IN_DM: -> (_params) { SCOPE_DM },
        FS_SERVICE_BOT_MSTEAMS_APPROVAL_APPROVE_IN_DM: -> (_params) { SCOPE_DM },
        # Approval Action

        # Group scope
        FS_SERVICE_BOT_MSTEAMS_SEARCH_SERVICE_ITEMS_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_MORE_SERVICE_ITEMS_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_SEARCH_SOLUTION_ARTICLES_IN_GROUP:  -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_MORE_SOLUTION_ARTICLES_IN_GROUP:  -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_FETCH_TICKET_IN_GROUP:  -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_ASSOCIATE_GROUP_CHANNEL: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_GROUP:-> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_OPEN_UPDATE_TICKET_FORM_IN_GROUP:-> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_UPDATE_TICKET_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_FETCH_GROUP_TICKETS: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_ADD_REPLY_OR_NOTE_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        # Group scope

        # Dm scope
        FS_SERVICE_BOT_MSTEAMS_ADD_REPLY_OR_NOTE_IN_DM: -> (_params) { SCOPE_DM },
        FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM: -> (_params) { SCOPE_DM },
        FS_SERVICE_BOT_TEAMS_OCS_TICKET_PRIVATE_NOTE_IN_DM: -> (_params) { SCOPE_DM },
        FS_SERVICE_BOT_MSTEAMS_SEARCH_SERVICE_ITEMS_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_MORE_SERVICE_ITEMS_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_SEARCH_SOLUTION_ARTICLES_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_MORE_SOLUTION_ARTICLES_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_FETCH_APPROVAL: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_REQUESTER_FILTER_TICKETS: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_AGENT_FILTER_TICKETS: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_AGENT_SHOW_REQUESTED_TICKETS_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_AGENT_SHOW_ASSIGNED_TICKETS_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_FETCH_TICKET_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_PLACE_SERVICE_REQUEST_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_REQUESTED_ITEM_FORM_SUBMIT_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_RAISE_A_TICKET_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        # Dm scope

        FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_CONTINUE_IN_DM: -> (params) { ",scope:#{params[:action_block][:scope]}" },
        FS_SERVICE_BOT_MSTEAMS_OPEN_INCIDENT_FORM_CONTINUE_IN_GROUP: -> (params) { ",scope:#{params[:action_block][:scope]}" },

        WORKSPACE_APP_CONNECTED: -> (_params) { SCOPE_DM },

        open_ticket_form: -> (_params) { SCOPE_DM },
        raise_incident: -> (_params) { SCOPE_DM },
        construct_sr_info: -> (_params) { SCOPE_DM },
        construct_sr_form: -> (_params) { SCOPE_DM },
        place_sr_order: -> (_params) { SCOPE_DM },
        construct_incident_info: -> (_params) { SCOPE_DM },
        search_service_item: -> (_params) { SCOPE_DM },
        search_solution_article: -> (_params) { SCOPE_DM },
        more_service_items: -> (_params) { SCOPE_DM },
        more_solution_articles: -> (_params) { SCOPE_DM },

        # notifications
        ticket_status_or_priority_changed: -> (_params) { ',scope:hm/notify' },
        group_updated: -> (_params) { ',scope:hm/notify' },
        # notifications

        # Group handlers
        associate: -> (_params) { ',scope:group' },
        dissociate: -> (_params) { ',scope:group' },
        reassociate: -> (_params) { ',scope:group' },
        fetch_group_tickets: -> (_params) { ',scope:group' },
        fetch_tickets: -> (_params) { ',scope:group' },
        # Group handlers

        # Intents
        solution_articles: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        service_items: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        static_actions: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        smalltalk: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        unknown: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        gibberish: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        hybrid: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        loading: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        solution_articles_multiturn: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        service_request_multiturn: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        create_service_request_partial_form: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        review_service_request: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        create_service_request: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        create_service_request_edited: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
        create_service_request_complex_form: -> (params) { ",scope:#{params[:channel_context][:scope]}" }
        # Intents
      },
    support_portal: {
      MESSAGE_RECEIVED: -> (_params) { SCOPE_DM },
      MESSAGE: -> (_params) { SCOPE_DM },
      # Intents
      solution_articles: -> (_params) { SCOPE_DM },
      smalltalk: -> (_params) { SCOPE_DM },
      solution_articles_multiturn: -> (_params) { SCOPE_DM },
      unknown: -> (_params) { SCOPE_DM },
      static_actions: -> (_params) { SCOPE_DM },
      service_items: -> (_params) { SCOPE_DM },
      create_service_request: -> (_params) { SCOPE_DM },
      service_request_multiturn: -> (_params) { SCOPE_DM },
      create_service_request_partial_form: -> (_params) { SCOPE_DM },
      create_service_request_complex_form: -> (_params) { SCOPE_DM },
      review_service_request: -> (_params) { SCOPE_DM },
      loading: -> (_params) { SCOPE_DM },
      FORM_FALLBACK: -> (_params) { SCOPE_DM },
      FEEDBACK: -> (_params) { SCOPE_DM },
      MESSAGE: -> (_params) { SCOPE_DM },
      CREATE_SERVICE_REQUEST: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_REJECT: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_NO: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SUPPORT_PORTAL_SEARCH: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SUPPORT_PORTAL_PLACE_SERVICE_REQUEST: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SUPPORT_PORTAL_EDIT_SERVICE_REQUEST: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SUPPORT_PORTAL_RAISE_A_TICKET: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_TICKETS: -> (_params) { SCOPE_DM },
      FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS: -> (_params) { SCOPE_DM }
    },
    gchat: {
      app_mention: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      message_received: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      solution_articles: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      service_items: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      static_actions: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      smalltalk: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      unknown: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      loading: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      service_request_multiturn: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      create_service_request: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      create_service_request_edited: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      create_service_request_partial_form: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      create_service_request_complex_form: -> (params) { ",scope:#{params[:channel_context][:scope]}" },
      review_service_request: -> (params) { ",scope:#{params[:channel_context][:scope]}" }
    }
  }.with_indifferent_access

  def initialize(type:, params:, source: :slack, event_type: nil, freddy_message_id: nil, submitted_response: nil)
    @type = type
    @params = params
    @source = source
    @event_type = event_type.presence || ""
    @freddy_message_id = freddy_message_id.presence || ""
    @submitted_response = submitted_response.presence || ""
  end

  def call
    FsLogger.virtual_agent(logging_text) if tracked_action?
  rescue StandardError => e
    Rails.logger.info("Error while logging Virtual agent metric with uuid: #{Thread.current[:message_uuid]}, message: #{e.message}")
  end

  private

  def tracked_action?
    EVENTS_MAP.dig(@source, @type).present?
  end

  def logging_text
    common_params + EVENTS_MAP[@source][@type].call(@params) + ",evt:#{@event_type},fid:#{@freddy_message_id},sub_res:#{@submitted_response}"
  end

  def common_params
    "acc_id:#{Account.current.id},usr_id:#{user_id},act:#{@type.downcase},src:#{@source}"
  end

  def user_id
    @params[:user_id].presence || User.current&.id
  end

  def self.copilot_body(params)
    ticket_id = fetch_ticket_id(params)
    return unless ticket_id
    {
      ticket_id: ticket_id,
      created_at: Time.zone.now
    }.merge(params.dup.symbolize_keys.slice(*ALLOWED_EXTRA_PARAMS)).to_json
  end

  def self.ticket_summary_copilot_body(params)
    ticket_id = fetch_ticket_id(params)
    return unless ticket_id
    {
      ticket_id: ticket_id,
      summary: params[:summary],
      initiated_by: params[:initiated_by],
      regenerated: params[:regenerated]
    }.compact.to_json
  end

  def self.fetch_ticket_id(params)
    params.dig('context', 'ticket_id') || (params[:module_id] if params[:module_name] == 'Ticket')
  end
end
