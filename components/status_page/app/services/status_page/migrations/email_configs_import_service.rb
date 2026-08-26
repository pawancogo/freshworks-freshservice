# frozen_string_literal: true

module StatusPage
  module Migrations
    class EmailConfigsImportService < BaseService
      private

      attr_reader :email_configs_data

      def pre_migrate_setup
        @email_configs_data = reader.call(module_name: :email_configuration, default_value: {})['email_configuration']
      end

      def migrate
        return if email_configs_data.blank? || email_configs_data['send_email'].blank?

        unless email_configs_data['is_send_verify']
          log_error("Send email is not verified for FST account ID: #{fst_account_id}")
          return
        end

        Workspace.current.email_configs.create!(
          reply_email: email_configs_data['send_email'],
          to_email: to_email(email_configs_data['send_email'])
        )
      end

      def post_migrate_actions
        mark_imported
      end

      def module_name
        'email_configs'
      end

      def ensure_migrate_cleanup; end

      def to_email(reply_email)
        email_split  = reply_email.split('@')
        email_name   = email_split[0] ||  ''
        email_domain = email_split[1] ||  ''

        account_full_domain = current_account.full_domain
        return reply_email if email_domain.downcase == account_full_domain

        return "#{email_domain.gsub('.', '')}#{email_name}@#{account_full_domain}"
      end

      def handle_exception(exception)
        log_error("Failed to import email configuration with error: #{exception.message}")
      end
    end
  end
end
