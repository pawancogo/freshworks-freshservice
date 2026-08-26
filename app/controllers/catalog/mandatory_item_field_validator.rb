# frozen_string_literal: true
module Catalog
  class MandatoryItemFieldValidator
    def initialize(params:, item:)
      @params = params.with_indifferent_access
      @item = item
    end

    def call
      return true if business_rule_present?
      items.all? { |item| mandatory_fields_present?(item) }
    rescue StandardError => error
      Rails.logger.info("#{Thread.current[:message_uuid]} Error While validating mandatory fields  #{error.to_s} #{error.backtrace}")
      true
    end

    def business_rule_present?
      items.any? { |item| active_business_rule_present?(item) }
    end

    def items
      @_items ||= [@item] + user_passed_child_items
    end

    def user_passed_child_items
      @item.additional_items.where(display_id: @params['requested_item_values'].keys.map(&:to_i))
    end

    def active_business_rule_present?(item)
      item.business_rules.where(state: BusinessRules::Constants::STATE[:active]).present?
    end

    def mandatory_fields_present?(item)
      Catalog::MandatoryItemFieldsPresent.new(params: @params, item: item).call
    end
  end
end
