# frozen_string_literal: true

module Itil
  class Announcement
    module Email
      class SendMspEmails
        def initialize(announcement:, users:)
          @users = users
          @mail_sent_users = []
          @account = Account.current
          @announcement = announcement
        end

        def call
          return if @users.blank?
          send_emails_to_portal_users
          send_emails_to_non_portal_users
        end

        private

        def send_emails_to_portal_users
          portals_with_departments.keys.each { |department_id| send_mail_to_each_department(department_id) }
        end

        def send_emails_to_non_portal_users
          Itil::Announcement::Email::Sender.call(announcement: @announcement, recipient_emails: non_portal_users.map(&:email))
        end

        def non_portal_users
          @users - @mail_sent_users
        end

        def send_mail_to_each_department(department_id)
          department_users(department_id).find_in_batches(batch_size: 50) do |recipients|
            recipients = recipients - @mail_sent_users
            @mail_sent_users.concat(recipients)
            Itil::Announcement::Email::Sender.call(announcement: @announcement, recipient_emails: recipients.map(&:email), portal_url: portals_with_departments[department_id])
          end
        end

        def portals_with_departments
          @account.portals.where.not(portal_url: nil).where.not(department_id: nil)
                                      .pluck(:department_id, :portal_url).to_h
        end

        def department_users(department_id)
          @users.joins(:department_users).where(Itil::DepartmentUser.table_name => {department_id: department_id}, helpdesk_agent: false)
        end
      end
    end
  end
end
