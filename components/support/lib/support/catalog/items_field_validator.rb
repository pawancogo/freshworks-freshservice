# frozen_string_literal: true
module Support
  module Catalog
    class ItemsFieldValidator
      include ActiveModel::Validations
      attr_accessor :field, :value, :field_name

      STRING_FIELDS_MAX_LENGTH = {
        custom_text: ApiConstants::MAX_LENGTH_STRING,
        custom_paragraph: ApiConstants::MAX_LENGTH_TEXT,
        custom_rich_text: ApiConstants::MAX_RTE_LENGTH_TEXT
      }.with_indifferent_access

      def initialize(field:, value:, field_name:, max_byte_validation_enabled:)
        @field = field
        @value = value
        @field_name = field_name
        @max_byte_validation_enabled = max_byte_validation_enabled
      end

      validate :validate_max_bytes, if: -> { @max_byte_validation_enabled }
      validate :requester_can_edit_field?

      # Sample params for bundle item: { requested_item_values: { 133: { item_id: 1000194513, requested_item_value_attributes: { cf_test_1: 'test' }}, 134: { item_id: 1000194514, requested_item_value_attributes: { cf_sample_1: 'sample' }}}, attachments: { 133: '123,124', 134: '135,136' }}
      def self.attachment_field_validation_errors(params:)
        requested_item_values = params[:requested_item_values]
        return if requested_item_values.blank?
        validation_errors = []
        requested_item_values.each do |display_id, item_values|
          default_attachments = default_attachments_from(params, item_display_id: display_id)
          validation_errors.concat(
            validate_attachment_fields_for_item_values(item_values, default_attachments: default_attachments)
          )
        rescue StandardError => e
          Rails.logger.info("Attachment field validation error: #{e.message}")
          next
        end
        validation_errors.presence
      end

      private

      def requester_can_edit_field?
        return if value.nil? || (field.dependent? && field.parent_field) || field.field_options[:requester_can_edit].nil? || field.formula_field? # not validating dependent child fields.

        errors.add(field_name, :invalid_field) unless field.requester_can_edit?
      end

      def validate_max_bytes
        return if !string_field? || string_length_valid?
        errors.add(:value, I18n.t('portal.validator.value_limit',  field_name: field_name))
      end

      def string_length_valid?
        STRING_FIELDS_MAX_LENGTH[field.field_type].to_i >= value.to_s.bytesize
      end

      def string_field?
        STRING_FIELDS_MAX_LENGTH.key?(field.field_type)
      end

      def self.default_attachments_from(params, item_display_id:)
        attachments_value = params.dig(:attachments, item_display_id)
        return [] if attachments_value.blank?

        attachments_value.to_s.split(',').map(&:to_i)
      end
      private_class_method :default_attachments_from

      def self.validate_attachment_fields_for_item_values(item_values, default_attachments:)
        item_id = extract_requested_item_id(item_values)
        return [] if item_id.blank?

        catalog_item = Account.current.catalog_items.find_by(id: item_id.to_i)
        return [] if catalog_item.blank?

        attachment_fields = catalog_item.flat_fields.select(&:attachment_field?)
        return [] if attachment_fields.blank?

        field_request_params = requested_item_value_attributes_params(item_values)
        validator = ::Catalog::RequestItemsFieldValidation.new(
          field_request_params,
          attachment_fields,
          [],
          true, # support_portal
          { journey_validator: true, attachments: default_attachments }
        )
        return [] if validator.valid? || !validator.errors.any?
        [validator.errors.full_messages]
      end
      private_class_method :validate_attachment_fields_for_item_values

      def self.extract_requested_item_id(item_values)
        return unless item_values.is_a?(Hash) || item_values.is_a?(ActionController::Parameters)

        item_values[:item_id] || item_values['item_id']
      end
      private_class_method :extract_requested_item_id

      def self.requested_item_value_attributes_params(item_values)
        attrs = item_values[:requested_item_value_attributes] || item_values['requested_item_value_attributes'] || {}
        attrs.is_a?(ActionController::Parameters) ? attrs : ActionController::Parameters.new(attrs)
      end
      private_class_method :requested_item_value_attributes_params
    end
  end
end
