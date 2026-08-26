# frozen_string_literal: true

module Ocs
  module ChannelNotificationWorker
    class TicketCreated < BaseWorker
      sidekiq_options queue: :freshchannel_message, retry: 1

      def perform(args)
        args[:channel_type] = 'slack' if args[:channel_type].blank?
        (args[:notification_type].present? && (args[:notification_type].to_s.casecmp('preview').zero?)) ?
          safe_send("#{args[:channel_type]}_preview_notification", args)
          : safe_send(args[:channel_type], args)
      end

      private

      def slack(args)
        Slack::DmScope::NotifyUsers.new(args).call
      end

      def ms_teams(args)
        MsTeams::DmScope::NotifyUsers.new(args).call
      end

      def slack_preview_notification(args)
        Slack::DmScopePreview::NotifyTestUser.new(args).call
      end

      def ms_teams_preview_notification(args)
        MsTeams::DmScopePreview::NotifyPreviewUser.new(args).call
      end
    end
  end
end
