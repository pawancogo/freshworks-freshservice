# frozen_string_literal: true

module Ticket
  module BrCustomValidationExclusionConcern
    include ApiBrRequestItemHelper
    extend ActiveSupport::Concern

    VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT = %w[hidden disabled].freeze

    private

    # field_exclusions: {
    #   "29" => ["cf_custom_text_1", "cf_custom_number_1"],
    #   "30" => ["cf_custom_url_1", "cf_custom_decimal_1"]
    # }
    def custom_validation_error_overridden_by_business_rules?(br_validation_excludes_token, error, item_id)
      field_exclusions = field_exclusions_for_custom_validation(br_validation_excludes_token, VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT)
      return false if field_exclusions.blank?

      error[:error_value].to_sym.eql?(:custom_validation) &&
        field_exclusions.key?(item_id) &&
        field_exclusions[item_id].include?(error[:field_name])
    end
  end
end
