# frozen_string_literal: true
module Support
  module Catalog
    class ItemsValidator
      attr_reader :errors, :item_field_name_error

      def initialize(item:, params:)
        @item = item
        @params = params
        @errors = []
        @item_field_name_error = {}
      end

      def valid?
        all_items.each { |item| valid_item?(item) }
        validate_attachment_fields if attachment_field_validation_enabled?
        @errors.empty?
      end

      def valid_item?(item)
        validate_custom_fields(item)
        validate_custom_validation_for_item(item) if custom_validation_enabled?
        @errors.empty?
      end

      private

      def validate_custom_fields(item)
        item.custom_fields.any? do |field|
          validator = custom_field_validator(field, item)
          next if validator.valid?
          @errors << validator.errors
          break
        end
      end

      def custom_field_validator(field, item)
        Support::Catalog::ItemsFieldValidator.new(field: field, value: value(field, item), field_name: field.label, max_byte_validation_enabled: max_byte_validation_enabled?)
      end

      def value(field, item)
        @params.dig(:requested_item_values, item.display_id.to_s, 'requested_item_value_attributes', field.name)
      end

      def custom_validation_enabled?
        Account.current.service_catalog_custom_validation? && Account.current.support_v2?
      end

      def validate_custom_validation_for_item(item)
        return unless item_selected?(item)

        index = all_items.index(item)
        attrs = custom_attributes_for_item(item)
        error_fields = FormService::Expression::Evaluators::ValidationEvaluator.call(
          adapter: FormService::Formula::Adapters::CatalogItemAdapter.new(item),
          attributes: attrs
        )
        is_child_item = index > 0
        child_index = index - 1 if is_child_item

        error_fields.each do |field|
          field_key = is_child_item ? "child_items_#{child_index}_#{field.name}" : field.name
          meta = { type: 'inline' }
          if is_child_item
            meta[:item_id] = item.display_id
            meta[:field_name] = field.name
          end

          @errors << {
            field: field_key,
            message: field.field_options['validation_error_message'],
            code: 'invalid_value',
            meta: meta
          }

          store_error_for_br_exclusion(field_key, :custom_validation, field)
        end
      end

      def store_error_for_br_exclusion(error_key, error_value, field)
        item = field.try(:_parent_form)
        return unless item

        @item_field_name_error[item.id.to_s] ||= []
        @item_field_name_error[item.id.to_s].push({
          error_key: error_key,
          error_value: error_value,
          field_name: field.name
        })
      end

      def item_selected?(item)
        values = @params.dig(:requested_item_values, item.display_id.to_s)
        values.present? && (item.id == @item.id || values['selected'])
      end

      def custom_attributes_for_item(item)
        values = @params.dig(:requested_item_values, item.display_id.to_s)
        return {} if values.blank?

        attrs = values['requested_item_value_attributes']
        return {} if attrs.blank?

        attrs.to_unsafe_h.stringify_keys
      end

      # Appends only attachment-field validation errors (size, count, file type). Does not modify or clear @errors from other validations.
      def validate_attachment_fields
        attachment_errors = Support::Catalog::ItemsFieldValidator.attachment_field_validation_errors(params: @params)
        @errors.concat(attachment_errors.flatten) if attachment_errors.present?
      end

      def all_items
        [@item] + (@item.additional_items || [])
      end

      def max_byte_validation_enabled?
        defined?(@max_byte_validation_enabled) ? @max_byte_validation_enabled : ( @max_byte_validation_enabled = BaseRedis.key_exists?(Redis::RedisKeys::ITEM_TYPE_FIELD_VALIDATION_ENABLED) )
      end

      def attachment_field_validation_enabled?
        @attachment_field_validation_enabled ||= Account.current.features_included?(:formula_attachment_fields) && Account.current.itsm_sr_new_fields? && Account.current.support_v2?
      end
    end
  end
end
