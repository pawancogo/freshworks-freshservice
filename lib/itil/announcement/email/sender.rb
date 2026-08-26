# frozen_string_literal: true

module Itil
  class Announcement
    module Email
      module Sender
        BATCH_SIZE = 30
        def self.call(announcement:, recipient_emails:, portal_url: nil)
          return if recipient_emails.blank?
          Rails.logger.info("Message Delivered for :#{recipient_emails} and Portal: #{portal_url}")
          recipient_emails.each_slice(BATCH_SIZE) do |recipients|
            options = { recipients: recipients, portal_url: portal_url}
            Itil::Notifier.send_with_sidekiq(:announcement_activation_mail, announcement, options)
          end
        end
      end
    end
  end
end
