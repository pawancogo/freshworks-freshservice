# frozen_string_literal: true

module Itil
  class Announcement
    module Slack
      class SendToChannels
        def initialize(announcement:)
          @announcement = announcement
          @realm_workspace_id = @announcement.slack_configs.dig(:workspace_id)
        end

        def call
          slack_channel_ids.each do |channel_id|
            ServiceBot::Actions::PostMessage.new(
              payload: payload(channel_id),
              send_as: send_as
            ).call
          end
        end

        private

        def payload(channel_id)
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: channel_context(channel_id),
            template: :send_announcement,
            template_params: { announcement: @announcement, act_as:  act_as}
          ).channel_payload
        end

        def channel_context(channel_id)
          {
            group_id: channel_id,
            channel_type: 'slack',
            act_as: act_as,
            realm_workspace_id: @realm_workspace_id
          }.compact
        end

        def slack_channel_ids
          @announcement.slack_configs[:channel_ids]
        end

        def act_as
          send_as ? :user : :bot
        end

        def send_as
          @announcement.slack_configs[:send_as].presence
        end
      end
    end
  end
end
