# frozen_string_literal: true

module Itil
  class Announcement
    module Slack
      class SendToAudience
        DELAY = 1.minute
        MAX_REQUESTS = 1000
        def initialize(announcement:)
          @announcement = announcement
          @realm_workspace_id = @announcement.slack_configs.dig(:workspace_id)
        end

        def call
          @announcement.audience.each_with_index do |user, index|
            ServiceBot::Actions::PostMessage.new(payload: payload(user)).call
            delay(index)
          end
        end

        private

        def payload(user)
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: dm_context(user),
            template: :send_announcement,
            template_params: { announcement: @announcement }
          ).dm_payload
        end

        def dm_context(user)
          {
            user_email: user.email,
            channel_type: 'slack',
            realm_workspace_id: @realm_workspace_id
          }.compact
        end

        def delay(index)
          sleep(DELAY) if index > 0 && (index % MAX_REQUESTS).zero? # 1 minute delay for every 1000 requests, revisit.
        end
      end
    end
  end
end
