# frozen_string_literal: true

module FormService
  module Formula
    # Provides flat_fields_by_id and valid_formula_operand_field_names_set for formula validation.
    # Required by FormService::Formula::FieldValidator when validating form fields.
    # Include this in form models (e.g., Itil::ItTaskForm) that need formula field validation.
    module ValidationSupport
      extend ActiveSupport::Concern

      def flat_fields_by_id
        @flat_fields_by_id ||= flat_fields.index_by(&:id)
      end

      # Returns a Set of valid field names that can be used as formula operands.
      # Excludes formula, rich text, and attachment fields from operands.
      def valid_formula_operand_field_names_set
        @valid_formula_operand_field_names_set ||= begin
          flat_fields
            .reject { |field| field.formula_field? || field.rich_text_field? || field.attachment_field? }
            .map(&:name)
            .to_set
        end
      end
    end
  end
end
