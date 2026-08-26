# frozen_string_literal: true

module Itil
  class Announcement
    module Email
      class SendMultiplePortalEmails
        def initialize(announcement:, users:)
          @users = users
          @account = Account.current
          @announcement = announcement
        end

        def call
          return if @users.blank?

          send_emails_to_client_portal_users
        end

        private

        def send_emails_to_client_portal_users
          @account.clients.visible.each do |client|
            portal_url = client.portal&.full_url
            next if portal_url.blank?

            client.associated_users.where(id: @users.ids).find_in_batches(batch_size: 50) do |users|
              Itil::Announcement::Email::Sender.call(
                announcement: @announcement,
                recipient_emails: users.map(&:email),
                portal_url: portal_url
              )
            end
          end
        end
      end
    end
  end
end
