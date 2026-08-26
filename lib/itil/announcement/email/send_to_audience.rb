# frozen_string_literal: true

module Itil
  class Announcement
    module Email
      class SendToAudience
        def initialize(announcement:)
          @announcement = announcement
        end

        def call
          Rails.logger.info "Started email notifications for the announcement :: #{@announcement.id}"
          send_audience_emails
          send_cc_user_list_emails
        end

        def send_cc_user_list_emails
          Itil::Announcement::Email::Sender.call(announcement: @announcement, recipient_emails: cc_user_list)
        end

        def send_audience_emails
          return unless @announcement.email_all_audience?

          if Account.current.features_included?(:multiple_portals)
            send_generic_emails(@announcement.agents_in_audience)
            send_to_multiple_portals(@announcement.requesters_in_audience)
          elsif Account.current.msp_enabled?
            send_generic_emails(@announcement.agents_in_audience)
            send_msp_emails(@announcement.requesters_in_audience)
          else
            send_generic_emails(@announcement.audience)
          end
        end

        def cc_user_list
          (@announcement.cc_list || '').split(',').map(&:strip)
        end

        def send_generic_emails(users)
          Itil::Announcement::Email::SendGenericEmails.new(announcement: @announcement, users: users).call
        end

        def send_msp_emails(users)
          Itil::Announcement::Email::SendMspEmails.new(announcement: @announcement, users: users).call
        end

        def send_to_multiple_portals(users)
          Itil::Announcement::Email::SendMultiplePortalEmails.new(announcement: @announcement, users: users).call
        end
      end
    end
  end
end
