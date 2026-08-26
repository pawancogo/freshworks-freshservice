# frozen_string_literal: true

module ServiceBot
  module Slack
    class WhitelistNotificationService
      def initialize(group_ids:)
        @group_ids = group_ids
        @realm = 'slack'
      end

      def notify
        @group_ids.each do |group_id|
          ServiceBot::Actions::PostMessage.new(payload: notification_payload(group_id)).call
        end
      end

      private

      def notification_payload(group_id)
        ServiceBot::Actions::MessagePayloadFactory.new(
          context: { channel_type: @realm, group_id: group_id },
          template: :simple_message,
          template_params: { message: I18n.t('answer_bot.templates.channel_whitelist_notification') }
        ).channel_payload
      end
    end
  end
end
