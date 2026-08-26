# frozen_string_literal: true

module AuditLog
  module Transformers
    module UserFieldConditionsTransformer

      # User default field translation keys mapping
      USER_FIELD_TRANSLATIONS = {
        department_ids: 'user.department',
        location_id: 'user.location',
        requester_group_ids: 'ticket.group',
        vip_user: 'user.vip_user',
      }.freeze

      private

      def get_requester_field_translation_keys
        USER_FIELD_TRANSLATIONS.transform_values { |key| I18n.t(key) }
      end

      def translate_user_field_values(value, key)
        if value.is_a?(Array)
          value.map { |val| translate_user_field_value(key, val) }.to_sentence
        else
          translate_user_field_value(key, value)
        end
      end

      def translate_user_field_value(key, value)
        case key.to_sym
        when :department_ids, :requester_group_ids, :location_id
          translate_user_entity_values(key, value)
        when :vip_user
          t("#{value}")
        else
          value
        end
      end

      def translate_user_entity_values(key, value)
        return value if value.blank?

        entity_values = {
          department_ids: ->(v) { ::Account.current.departments.where(id: v).pluck(:name).join(', ') },
          requester_group_ids: ->(v) { ::Account.current.groups.where(id: v).pluck(:name).join(', ') },
          location_id:    ->(v) { ::Account.current.cmdb_locations.find_by(id: v)&.name || v }
        }

        entity_value_fetcher = entity_values[key.to_sym]
        entity_value_fetcher ? entity_value_fetcher.call(value) : value
      end
    end
  end
end
