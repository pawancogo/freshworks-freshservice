# frozen_string_literal: true
module AuditLog
  module Transformers
    class Vendor < AuditLog::Transformers::ModuleTransformer
      UPDATE_IGNORE_KEY = %w(description address)
      SUPPORTED_FIELDS = %i(contact_name phone mobile email city state country zip)
      attr_accessor :single_update_field

      def humanize_create(humanized_changes)
        super
        humanized_changes << Array.wrap(I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.description'))) if @properties[:description].present?
        humanized_changes << Array.wrap(I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.itil_vendor.address'))) if @properties[:address].present?
        SUPPORTED_FIELDS.each do |field|
          humanized_changes << Array.wrap( t('set_attribute', {attribute_name: I18n.t("audit_log.jolt_common.label.itil_vendor.#{field.to_s}"), attribute_val: @properties[field] }) ) if @properties[field].present?
        end
        process_custom_fields(humanized_changes, @entry.dig(:content, :changes, :custom_fields), TransformerConstants::ACTION_CREATE)
      end

      def humanize_update(humanized_changes, changes)
        return [] if changes.blank?
        return humanize_single_update(humanized_changes, changes) if single_line_update?(changes)
        super
        UPDATE_IGNORE_KEY.each { |field| add_large_field_update(humanized_changes, field) if changes[field.to_sym].present? }
        process_custom_fields(humanized_changes, changes[:custom_fields], TransformerConstants::ACTION_UPDATE)
      end

      private

      def should_process?(attribute, state_change)
        return false unless super
        return false if UPDATE_IGNORE_KEY.include?(attribute.downcase)
        true
      end

      def single_line_update?(changes)
        change_ignore_keys = TransformerConstants::CHANGE_IGNORE_KEYS.to_a - ['custom_fields']
        changed_keys = (changes.keys.map(&:to_s) - change_ignore_keys)
        return false unless changed_keys.size == 1
        return single_custom_field_update?(changes) if changed_keys.size == 1 && changed_keys.first.eql?('custom_fields')
        @single_update_field = changed_keys.first.to_sym
        true
      end

      def single_custom_field_update?(changes)
        return false if changes[:custom_fields].keys.size > 1
        @single_update_field = :custom_fields
        true
      end

      def humanize_single_update(humanized_changes, changes)
        if @single_update_field == :custom_fields
          custom_field_update(humanized_changes, changes[:custom_fields].first)
        elsif UPDATE_IGNORE_KEY.include?(@single_update_field.to_s)
          add_large_field_update(humanized_changes, @single_update_field.to_s)
        else
          add_single_line_update(humanized_changes, changes)
        end
      end

      def add_single_line_update(humanized_changes, changes)
        previous_val = changes[@single_update_field][0].nil? ? TransformerConstants::NONE : changes[@single_update_field][0]
        new_val = changes[@single_update_field][1].nil? ? TransformerConstants::NONE : changes[@single_update_field][1]
        translated_field = (@single_update_field == :name) ? I18n.t('audit_log.jolt_common.label.name') : I18n.t("audit_log.jolt_common.label.itil_vendor.#{@single_update_field.to_s}")
        humanized_changes << Array.wrap( t('update', { field: translated_field, previous_val: previous_val, new_val: new_val }))
      end

      def add_large_field_update(humanized_changes, field_name)
        humanized_changes << Array.wrap(I18n.t('audit_log.jolt_common.label.itil_vendor.modify_large_fields', attribute_name: I18n.t("audit_log.jolt_common.label.itil_vendor.#{field_name}")))
      end

      def vendor_fields_name_to_label_hash
        @vendor_fields ||= {}.tap do |hsh|
          ::Account.current.vendor_form.active_fields.each do |vendor_field|
            hsh[vendor_field.name] = { label: vendor_field.label, field_type: vendor_field.field_type }
          end
        end
      end

      def process_custom_fields(humanized_changes, custom_fields, action)
        return if custom_fields.nil?
        custom_fields.sort.to_h.each do |c_field|
          (action == TransformerConstants::ACTION_CREATE) ? custom_field_set(humanized_changes, c_field) : custom_field_update(humanized_changes, c_field)
        end
      end

      def custom_field_set(humanized_changes, c_field)
        field_name = c_field[0]
        value = parse_value(c_field[1][1], field_name)
        field_label = vendor_fields_name_to_label_hash.dig(field_name.to_s, :label) || field_name.to_s.split('_')[1..-1].map(&:capitalize).join(' ')
        humanized_changes << Array.wrap( t('set_attribute', {attribute_name: field_label, attribute_val: value}) )
      end

      def custom_field_update(humanized_changes, c_field)
        field_name = c_field[0]
        values = c_field[1]
        old_value = parse_value(values[0], field_name)
        new_value = parse_value(values[1], field_name)
        field_label = vendor_fields_name_to_label_hash.dig(field_name.to_s, :label) || field_name.to_s.split('_')[1..-1].map(&:capitalize).join(' ')
        humanized_changes << Array.wrap( t('update', {field: field_label, previous_val: old_value, new_val: new_value}) )
      end

      def parse_value(value, field_name)
        return TransformerConstants::NONE if value.nil? || (value.respond_to?(:empty?) && value.empty?)
        return Time.zone.parse(value).strftime(::Account.current.date_type(:short_day_separated)) if vendor_fields_name_to_label_hash.dig(field_name.to_s, :field_type) == :custom_date
        value
      end
    end
  end
end
