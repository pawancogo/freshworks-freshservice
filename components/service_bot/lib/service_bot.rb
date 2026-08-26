# frozen_string_literal: true
require "service_bot/engine"

module ServiceBot
  # Regex to add link to mail, http and tel
  MESSAGE_LINK_SEARCH_REGEX = %r/<((?:mailto:|https?:\/\/|tel:)[^\s|]+)\|([^\s|]+)>/
  MESSAGE_LINK_TAG_MODIFIER = '<a href=\1>\2</a>'

  # Regex to find the user string in the message ex.<@U02420KALA0>
  MESSAGE_USER_STRING_SEARCH_REGEX = /<@.*?>/

  # Regex to find the FC string in the message ex.<FC_EMAIL:sample@freshservice.com>
  MESSAGE_FC_TAG_SEARCH_REGEX = /<FC.*?>/

  # Regex to find the channel/here mention string in the message ex.<!here> <!channel>
  MESSAGE_CHANNEL_HERE_MENTION_SEARCH_REGEX = /<!.*?>/

  # Regex to find the bot mention string in the message ex. <at>ServiceBot</at> help
  MESSAGE_BOT_MENTION_SEARCH_REGEX = %r{<at>.*?</at>}

  # Regex to extract channel name
  MESSAGE_SLACK_CHANNEL_NAME_SEARCH_REGEX = /<[^>]+\|([^>]+)?>/

  # Regex to extract profile unique ID of user
  MESSAGE_USER_ID_STRING_SEARCH_REGEX = /<@(.+?)>/

  # Regex to strip Slack archive links from messages (used when images are pasted)
  # Example: [https://workspace.slack.com/archives/C123/p456](https://workspace.slack.com/archives/C123/p456)
  SLACK_ARCHIVE_LINK_REGEX = %r{\[https:\/\/\S+\.slack\.com\/archives\/\S+\]\(https:\/\/\S+\.slack\.com\/archives\/\S+\)}

  SERVICEBOT_NOTIFICATION_THREAD = 'SERVICEBOT_NOTIFICATION_THREAD:%{user_id}:%{fs_display_id}:%{notification_type}:%{scope}'

  MAX_OTHER_DETAILS = 15
  APPROVABLE_MIN_DEFAULT_FIELDS = %w(status priority total_cost approval_requested_by requested_for)
  APPROVABLE_DEFAULT_FIELDS = APPROVABLE_MIN_DEFAULT_FIELDS + ['agent']
  APPROVABLE_TICKET_FIELDS = %w(urgency impact group department category source)

  # Slack modal allows only 100 section
  # 95 section for attachments and custom_fields
  # 5 section for service_item title , pagination_details (Showing 1 - 100 of 200) , pagination buttons (previous and next), attachments title and divider
  MAX_SLACK_MODAL_OTHER_DETAILS = 95

  # Ms-teams modal max limit to display 100 custom_fields since we have a payload size 28 KB limit
  MAX_MSTEAMS_OTHER_DETAILS = 100

  LOADING_DELAY = 4

  LOADING_DELAY_SLACK = 1

  LOADING_DELAY_MS_TEAMS = 2

  LOADING_DELAY_GCHAT = 1

  STREAMING_DELAY = 4

  TYPING_EVENTS_COUNT = 5

  # Google Chat ships 4 typing pulses per the product mock; Slack/MS Teams keep the default of 5.
  TYPING_EVENTS_COUNT_GCHAT = 4

  STREAMING_MAX_RETRIES = 3

  INVALID_STREAM_ID = 'INVALID'

  EVENT_SOURCE = {
    ms_teams: 'freshchannels::ms_teams',
    portal: 'freshservice::portal',
    support_portal: 'freshservice::support_portal',
    slack: 'freshchannels::slack',
    gchat: 'freshchannels::gchat'
  }

  SUPPORT_PORTAL_ACTION_IDS_URLS = {
    "FS_SERVICE_BOT_SUPPORT_PORTAL_SEARCH": '/support/search',
    "FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_TICKETS": '/support/tickets',
    "FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS": '/support/approvals/pending',
    "FS_SERVICE_BOT_SUPPORT_PORTAL_PLACE_SERVICE_REQUEST": '/support/catalog/items',
    "FS_SERVICE_BOT_SUPPORT_PORTAL_EDIT_SERVICE_REQUEST": '/support/catalog/items',
    "FS_SERVICE_BOT_SUPPORT_PORTAL_RAISE_A_TICKET": '/support/tickets/new'
  }
  # Conversational sr partial form filling messages
  PARTIAL_FORM_MESSAGE = {
    EXIT_DETECTED: 'integrations.slack_template.exit_detection',
    FORM_FILLING_TOO_MANY_TURNS: 'integrations.slack_template.too_many_turns_failure',
    POST_FORM_FILLING_OTHERS: 'integrations.slack_template.review_correction',
    POST_FORM_FILLING_EDIT_FAILURE: 'integrations.slack_template.review_correction',
    INVALID: 'integrations.slack_template.invalid',
    FAILURE_FORM_FILLING: 'integrations.slack_template.internal_issue'
  }.with_indifferent_access

  PARTIAL_FORM_MESSAGE.default = PARTIAL_FORM_MESSAGE[:INVALID]

  PARTIAL_FORM_BUTTON_LABEL = {
    EXIT_DETECTED: nil,
    FORM_FILLING_TOO_MANY_TURNS: 'integrations.slack_template.edit_form',
    POST_FORM_FILLING_OTHERS: 'integrations.slack_template.edit_draft',
    POST_FORM_FILLING_EDIT_FAILURE: 'integrations.slack_template.edit_draft',
    INVALID: 'integrations.slack_template.edit_form',
    FAILURE_FORM_FILLING: 'integrations.slack_template.add_details'
  }.with_indifferent_access

  MESSAGE_TRANSLATIONS = {
    'ATTACHMENT_SIZE_EXCEEDED'     => 'answer_bot.templates.attachment_size_exceeded',
    'ATTACHMENT_LIMIT_EXCEEDED'    => 'answer_bot.templates.attachment_count_exceeded',
    'ATTACHMENT_FORMAT_NOT_SUPPORTED' => 'answer_bot.templates.attachment_format_not_supported'
  }.freeze

  PARTIAL_FORM_BUTTON_LABEL.default = PARTIAL_FORM_BUTTON_LABEL[:INVALID]
  MS_TEAMS_STABLE_VERSION = 'V6'
  MS_TEAMS_BETA_VERSION = 'V7'
  MS_TEAMS_RSC_PERMISSION_VERSION = 'V5'
  SLACK_BETA_VERSION = '5'
  SLACK_STABLE_VERSION = '3'
  SLACK_ATTACHMENT_VERSION = '3'
  SLACK_REACTIONS_WRITE_VERSION = '4'
  GCHAT_STABLE_VERSION = '1'
  GCHAT_ATTACHMENT_VERSION = '1'
  SNIPPET_LENGTH = 2500
  SLACK_MAX_SECTIONS = 50
  SUMMARIZATION_STATUS = 'SUMMARY_RESPONSE'
  GEN_AI_INTENT_TYPES = %w[solution_articles solution_articles_multiturn unknown service_items service_request_multiturn create_service_request create_service_request_edited create_service_request_partial_form create_service_request_complex_form review_service_request error hybrid]
  FREDDY_GENAI_SA_STATUSES = %w[SUMMARIZED_CONTENT SUMMARIZED_WITHOUT_RELEVANCE SUMMARY_RESPONSE FOLLOWUP_QUESTION_RESPONSE SORRY_RESPONSE NEED_MORE_CONTEXT_RESPONSE ACKNOWLEDGEMENT_RESPONSE MISC_RESPONSE]
  def self.sanitize(query_text)
    query_text.to_s.gsub(MESSAGE_USER_STRING_SEARCH_REGEX, '').gsub(MESSAGE_CHANNEL_HERE_MENTION_SEARCH_REGEX, '')
              .gsub(MESSAGE_BOT_MENTION_SEARCH_REGEX, '')
              .squish
  end

  def self.sanitize_all(query_text)
    sanitize(query_text).gsub(MESSAGE_FC_TAG_SEARCH_REGEX, '').squish
  end

  def self.email_from_params(params)
    params.dig(:channel_context, :user_email)
  end

  def self.ms_teams_install_version
    return MS_TEAMS_BETA_VERSION if Account.current.mee_multi_modal_support?
    MS_TEAMS_STABLE_VERSION
  end

  def self.prevent_unfurl
    {
      unfurl_links: false,
      unfurl_media: false,
      link_names: false
    }
  end

  def self.slack_install_version
    return SLACK_BETA_VERSION if Account.current.mee_multi_modal_support?
    Account.current.mee_slack_reactions_write? ? SLACK_REACTIONS_WRITE_VERSION : SLACK_STABLE_VERSION
  end

  def self.gchat_install_version
    GCHAT_STABLE_VERSION
  end

  def self.thread_unique_ref_id(user_id, fs_display_id, notification_type, scope)
    SERVICEBOT_NOTIFICATION_THREAD % { user_id: user_id, fs_display_id: fs_display_id, notification_type: notification_type, scope: scope}
  end

  def self.va_scope_switch_ref_id(conversation_id)
    Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: conversation_id }
  end
end
