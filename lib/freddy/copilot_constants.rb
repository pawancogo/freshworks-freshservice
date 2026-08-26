# frozen_string_literal: true

module Freddy
  # Central mapping for Copilot analytics: context_type, feature_type, action, event_type.
  # Used by PushToCentral (freddy_copilot_usage_activity), CopilotReportsGenerate,
  # metrics handlers, and ticket/suggestion controllers.
  module CopilotConstants
    # Support article URLs
    METRIC_CALCULATION_LEARN_MORE_URL = 'https://support.freshservice.com/support/solutions/articles/50000011789-evaluating-copilot-performance'

    # Metric formatting thresholds
    TICKET_COUNT_THRESHOLDS = [500, 1000, 2000, 5000, 10000, 20000, 50000, 100000].freeze
    HOURS_ROUNDING_THRESHOLDS = [20, 30, 40, 50, 100, 200, 500, 1000].freeze

    # Freddy Copilot University Enroll URL
    UNIVERSITY_ENROLL_URL = 'https://university.freshworks.com/app/courses/6f0667e3-c48a-4bf1-af19-f2d9bb9f91db'

    # Time savings in minutes per action type
    TIME_SAVINGS = {
      ticket_summary: 5,
      ticket_translator: 5,
      reply_suggester: 10,
      resolution_notes: 5,
      article_generator: 15,
      kcr: 5,
      sts: 10,
      writing_assistant: 2
    }.freeze

    # Redis TTL for metric calculation stats
    METRIC_REDIS_TTL = 45.days.to_i

    TFS_TRAINING_PAYLOAD_STATUS = {
      success: 'SUCCESS',
      insufficient_data: 'INSUFFICIENT_DATA',
      partially_insufficient_data: 'PARTIALLY_INSUFFICIENT_DATA'
    }.freeze

    # Kafka consumer payload types
    EVENT_SERVICE_MAP = {
      'fs_copilot_usage_metric' => 'CopilotMetricService',
      'ex_feature_onboard' => 'FeatureOnboardingService',
      'ticket_field_model_training_status' => 'TfsTrainingStatusService'
    }.freeze
    EVENT_PAYLOAD_TYPES = EVENT_SERVICE_MAP.keys.freeze

    # Used by Freddy::Central::PushToCentral (feature lifecycle + license sync payloads).
    FRESHSERVICE = 'freshservice'
    FEATURE_MODEL = 'Features::Feature'

    FEATURE_PAYLOAD_TYPES = {
      create: 'feature_create',
      update: 'feature_update',
      destroy: 'feature_destroy'
    }.freeze

    CENTRAL_FEATURE_MAPPING = {
      ticket_field_suggester: 'fs_ticket_field_suggester',
      similar_incident_suggester: 'fs_agent_assist_similar_incident'
    }.freeze

    TFS_FIELD_PAYLOAD_TYPES = {
      create: 'fs_tfs_field_create',
      update: 'fs_tfs_field_update',
      destroy: 'fs_tfs_field_destroy'
    }.freeze
    TFS_MODEL = 'Account::TFS'
    TFS_CONFIG_TO_TICKET_FIELD = {
      'group_id' => :group
    }.freeze
    TFS_DEFAULT_FIELD_NAMES = %i[group category urgency priority impact].freeze
    TFS_DEFAULT_THRESHOLD = 'high'
    STS_DEFAULT_REGIONS = %w[us eu].freeze

    # Freddy features admin page path
    FREDDY_FEATURES_ADMIN_PATH = '/a/admin/freddy-features'

    # Banner Constants
    AVAILABLE_LICENSE_THRESHOLD = 20
    USAGE_PERCENTAGE_THRESHOLD = 0.30 # 30%

    # License Usage Report Constants
    TOP_AGENTS_LIMIT = 3
    METRICS_ASSISTED_TICKETS_THRESHOLD = 100
    KUDOS_TEAM_HOURS_THRESHOLD = 100
    BEST_TEAM_HOURS_THRESHOLD = 1000
    METRICS_PERIOD_DAYS = 30
    EMAIL_SENT_TTL = 5.days.to_i
    MIN_USED_LICENSE_THRESHOLD = 2

    # Short name => context_type string for metrics (e.g. CONTEXT_TYPES[:TRANSLATION] => 'translation'). Use CONTEXT_TYPES[:TRANSLATION], etc.
    CONTEXT_TYPES = {
      RESPONSE_SUGGESTER: 'response_suggester',
      SIMILAR_INCIDENT_SUGGESTER: 'similar_incident_suggester',
      TICKET_SUMMARY: 'ticket_summary',
      TICKET_FIELD_SUGGESTER: 'ticket_field_suggester',
      TICKET_RESOLUTION_NOTES: 'ticket_resolution_notes',
      ARTICLE_GENERATOR: 'article_generator',
      WRITING_ASSISTANT: 'writing_assistant',
      FREDDY_PIR: 'freddy_pir',
      TRANSLATION: 'translation',
      CONVERSATION_SUMMARY: 'conversation_summary',
      USER_PRIVILEGE_ACCESS: 'user_privilege_access',
    }.with_indifferent_access.freeze

    # Short name => feature_type display string. Use FEATURE_TYPES[:STS], FEATURE_TYPES[:TRS], etc.
    FEATURE_TYPES = {
      TRS: 'Reply Suggester',
      STS: 'Similar Ticket Suggester',
      SUMMARY: 'Summary Generator',
      TFS: 'Ticket Field Suggester',
      RN: 'Resolution Note Generator',
      SAG: 'Solution Article Generator',
      WRITING_ASSISTANT: 'Writing Assistant',
      PIR: 'Post Incident Report Generator',
      TRANSLATOR: 'Translator',
      USER_PRIVILEGE_ACCESS: 'User Privilege Access'
    }.with_indifferent_access.freeze

    # context_type (from API/params) => feature_type display string. Used by CopilotReportsGenerate and freddy_tickets_helper.
    COPILOT_FEATURES = {
      response_suggester: FEATURE_TYPES[:TRS],
      similar_incident_suggester: FEATURE_TYPES[:STS],
      ticket_summary: FEATURE_TYPES[:SUMMARY],
      conversation_summary: FEATURE_TYPES[:SUMMARY],
      ticket_field_suggester: FEATURE_TYPES[:TFS],
      ticket_resolution_notes: FEATURE_TYPES[:RN],
      article_generator: FEATURE_TYPES[:SAG],
      writing_assistant: FEATURE_TYPES[:WRITING_ASSISTANT],
      freddy_pir: FEATURE_TYPES[:PIR],
      translation: FEATURE_TYPES[:TRANSLATOR],
      user_privilege_access: FEATURE_TYPES[:USER_PRIVILEGE_ACCESS]
    }.with_indifferent_access.freeze

    # Features gated behind mee_copilot_impact_roi_reports flag
    FLAGGED_FEATURES = %i[similar_incident_suggester ticket_field_suggester].freeze

    # Feature-grouped actions: easy to see what actions exist per feature.
    TRS_ACTIONS = {
      SUGGESTION_AVAILABLE: 'suggestion_available',
      REPLY_SUGGESTION_AVAILABLE: 'reply_suggestion_available',
      SUGGESTED_RESPONSE_ACCEPTED: 'suggested_response_accepted',
      SUGGESTED_SUMMARY_ACCEPTED: 'suggested_summary_accepted',
      MANUAL_REPLY: 'manual_reply',
      CANCELLED_RESPONSE: 'cancelled_response',
      SUGGESTION_AVAILABILITY: 'suggestion_availability',
      REPLY_USING_AI_BUTTON_CLICK: 'reply_using_ai_button_click',
      TRS_DROPDOWN_CLICKED: 'trs_dropdown_clicked'
    }.freeze

    STS_ACTIONS = {
      SUGGESTION_AVAILABLE: 'suggestion_available',
      ASSOCIATE_CHILD_TICKETS: 'associate_child_tickets',
      MERGE_TICKETS: 'merge_tickets',
      ASSIGN_TICKET: 'assign_ticket',
      ASSOCIATE_PROBLEM: 'associate_problem',
      ELIGIBLE_TICKET: 'eligible_ticket',
      SUGGESTION_SHOWN: 'suggestion_shown',
      BANNER_CLICKED: 'banner_clicked',
      SIMILAR_TICKET_CLICKED: 'similar_ticket_clicked',
      RESOLVED_TAB_CLICKED: 'resolved_tab_clicked',
      UNRESOLVED_TAB_CLICKED: 'unresolved_tab_clicked'
    }.freeze

    SUMMARY_ACTIONS = {
      TICKET_SUMMARY_USAGE: 'ticket_summary_usage',
      TICKET_SUMMARY_AUTOSAVE_ON_FREDDY_CALLBACK: 'ticket_summary_autosave_on_freddy_callback',
      SUGGESTED_SUMMARY_ACCEPTED: 'suggested_summary_accepted',
      TICKET_SUMMARY_DELETED: 'ticket_summary_deleted',
      TICKET_SUMMARY_UPDATED_MANUALLY: 'ticket_summary_updated_manually',
      TICKET_SUMMARY_ADDED_AS_NOTE: 'ticket_summary_added_as_note',
      TICKET_SUMMARY_IS_FORWARDED: 'ticket_summary_is_forwarded',
      CANCEL_CLICKED: 'cancel_clicked',
      TICKET_SUMMARY_CALLBACK: 'ticket_summary_callback'
    }.freeze

    TRANSLATOR_ACTIONS = {
      ELIGIBLE_TICKET: 'eligible_ticket',
      AUTO_TRANSLATED: 'auto_translated',
      MANUAL_TRANSLATED: 'manual_translated',
      REPLY_TRANSLATED: 'reply_translated',
      DETECTED_LANGUAGES_CHANGE: 'detected_languages_change',
      REPLY_TRANSLATE_TURNED_OFF: 'reply_translate_turned_off',
      REPLY_TRANSLATE_TURNED_ON: 'reply_translate_turned_on',
      PREVIEW_CLICKS: 'preview_clicks',
      REPLY_TRANSLATE_TURNED_OFF_AFTER_NUDGE: 'reply_translate_turned_off_after_nudge',
      REPLY_TRANSLATE_FAILED: 'reply_translate_failed'
    }.freeze

    RN_ACTIONS = {
      RESOLUTION_NOTES_USAGE: 'resolution_notes_usage',
      TICKET_RESOLUTION_NOTES_CALLBACK: 'ticket_resolution_notes_callback',
      SUGGESTED_RESPONSE_ACCEPTED: 'suggested_response_accepted'
    }.freeze

    SAG_ACTIONS = {
      ARTICLE_GENERATOR_CALLBACK: 'article_generator_callback',
      SUGGESTED_RESPONSE_ACCEPTED: 'suggested_response_accepted'
    }.freeze

    WRITING_ASSISTANT_ACTIONS = {
      WRITING_ASSISTANT_CALLBACK: 'writing_assistant_callback',
      SUGGESTED_RESPONSE_ACCEPTED: 'suggested_response_accepted'
    }.freeze

    PIR_ACTIONS = {
      FREDDY_PIR_CALLBACK: 'freddy_pir_callback',
      SUGGESTED_RESPONSE_ACCEPTED: 'suggested_response_accepted'
    }.freeze

    KB_INSIGHTS_ACTIONS = {
      PAGE_OPENED: 'page_opened',
      CUE_OPENED: 'cue_opened',
      CUE_ASSIGNED: 'cue_assigned'
    }.freeze

    USER_PRIVILEGE_ACTIONS = {
      FREDDY_INSIGHTS_PRIVILEGE_CHANGED: 'freddy_insights_privilege_changed',
      ANALYTICS_VIEW_TICKETS_PRIVILEGE_CHANGED: 'analytics_view_tickets_privilege_changed'
    }.freeze

    TFS_ACTIONS = {
      SUGGESTION_AVAILABLE: 'suggestion_available',
      GROUP_ACCEPTED: 'group_accepted',
      CATEGORY_ACCEPTED: 'category_accepted',
      PRIORITY_ACCEPTED: 'priority_accepted',
      IMPACT_ACCEPTED: 'impact_accepted',
      URGENCY_ACCEPTED: 'urgency_accepted'
    }.freeze

    USER_PRIVILEGE_ACCESS_ACTIONS = {
      FREDDY_INSIGHTS_PRIVILEGE_CHANGED: 'freddy_insights_privilege_changed',
      ANALYTICS_VIEW_TICKETS_PRIVILEGE_CHANGED: 'analytics_view_tickets_privilege_changed'
    }.freeze

    FEATURE_TYPE_IDS = {
      similar_incident_suggester: 1,
      ticket_resolution_notes: 2,
      ticket_field_suggester: 3,
      response_suggester: 4,
      translation: 5,
      ticket_summary: 6,
      conversation_summary: 6,
      article_generator: 7,
      writing_assistant: 8,
      freddy_pir: 9,
      user_privilege_access: 10,
      kb_insights: 11
    }.with_indifferent_access.freeze

    TRANSLATOR_METRIC_MAP = {
      preview_clicked: :PREVIEW_CLICKS,
      has_translation_error: :REPLY_TRANSLATE_FAILED,
      same_language_nudge_shown: :REPLY_TRANSLATE_TURNED_OFF_AFTER_NUDGE
    }.freeze
  end
end
