# frozen_string_literal: true
module AuditLog
  module Transformers
    class Depreciation < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants
      UPDATE_IGNORE_KEY = %w(months)

      def humanize_create(humanized_changes)
        super
        dep_name = @properties[:name]
        depreciation_type = @properties[:depreciation_type]
        months = @properties[:months]
        humanized_changes << Array.wrap( t('set_attribute_as_bold', {attribute_name: I18n.t('cmdb.depreciation.name'), attribute_val: dep_name}) ) unless dep_name.nil?
        humanized_changes << Array.wrap(t('set_attribute_name', {attribute_name: I18n.t('audit_log.jolt_common.label.description')})) if @properties[:description].present?
        humanized_changes << Array.wrap( t('set_attribute_as_bold', {attribute_name: I18n.t('cmdb.depreciation.type'), attribute_val: I18n.t(Cmdb::CmdbHelper::DEPRECIATION_TYPE_OPTIONS_BY_VALUE[depreciation_type])}) ) unless depreciation_type.nil?
        humanized_changes << Array.wrap( t('set_attribute_as_bold', {attribute_name: I18n.t('cmdb.depreciation.years'), attribute_val: months.to_i / 12}) ) unless months.nil?
        humanized_changes
      end

      def humanize_update(humanized_changes, changes)
        return [] if changes.blank?
        super
        humanized_changes << Array.wrap( process_duration_change(changes[:months]) ) if changes[:months].present?
        humanized_changes
      end

      private

      def should_process?(attribute, state_change)
        return false unless super
        return false if UPDATE_IGNORE_KEY.include?(attribute.downcase)
        true
      end

      def get_value_or_default(value)
        (value.presence || '-')
      end

      def process_duration_change(state_change)
        old_duration = state_change[0].to_i / 12
        new_duration = state_change[1].to_i / 12
        attribute_name = I18n.t('cmdb.depreciation.years')
        t('update', {field: attribute_name, previous_val: old_duration, new_val: new_duration})
      end
    end
  end
end
