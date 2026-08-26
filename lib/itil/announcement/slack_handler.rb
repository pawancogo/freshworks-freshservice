# frozen_string_literal: true

module Itil
  class Announcement
    class SlackHandler
      def initialize(params:)
        @params = params
        @account = Account.current
      end

      def call
        return log_info if !announcement&.slack_enabled?
        send_to_channels
        send_to_audience
      end

      private

      def announcement
        @_announcement ||= @account.itil_announcements.find_by(id: @params[:announcement_id])
      end

      def send_to_audience
        Itil::Announcement::Slack::SendToAudience.new(announcement: announcement).call
      end

      def send_to_channels
        Itil::Announcement::Slack::SendToChannels.new(announcement: announcement).call
      end

      def log_info
        Rails.logger.info "uuid=#{Thread.current[:message_uuid]}, class=#{self.class}, params=#{@params.to_json}"
      end
    end
  end
end
