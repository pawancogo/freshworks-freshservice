# frozen_string_literal: true

module AuditLog
  module Transformers
    class UserFieldGroup < AuditLog::Transformers::Base
      def initialize(entry, options = {})
        super(entry, options)
      end

      def transform_description
        transform_user_field_group unless ::Account.current.old_sandbox?
      end

      private

      def object_name(properties)
        properties[:label]
      end

      def t(key, options)
        I18n.t("audit_log.user_field_group.description.#{key}", **options)
      end

      def transform_user_field_group
        properties = @entry[:content][:properties] || {}
        case @action.to_sym
        when :create
          Array.wrap(t('create_field_group', { field_name: properties[:label] }))
        when :destroy
          Array.wrap(t('deleted_field_group', { field_name: properties[:label] }))
        when :update
          description
        end
      end

      def description
        properties = @entry[:content][:properties] || {}
        @humanized_changes = Array.wrap(t('updated_field_group', { field_name: properties[:label] }))
        humanize_state_changes(@action, @entry[:content][:changes])
        @humanized_changes
      end

      def humanize_state_changes(action, changes)
        ( changes || {} ).map do |attribute, state_change|
          case attribute
          when :label
            @humanized_changes << Array.wrap(t('renamed_field_group', { new_value: state_change[1], old_value: state_change[0] })) if !state_change[1].nil?
          when :visibility
            @humanized_changes << Array.wrap(t('visibility', { visibility: state_change[1] }))
          when :edit_access_roles
            role_changes('view', state_change)
          when :view_access_roles
            role_changes('edit', state_change)
          else
            next
          end
        end
      end

      def role_changes(action, changes)
        ( changes || {} ).map do |attribute, state_change|
          case attribute
          when :add
            @humanized_changes << Array.wrap(t("add_#{action}_roles", { roles: state_change.map { |role| role[:name] }.join(", ")}))
          when :remove
            @humanized_changes << Array.wrap(t("remove_#{action}_roles", { roles: state_change.map { |role| role[:name] }.join(", ")}))
          end
        end
      end

      def ip_address(properties)
        fill_system(@entry[:ip_address], properties, false)
      end
    end
  end
end
