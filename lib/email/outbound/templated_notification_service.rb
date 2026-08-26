# frozen_string_literal: true

module Email
  module Outbound
    class TemplatedNotificationService < BaseService
      attr_reader :params, :notification_type, :agent_notification, :db_users, :non_db_user_email_arr

      def initialize(params:, notification_type:, workspace_id: nil)
        @params = params
        @notification_type = notification_type
        @workspace_id = workspace_id
        @agent_notification = params[:agent_notification].to_s.to_bool
        params[:placeholders].try(:deep_stringify_keys!)
        @to_emails, @db_users, @non_db_user_email_arr = Itil::Notifier.get_recipients(notification, params[:to]) if notification
      end

      # This functions yields users and templates(subject, body) grouped by locale in following format
      # (to_email_arr, subject, body)
      def db_users_grouped_by_locale
        db_users.group_by(&:language).each do |_language, users|
          template = fetch_template(users.first)
          yield(users.map(&:email), template.first, template.last)
        end
      end

      def non_db_user_emails
        template = fetch_template
        yield(non_db_user_email_arr, template.first, template.last)
      end

      def notification_enabled?
        notification && notification_scope
      end

      private

      def notification
        @_notification ||= get_context.email_notifications.find_by(notification_type: notification_type)
      end

      # templates(subject, body) are fetched here based on the `agent_notification` param and user locale(dynamic templates)
      def fetch_template(user = nil)
        agent_notification ? notification.get_agent_template(user) : notification.get_requester_template(user)
      end

      def notification_scope
        (agent_notification ? notification.agent_notification : notification.requester_notification)
      end

      def service_type
        notification.token
      end

      def get_context
        current_account = Account.current
        return current_account unless @workspace_id.present?
        current_account.workspaces_from_cache_by_display_ids.fetch(@workspace_id.to_i)
      end
    end
  end
end
