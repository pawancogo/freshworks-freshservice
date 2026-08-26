# frozen_string_literal: true
module ServiceBot::Constants
  FS_REQUESTER_ACTIONS = 'fservice_requester_actions'
  SOLUTION_ARTICLES_SIZE = 10

  INTERACTIVE_CONTENT_TYPE = 'INTERACTIVE'
  TEXT_CONTENT_TYPE = 'TEXT'

  FREDDY_EMAIL_SUGGESTER = 'email_suggest_articles'
  FREDDY_VIRTUAL_AGENT_FEATURE = 'virtual_agent'
  FREDDY_TICKET_SUMMARY = 'ticket_summarization'
  FREDDY_REPLY_SUGGESTER = 'ticket_reply_suggester'
  KBASE_INSIGHTS_V2 = 'fs_conversational_insights'
  FS_VA_GEN_AI = 'fs_va_gen_ai'
  COLLABORATION_CONVERSATION_SUMMARY = 'ticket_conversation_summary'

  TRUNCATED_TEXT_SIZE = 500
  SLACK_MAX_TEXT_SIZE = 3000
  DEFAULT_TEMPLATE_VERSION = '2.0'
  APP_CONNECTED = 'APP_CONNECTED'
  MESSAGE_RECEIVED = 'MESSAGE_RECEIVED'
  TASK_MODULE = 'TASKS'
  MESSAGE_EXTENSIONS = 'MESSAGE_EXTENSIONS'
  TAB = 'TAB'

  # Task module actions
  SR_TASK_ACTIONS = %w(construct_sr_info construct_sr_form place_sr_order).freeze
  INCIDENT_TASK_ACTIONS = %w(open_ticket_form construct_incident_info raise_incident).freeze # construct_incident_info can be removed later in 60 days

  # Form validation constants
  MAX_LENGTH_STRING = 255.freeze
  MAX_LENGTH_PARAGRAPH = 65535.freeze

  # MSTeam task module specific popup size
  TASK_ACTION_VS_POPUP_SIZE = {
      construct_sr_info: {width: 'small'},
      place_sr_order_v2: {width: 'small'},
      raise_incident_v2: {width: 'small'}
  }

  # Allow upto 8 bytes size of integer. ie -9223372036854775808 to 9223372036854775807
  INTEGER_RANGE = /\A(?:-9223372036854775808|-?(?:\d{0,18}|(?!922337203685477580[8-9]|92233720368547758[1-9]|92233720368547759|922337203685477[6-9]|92233720368547[8-9]|9223372036854[8-9]|922337203685[5-9]|92233720368[6-9]|92233720369|922337203[7-9]|92233720[4-9]|9223372[1-9]|922337[3-9]|92233[8-9]|9223[4-9]|922[4-9]|92[3-9]|9[3-9])\d{19}))\z/.freeze

  # Custom validation constants
  CUSTOM_FIELD_VALIDATES = {
      custom_url: {format: {with: URI::regexp(%w(http https)), message: I18n.t('answer_bot.validation_messages.invalid_url'), allow_blank: true}},
      custom_number: {format: {with: INTEGER_RANGE, message: I18n.t('answer_bot.validation_messages.invalid_number'), allow_blank: true}},
      custom_decimal: {format: {with: /\A\d{1,8}(?:\.\d{0,2})?\z/, message: I18n.t('answer_bot.validation_messages.invalid_decimal'), allow_blank: true}}
  }.freeze

  FREDDY_FEEDBACK_PAYLOAD_TYPE = 'system42-feedback-v3'.freeze
end
