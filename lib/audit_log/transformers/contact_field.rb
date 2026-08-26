# frozen_string_literal: true

module AuditLog
  module Transformers
    class ContactField < AuditLog::Transformers::Base
      def initialize(entry, options = {})
        super(entry, options)
        @action = @entry.dig(:content, :properties, :deleted) ? :delete : @entry[:action]
      end

      def transform_description
        return if ::Account.current.old_sandbox?
        @user_field_groups ||= ::Account.current.user_field_groups_from_cache.map { |obj| [obj.id, obj.label] }.to_h
        transform_user_field
      end

      private

      def object_name(properties)
        properties[:label]
      end

      def t(key, options)
        I18n.t("audit_log.contact_field.description.#{key}", **options)
      end

      def transform_user_field
        properties = @entry[:content][:properties] || {}
        case @action.to_sym
        when :create
          Array.wrap(t('create_custom_field', { field_name: properties[:label] }))
        when :delete
          Array.wrap(t('deleted_custom_field', { field_name: properties[:label] }))
        when :update
          description
        end
      end

      def description
        changes = @entry[:content][:changes]
        properties = @entry[:content][:properties] || {}
        value = Array.wrap(t('updated_custom_field', { field_name: properties[:label] }))
        value << Array.wrap(t('renamed_custom_field', { new_value: changes[:label][1], old_value: changes[:label][0] })) if changes[:label].present? && !changes.dig(:label, 1).nil?
        value << Array.wrap(t('moved_custom_field',
                { new_user_field_group: @user_field_groups[changes[:user_field_group_id][1]],
                         old_user_field_group: @user_field_groups[changes[:user_field_group_id][0]] })) if changes[:user_field_group_id].present? && !changes.dig(:user_field_group_id, 0).nil?
        value
      end

      def ip_address(properties)
        fill_system(@entry[:ip_address], properties, false)
      end
    end
  end
end
