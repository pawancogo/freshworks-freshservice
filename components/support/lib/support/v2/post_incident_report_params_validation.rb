# frozen_string_literal: true

module Support
  module V2
    class PostIncidentReportParamsValidation
      include ActiveModel::Validations
      include PostIncidentReportConstants

      ALLOWED_FILTERS = [
        ::Ticket::PostIncidentReportFilter::ALL_FILTER,
        ::Ticket::PostIncidentReportFilter::SHARED_WITH_ME_FILTER
      ].freeze

      attr_accessor :page, :per_page, :id, :filter, :order_by, :order_type, :action, :error_options, :allow_string_param

      validate :validate_page_numericality, if: -> { page.present? }
      validate :validate_per_page_numericality, if: -> { per_page.present? }
      validate :validate_id_numericality, if: -> { id.present? && action == ACTION_SHOW }

      validate :validate_filter, if: -> { filter.present? }
      validate :validate_order_by, if: -> { order_by.present? }
      validate :validate_order_type, if: -> { order_type.present? }
      validate :validate_id_required, if: -> { action == ACTION_SHOW }

      def initialize(params)
        @params = params
        @action = param(:action)
        @page = param(:page)
        @per_page = param(:per_page)
        @id = param(:id)
        @filter = param(:filter)
        @order_by = param(:order_by)
        @order_type = param(:order_type)
        @error_options = {}
        @allow_string_param = true
      end

      def errors_array
        return [] if errors.nil? || errors.blank?
        errors.filter_map do |error|
          next if error.nil? || error.blank?
          field_name = attribute_to_field_name(error)
          { field: field_name, message: error.message || '' }
        end
      end

      def attribute_to_field_name(error)
        attribute = error.attribute.to_sym
        case attribute
        when :page
          ERROR_FIELD_INVALID_PAGE
        when :per_page
          ERROR_FIELD_INVALID_PER_PAGE
        when :id
          # Check if it's a missing id error (error type is :missing_required_parameter) or invalid id error
          is_missing_error = error.type == :missing_required_parameter || error.message.to_s == ERROR_MESSAGE_ID_REQUIRED.to_s
          is_missing_error ? ERROR_FIELD_MISSING_REQUIRED_PARAMETER : ERROR_FIELD_INVALID_ID
        when :filter
          ERROR_FIELD_INVALID_FILTER
        when :order_by
          ERROR_FIELD_INVALID_ORDER_BY
        when :order_type
          ERROR_FIELD_INVALID_ORDER_TYPE
        else
          attribute.to_s
        end
      end

      def read_attribute_for_validation(attr)
        send(attr)
      end

      private

      def validate_filter
        return if ALLOWED_FILTERS.include?(filter)

        errors.add(:filter, format(ERROR_MESSAGE_ALLOWED_VALUES, values: ALLOWED_FILTERS.join(', ')))
      end

      def validate_order_by
        allowed_columns = Ticket::PostIncidentReportFilter::ALLOWED_SORT_COLUMNS
        return if allowed_columns.include?(order_by)

        errors.add(:order_by, format(ERROR_MESSAGE_ALLOWED_VALUES, values: allowed_columns.join(', ')))
      end

      def validate_order_type
        order_type_value = order_type.downcase
        return if VALID_ORDER_TYPES.include?(order_type_value)

        allowed_values = VALID_ORDER_TYPES.join(', ')
        errors.add(:order_type, format(ERROR_MESSAGE_ALLOWED_VALUES, values: allowed_values))
      end

      def validate_id_required
        return if id.present?

        # Use a custom error type to distinguish missing id from invalid id
        errors.add(:id, :missing_required_parameter, message: ERROR_MESSAGE_ID_REQUIRED)
      end

      def validate_page_numericality
        validator = CustomNumericalityValidator.new(
          attributes: [:page],
          only_integer: true,
          greater_than: 0,
          less_than_or_equal_to: Support::V2::Pagination::MAX_PAGE,
          ignore_string: :allow_string_param,
          custom_message: format(ERROR_MESSAGE_PAGE_RANGE, max: Support::V2::Pagination::MAX_PAGE)
        )
        validator.validate(self)
      end

      def validate_per_page_numericality
        validator = CustomNumericalityValidator.new(
          attributes: [:per_page],
          only_integer: true,
          greater_than: 0,
          less_than_or_equal_to: Support::V2::Pagination::PER_PAGE,
          ignore_string: :allow_string_param,
          custom_message: format(ERROR_MESSAGE_PER_PAGE_RANGE, max: Support::V2::Pagination::PER_PAGE)
        )
        validator.validate(self)
      end

      def validate_id_numericality
        validator = CustomNumericalityValidator.new(
          attributes: [:id],
          only_integer: true,
          greater_than: 0,
          ignore_string: :allow_string_param,
          custom_message: ERROR_MESSAGE_POSITIVE_INTEGER
        )
        validator.validate(self)
      end

      def param(key)
        @params[key] || @params[key.to_s]
      end
    end
  end
end
