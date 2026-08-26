# frozen_string_literal: true

module ServiceBot
  class VaTestingConfig
    PLATFORM_HANDLERS = {
      'slack' => ServiceBot::VaTestingConfiguration::Slack,
      'ms_teams' => ServiceBot::VaTestingConfiguration::Msteams,
      'gchat' => ServiceBot::VaTestingConfiguration::Gchat,
      'support_portal' => ServiceBot::VaTestingConfiguration::Portal
    }.with_indifferent_access.freeze

    attr_reader :config_handler

    def initialize(platform, config, params = {})
      @platform = platform
      @config = config
      @params = params
      @config_handler = PLATFORM_HANDLERS[@platform.to_s.downcase].new(@platform, @config, @params)
    end

    delegate :call, to: :config_handler
  end
end
