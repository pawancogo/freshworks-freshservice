# frozen_string_literal: true
# `supported?` method checks wherether particular configuration is supported channel and account wise
# channel_type: possible values [service_bot_slack, :msteams, :service_bot_gchat]
# intent_type possible values: [:smalltalk, :solution_articles, :service_items, :static_actions, :gibberish, :unknown]
# intent_options: added for layered intent types like static_actions [:educate_user, :greeting_with_educate_user, :report_incident]
# channel_user: defines which user to send freddy response to

# Example 1: returns true as slack has intent_type: smalltalk supported
# VirtualAgentConfig.supported?(
#   channel: :service_bot_slack,
#   config_type: :intents,
#   user: <user_obj>,
#   config_name: :smalltalk,
#   options: {} )

# Example 2: returns false as slack does not have intent_action: :show_my_tickets configured inside :static_actions intent
# VirtualAgentConfig.supported?(
#   channel: :service_bot_slack,
#   config_type: :intents,
#   user: <user_obj>,
#   config_name: :smalltalk,
#   options: { intent_action: :show_my_tickets } )

class VirtualAgentConfig
  class ServiceBotSlack
    def self.virtual_agent_toggle_enabled?
      application.configs['virtual_agent']
    end

    def self.notification_supported?(config_name, user_type, options = {})
      return false if options[:group_notify]   # returning false since Platform handles slack group notifications
      ch_config = channel_config(config_name, options)
      notification_configs.dig(ch_config)
    end

    def self.channel_config(config_name, options)
      VIRTUAL_AGENT_CONFIG_MATRIX.dig(:service_bot_slack, :notifications, options[:type], config_name).try(:to_sym)
    end

    def self.notification_configs
      configs = application.configs.deep_symbolize_keys
      configs.dig(:notifications)
    end

    def self.application
      Account.current.installed_app_data(:service_bot_slack)
    end
  end
  class MSTeams
    def self.application
      Account.current.installed_app_data(:msteams)
    end

    def self.notification_supported?(config_name, user_type, options = {})
      ch_config = channel_config(config_name, user_type, options)
      return notification_configs.dig(ch_config) if options[:type].eql?(:approval_notification) || options[:type].eql?(:agent_notification)
      notification_configs.dig(ch_config)
    end

    def self.channel_config(config_name, user_type, options)
      if options[:type].eql?(:approval_notification)
        VIRTUAL_AGENT_CONFIG_MATRIX.dig(:msteams, :notifications, options[:type], user_type, config_name).try(:to_sym)
      else
        VIRTUAL_AGENT_CONFIG_MATRIX.dig(:msteams, :notifications, options[:type], config_name).try(:to_sym)
      end
    end

    def self.notification_configs
      configs = application.configs.deep_symbolize_keys
      configs.dig(:inputs)
    end

    def self.virtual_agent_toggle_enabled?
      application.configs[:inputs][Integrations::Constants::MSTEAMS_ML_SUGGESTIONS]
    end
  end

  class ServiceBotGchat
    def self.virtual_agent_toggle_enabled?
      application.configs['virtual_agent']
    end

    def self.notification_supported?(config_name, user_type, options = {})
      return false if options[:group_notify]   # returning false since Platform handles gchat group notifications
      ch_config = channel_config(config_name, options)
      notification_configs.dig(ch_config)
    end

    def self.channel_config(config_name, options)
      VIRTUAL_AGENT_CONFIG_MATRIX.dig(:service_bot_gchat, :notifications, options[:type], config_name).try(:to_sym)
    end

    def self.notification_configs
      configs = application.configs.deep_symbolize_keys
      configs.dig(:notifications)
    end

    def self.application
      Account.current.installed_app_data(:service_bot_gchat)
    end
  end

  CHANNEL_PRIVILEGE_MAP = {
    service_bot_slack: VirtualAgentConfig::ServiceBotSlack,
    msteams: VirtualAgentConfig::MSTeams,
    service_bot_gchat: VirtualAgentConfig::ServiceBotGchat
  }.freeze

  class << self
    def supported?(user: User.current, channel: , config_type:, config_name:, options: {})
      VirtualAgentConfig.new(user: user, channel: channel, config_type: config_type, config_name: config_name, options: options).supported?
    end
  end

  def initialize(user:, channel:, config_type:, config_name:, options: {})
    @account = Account.current
    @user = user
    @channel = channel
    @config_type = config_type
    @config_name = config_name
    @options = options.deep_symbolize_keys
    @workspace_id = @options.dig(:workspace_id)
  end

  def supported?
    log_va_config
    CHANNEL_PRIVILEGE_MAP[@channel].application && config_type_condition
  end

  private

  def log_va_config
    Rails.logger.debug(':::::::::: VA CONFIG CHECK ::::::::')
    Rails.logger.debug("Account : #{Account.current.full_domain}")
    Rails.logger.debug("Notify To: #{@user.try(:email)}")
    Rails.logger.debug("User Type: #{user_type}")
    Rails.logger.debug("config_type: #{@config_type}")
    Rails.logger.debug("config_name : #{@config_name}")
    Rails.logger.debug("options : #{@options}")
    Rails.logger.debug("channel_config : #{channel_config}")
    Rails.logger.debug("config_type_condition : #{CHANNEL_PRIVILEGE_MAP[@channel].application ? config_type_condition : "#{@channel} not installed"}")
  rescue StandardError => error
    Rails.logger.info(error.to_s)
  end

  def config_type_condition
    case @config_type
    when :intents
      intent_supported?
    when :notifications
      notification_supported?
    end
  end

  def notification_supported?
    CHANNEL_PRIVILEGE_MAP[@channel].notification_supported?(@config_name, user_type, @options)
  end

  def intent_supported?
    virtual_agent_feature_enabled? && virtual_agent_enabled? && intent_type_configured?
  end

  def virtual_agent_enabled?
    return current_workspace_va_enabled? if @channel.eql?(:service_bot_slack)
    CHANNEL_PRIVILEGE_MAP[@channel].virtual_agent_toggle_enabled?
  end

  def current_workspace_va_enabled?
    ServiceBot::Slack::CurrentWorkspace.new(workspace_id: @workspace_id).virtual_agent_enabled?
  end

  def intent_type_configured?
    (@config_name == :static_actions) ? static_action_configured? : channel_config
  end

  # intent_type: :static_actions and intent_action check
  def static_action_configured?
    channel_config && channel_config[@options[:intent_action]]
  end

  def virtual_agent_feature_enabled?
    @account.features_included?(:virtual_agent)
  end

  # Group notifications are by default agent notifications
  # Group notifications should be invoked irrespective of user is present.
  def user_type
    (@options[:group_notify] || @user.try(:agent?)) ? :agent : :requester
  end

  # returns channel specific cofiguration
  def channel_config
    @_channel_config ||= VIRTUAL_AGENT_CONFIG_MATRIX.dig(@channel, @config_type, user_type, @config_name)
  end
end
