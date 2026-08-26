# frozen_string_literal: true

module Email
  module Outbound
    class NotificationService < BaseService
      private

      def service_type
        :raw_email
      end
    end
  end
end
