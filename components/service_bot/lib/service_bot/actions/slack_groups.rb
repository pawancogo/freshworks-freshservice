# frozen_string_literal: true

module ServiceBot
  module Actions
    class SlackGroups < BaseCollabGroups
      # sample params
      # {
      #   types: 'PRIVATE,PUBLIC',
      #   realm: 'slack',
      #   act_as: 'bot'/'user',
      #   limit: 100
      #   cursor: "12"
      # }

      private

      def realm
        'slack'
      end

      def act_as
        (check_slack_user_oauth_status == 1) ? 'user' : 'bot'
      end

      def check_slack_user_oauth_status
        response = ServiceBot::Actions::ChannelUser.new(params: { user_email: User.current.email }).call
        return 0 unless response.is_a?(Hash)
        response.dig('data', 'item', 'realms', 'slack', 'status').to_i
      rescue StandardError => e
        Rails.logger.error "Error checking Slack OAuth status for #{User.current.email}: #{e.message}"
        0
      end

      def jwt_payload
        super.merge("user_email": User.current.email)
      end
    end
  end
end
