# frozen_string_literal: true
module AuditLog
  module Transformers
    class Product < AuditLog::Transformers::ModuleTransformer
      UPDATE_IGNORE_KEY = %w(description description_html)
      SUPPORTED_FIELDS = %i(name manufacturer depreciation_id acq_mode ci_type_id status)
      NONE_VALUE = TransformerConstants::NONE
      attr_accessor :field

      def humanize_create(humanized_changes)
        super
        add_description_create(humanized_changes, @properties)
        SUPPORTED_FIELDS.each do |field|
          if @properties[field]
            attribute_value = case field
              when :depreciation_id
                depreciation_name(@properties[field])
              when :acq_mode
                acquisition_mode(@properties[field])
              when :category_id, :ci_type_id
                asset_type(@properties[field])
              when :status
                status(@properties[field])
              else
                @properties[field] if field != :name
            end
            humanized_changes << Array.wrap(t('set_attribute', {attribute_name: translated_field(field), attribute_val: attribute_value })) if attribute_value.present?
          end
        end
      end

      def humanize_update(humanized_changes, changes)
        return [] if changes.blank?
        add_description_update(humanized_changes, changes)
        changed_keys = (changes.keys.map(&:to_s) - TransformerConstants::CHANGE_IGNORE_KEYS.to_a) - UPDATE_IGNORE_KEY
        changed_keys.each do |field|
          add_lookup_field_changes(humanized_changes, changes, field.to_sym)
        end
        humanized_changes.unshift([t('updation', { module_name: @module_name, name: @name })]) if humanized_changes.length > 1
      end

      private

      def add_description_create(humanized_changes, changes)
        humanized_changes << Array.wrap(I18n.t('audit_log.jolt_common.label.set_large_fields', attribute_name:  I18n.t('audit_log.jolt_common.label.description'))) if changes[:description].present?
      end

      def add_description_update(humanized_changes, changes)
        humanized_changes <<  Array.wrap(I18n.t('audit_log.jolt_common.label.modify_large_fields', attribute_name: I18n.t("audit_log.jolt_common.label.description"))) if changes[:description].present?
      end

      def add_lookup_field_changes(humanized_changes, changes, field)
        previous_val, new_val = fetch_values(changes, field) if changes[field]
        humanized_changes << Array.wrap(t('update', {
          field: translated_field(field),
          previous_val: previous_val,
          new_val: new_val
        })) if changes[field]
        humanized_changes
      end

      private

      def fetch_values(changes, field)
        transformation_method = transformation_methods[field] || transformation_methods[:default]
        previous_val = transform_value(changes[field][0], transformation_method)
        new_val = transform_value(changes[field][1], transformation_method)
        [previous_val, new_val]
      end

      def transform_value(value, transformation_method)
        (value.nil? || value == 'null' || handle_empty_value(value)) ? NONE_VALUE : transformation_method.call(value)
      end

      def handle_empty_value(value)
        value.class.eql?(String) ? value.empty? : false
      end

      def default_value(value)
        value
      end

      def transformation_methods
        {
          depreciation_id: method(:depreciation_name),
          acq_mode: method(:acquisition_mode),
          category_id: method(:asset_type),
          ci_type_id: method(:asset_type),
          status: method(:status),
          default: method(:default_value)
        }
      end

      def translated_field(field)
        (field == :name) ? I18n.t('audit_log.jolt_common.label.name') : I18n.t("audit_log.jolt_common.label.itil_product.#{field}")
      end

      def depreciation_name(value)
        Cmdb::Finance::Depreciation.find_by(id: value)&.name
      end

      def acquisition_mode(value)
        Itil::Product::MODE_NAMES_BY_KEY[value]
      end

      def asset_type(value)
        Cmdb::CiType.find_by(id: value)&.label
      end

      def status(value)
        Itil::Product::STATUS_NAMES_BY_KEY[value]
      end
    end
  end
end
