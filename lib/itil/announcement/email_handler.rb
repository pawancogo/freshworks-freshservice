# frozen_string_literal: true

module Itil
  class Announcement
    class EmailHandler
      def initialize(params:)
        @params = params
        @account = Account.current
      end

      def call
        return log_info unless announcement&.send_email
        send_to_audience
      end

      private

      def announcement
        @_announcement ||= @account.itil_announcements.find_by(id: @params[:announcement_id])
      end

      def send_to_audience
        Itil::Announcement::Email::SendToAudience.new(announcement: announcement).call
      end

      def log_info
        Rails.logger.info "uuid=#{Thread.current[:message_uuid]}, class=#{self.class}, params=#{@params.to_json}"
      end
    end
  end
end
