# frozen_string_literal: true
module AuditLog
  module Transformers
    class EmailNotifications < AuditLog::Transformers::ModuleTransformer
      include Rails.application.routes.url_helpers
      include Itil::RouteHelper
      include Email::NotificationHelper
      NOTIFICATION_ATTRIBUTES = %i[
        requester_notification
        agent_notification
        requester_subject_template
        agent_subject_template
        requester_template
        agent_template
      ].freeze

      def initialize(entry, options = {})
        super
        @module_name = I18n.t('audit_log.jolt_common.module.email_notification.label.email_notification')
        @name = notification_name(notification_type: get_notification_type)
        @workspace = ::Workspace.find_by(display_id: workspace_id)&.make_current
      end

      def transform_description
        return [] unless valid_email_notification?
        return [] unless @workspace
        super
      end

      def transform
        transformed_data = super
        return if transformed_data.blank?
        transformed_data[:object_url] = get_notification_url
        transformed_data
      end

      def humanize_create(humanized_changes)
        humanized_changes << t('creation', { module_name: @module_name, name: @name })
        NOTIFICATION_ATTRIBUTES.each do |attribute_name|
          attribute_value = @properties[attribute_name]
          next if attribute_value.nil?
          change = case attribute_name
          when :agent_subject_template, :requester_subject_template
            t('set_subject', attribute_name: I18n.t('email_notifications.subject'), attribute_val: attribute_value, notification_type: get_notification_label(attribute_name))
          when :requester_template, :agent_template
            t('set_message', attribute_name: I18n.t('message'), notification_type: get_notification_label(attribute_name))
          when :agent_notification
            next unless agent_notification?
            processed_status(state: attribute_value, notif_type: get_agent_notification_label)
          when :requester_notification
            next unless requester_notification?
            processed_status(state: attribute_value, notif_type: get_requester_notification_label)
          end
          humanized_changes << change if change
        end
      end

      def humanize_update(humanized_changes, changed_attributes)
        NOTIFICATION_ATTRIBUTES.each do |attribute_name|
          next unless changed_attributes.key?(attribute_name)
          changed_value = changed_attributes[attribute_name]
          change = case attribute_name
          when :agent_subject_template, :requester_subject_template
            t('update_quotes', field: I18n.t('email_notifications.subject'), previous_val: changed_value[0], new_val: changed_value[1])
          when :requester_template, :agent_template
            t('update_large_fields_quotes', field: I18n.t('message'))
          when :agent_notification, :requester_notification
            processed_status(state: changed_value.dig(1), notif_type: get_notification_label(attribute_name))
          end
          humanized_changes << Array.wrap(change) if change
        end
        humanized_changes.unshift(Array.wrap(t('updation', module_name: @module_name, name: @name))) if humanized_changes.length > 1
      end

      private

      def workspace_id
        @properties[:workspace_display_id]
      end

      def get_notification_url
        if get_email_notification.visible_to_requester?
          type = 'requester_template'
        elsif get_email_notification.visible_to_agent?
          type = 'agent_template'
          notification_type = 'task' if get_email_notification.project_task?
        elsif get_email_notification.reply_template?
          type = 'reply_template'
        elsif get_email_notification.cc_notification?
          type = 'cc_notification'
        elsif get_module_name == :workspace
          type = 'agent_template'
        end
        return if type.nil?
        notification_type = notification_type || get_module_name
        resource_locator('edit_notification', :index, id: @properties[:id], type: type, notification_type: notification_type)
      end

      def get_notification_label(attribute_name)
        if attribute_name == :agent_subject_template || attribute_name == :agent_template || attribute_name == :agent_notification
          get_agent_notification_label
        else
          get_requester_notification_label
        end
      end

      def processed_status(state:, notif_type:)
        translation_key = state ? 'enabled_for' : 'disabled_for'
        t(translation_key, key: notif_type, value: @name)
      end

      def get_module_name(notification_type = get_notification_type)
        @module_name_from_notification_type ||= begin
          Itil::EmailNotification::EMAIL_NOTIFICATION_RANGE.each do |module_name, range|
            next if module_name == :default
            return module_name if range.include?(notification_type)
          end
        end
      end

      def get_token
        if [:service_request_approval, :service_request_approved_or_rejected].include?(get_email_notification.token)
          get_email_notification.token.to_s.gsub('service_request', 'ticket').to_sym
        else
          get_email_notification.token
        end
      end

      def notification_name(notification_type:)
        token = get_token
        I18n.t("itil.#{get_module_name.to_s}.#{token}", default: 'Email Notification')
      end

      def get_notification_type
        @properties[:notification_type]
      end

      def user_notification_header
        if get_module_name == :status_page
          I18n.t('itil.email_notifications.subscriber_requester_notification')
        else
          I18n.t('itil.email_notifications.user_notification')
        end
      end

      def get_requester_notification_label
        email_notification = get_email_notification
        if email_notification.visible_to_requester?
          user_notification_header
        elsif email_notification.reply_template?
          I18n.t('itil.email_notifications.reply_templates')
        elsif email_notification.cc_notification?
          I18n.t('itil.email_notifications.sharer_or_cc_notification')
        end
      end

      def agent_notification?
        @properties[:agent_template] != nil
      end

      def requester_notification?
        @properties[:requester_template] != nil
      end

      def get_email_notification
        @email_notification ||= Itil::EmailNotification.new(notification_type: get_notification_type)
      end

      def feature_limited?
        return false if Itil::EmailNotificationsController::HELPDESK_CONST.include?(get_module_name)
        return true if Itil::EmailNotificationsController::OTHER_CONST.include?(get_module_name) && !(::Account.current.features_included?(get_module_name))
        return true if CommonConstants::ITIL_MODULES.include?(get_module_name) && !::Workspace.current.features_included?(:itil_modules)
      end

      def valid_email_notification?
        return false if feature_limited?
        return false if get_token.nil? || get_module_name.nil?
        return unless visible_notification?(get_email_notification)
        true
      end

      def get_agent_notification_label
        case get_module_name
        when :cmdb
          I18n.t('itil.email_notifications.asset_notification')
        when :contract
          I18n.t('itil.email_notifications.contract_notification')
        when :fr_project
          I18n.t('itil.email_notifications.project_notification')
        else
          I18n.t('itil.email_notifications.agent_notification')
        end
      end
    end
  end
end
