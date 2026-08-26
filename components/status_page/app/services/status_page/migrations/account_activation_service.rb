# frozen_string_literal: true

module StatusPage
  module Migrations
    class AccountActivationService < ApplicationService
      include StatusPage::Migrations::Logging

      def call
        log_info("Started for user email: #{admin_email}")
        if admin_user.blank?
          log_error("User not found for email: #{admin_email}")
          return
        end

        admin_user.active_freshid_user? ? admin_user.deliver_admin_activation : admin_user.deliver_account_activation
        log_info("Activation email worker enqueued for #{admin_email}")
      end

      private

      attr_reader :admin_email

      def admin_user
        @admin_user ||= current_account.users.find_by(email: admin_email)
      end

      def admin_email
        @admin_email ||= current_account.admin_email
      end
    end
  end
end
