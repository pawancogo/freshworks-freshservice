# frozen_string_literal: true

module ServiceBot::ChannelConstants
  GCHAT_EXT_CH_THREAD_ID_KEY = :ext_ch_thread_id
  # freddy channel identifier vs fs channel identifier
  CHANNEL_NAME = {
    'SLACK' => :service_bot_slack,
    'MS_TEAMS' => :msteams,
    'GCHAT' => :service_bot_gchat
  }

  VA_METRICS_CHANNEL_NAME = {
    'service_bot_slack' => :slack,
    'msteams' => :ms_teams,
    'service_bot_gchat' => :gchat
  }.with_indifferent_access

  CHANNEL_HANDLER = {
    service_bot_slack: ServiceBot::Slack::Notifications::DmHandler,
    msteams: ServiceBot::Msteams::Notifications::GroupHandler,
    service_bot_gchat: ServiceBot::Gchat::Notifications::DmHandler
  }.with_indifferent_access

  AI_AGENT_STUDIO_PRODUCT_CHANNEL_ID = {
    SLACK: 27,
    MS_TEAMS: 28,
    support_portal: 29
  }.with_indifferent_access.freeze

  ERRORS = {
    SLACK: {
      va_not_configured: 'integrations.service_bot.slack.va_not_configured',
      unknown_user: 'integrations.service_bot.slack.unknown_user',
      not_supported: 'integrations.service_bot.slack.not_supported',
      test_mode_access_denied: 'integrations.service_bot.test_mode_access_denied'
    },
    MS_TEAMS: {
      va_not_configured: 'answer_bot.request_access_denied',
      unknown_user: 'answer_bot.inactive_user',
      not_supported: 'answer_bot.not_supported',
      try_again: 'answer_bot.try_again',
      test_mode_access_denied: 'integrations.service_bot.test_mode_access_denied'
    },
    GCHAT: {
      va_not_configured: 'integrations.service_bot.gchat.va_not_configured',
      unknown_user: 'integrations.service_bot.gchat.unknown_user',
      not_supported: 'integrations.service_bot.gchat.not_supported',
      test_mode_access_denied: 'integrations.service_bot.test_mode_access_denied'
    }
  }.with_indifferent_access
end
