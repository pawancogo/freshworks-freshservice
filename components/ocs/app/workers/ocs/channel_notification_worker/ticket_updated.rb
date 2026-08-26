# frozen_string_literal: true

module Ocs
  module ChannelNotificationWorker
    class  TicketUpdated < BaseWorker
      sidekiq_options queue: :freshchannel_message, retry: 1

      def perform(args)
        Rails.logger.info("[ChannelNotificationWorker::TicketUpdated] args: #{args}")
        args[:channel_type] = 'slack' if args[:channel_type].blank?
        method_name = (args[:notification_type].present? && args[:notification_type].to_s.casecmp('preview').zero?) ?
                        "#{args[:channel_type]}_preview" : args[:channel_type]
        safe_send(method_name, args)
      end

      private

      def slack(args)
        Slack::DmScope::ResponseHandler.new(args).call
      end

      def ms_teams(args)
        MsTeams::DmScope::ResponseHandler.new(args).call
      end

      def slack_preview(args)
        Slack::DmScopePreview::ResponseHandler.new(args).call
      end

      def ms_teams_preview(args)
        MsTeams::DmScopePreview::ResponseHandler.new(args).call
      end
    end
  end
end
