# frozen_string_literal: true
module ServiceBot
  class DefaultVaTestingConfig
    DEFAULT_CONFIG = {
      testing_mode: true,
      testing_group: {
        start_date: nil
      }
    }.with_indifferent_access

    def initialize(platform, config)
      @platform = platform.to_sym
      @config = config.with_indifferent_access
    end

    def call
      default_config
    end

    private

    def default_config
      case @platform
      when :slack
        slack_config
      when :gchat
        gchat_config
      when :ms_teams
        ms_teams_config
      when :support_portal
        portal_config
      end
    end

    def default_config_with_start_date
      DEFAULT_CONFIG.deep_merge(testing_group: { start_date: Time.now.utc })
    end

    def default_portal_config
      DEFAULT_CONFIG.deep_merge(enabled: true, testing_group: { users: [User.current&.id], start_date: Time.now.utc })
    end

    def slack_config
      @config.deep_merge(default_config_with_start_date).with_indifferent_access
    end

    def gchat_config
      @config.deep_merge(default_config_with_start_date).with_indifferent_access
    end

    def ms_teams_config
      @config.deep_merge(inputs: default_config_with_start_date).with_indifferent_access
    end

    def portal_config
      @config.deep_merge(default_portal_config).with_indifferent_access
    end
  end
end
