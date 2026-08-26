# frozen_string_literal: true

module Itil
  class Announcement
    module Email
      class SendGenericEmails
        def initialize(announcement:, users:)
          @users = users
          @announcement = announcement
        end

        def call
          @users.find_in_batches(batch_size: 30) do |recipients|
            Itil::Announcement::Email::Sender.call(announcement: @announcement, recipient_emails: recipients.map(&:email))
          end
        end
      end
    end
  end
end
