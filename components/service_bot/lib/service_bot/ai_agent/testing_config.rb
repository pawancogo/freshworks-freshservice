# frozen_string_literal: true

module ServiceBot
  module AiAgent
    class TestingConfig
      PLATFORM_HANDLERS = {
        'support_portal' => ServiceBot::AiAgent::TestingConfiguration::SupportPortal,
        'SLACK' => ServiceBot::AiAgent::TestingConfiguration::Slack,
        'MS_TEAMS' => ServiceBot::AiAgent::TestingConfiguration::Msteams
      }.with_indifferent_access.freeze

      attr_reader :config_handler

      def initialize(mapping:, ai_agent:, params: {})
        @mapping = mapping
        @ai_agent = ai_agent
        @params = params
        @config_handler = handler_class.new(mapping: @mapping, ai_agent: @ai_agent, params: @params)
      end

      delegate :call, to: :config_handler

      private

      def handler_class
        PLATFORM_HANDLERS[@mapping.channel] || ServiceBot::AiAgent::TestingConfiguration::BaseTestingConfiguration
      end
    end
  end
end
