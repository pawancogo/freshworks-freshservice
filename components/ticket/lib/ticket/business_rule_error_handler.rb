# frozen_string_literal: true

module Ticket
  class BusinessRuleErrorHandler
    attr_reader :ticket_delegator, :item

    def initialize(delegator, item)
      @ticket_delegator = delegator
      @item = item
    end

    def delete_error_if_allowed(field_name)
      return if Account.current.er_wf_dec_2025_bug_fixes? && should_preserve_error?(field_name)

      ticket_delegator.errors.delete(field_name)
    end

    private

    # If a custom drop down field (mandated in field manager) is Non-Mandated via Business rules and via public api if
    # a ticket is updated with invalid dropdown choice for custom field error is not thrown and the invalid value is set
    # to the custom field. To prevent the same adding a check here.
    # The method can be extended to skip error deletion for other scenarios as well in future if needed
    def should_preserve_error?(field_name)
      should_preserve = false
      ticket_delegator.errors.each do |e|
        should_preserve = true if not_included_error?(e, field_name) && !field_value_nil_empty?(field_name)
      end
      should_preserve
    end

    # If a dropdown choice is invalid then the following error is returned #<ActiveModel::Error attribute=ticket_ff_1, type=not_included, options={list: "A,B"}>
    def not_included_error?(error, field_name)
      error.attribute == field_name && error.type == :not_included
    end

    def field_value_nil_empty?(field_name)
      item.custom_field.blank? || item.custom_field[field_name.to_s].blank?
    end
  end
end
