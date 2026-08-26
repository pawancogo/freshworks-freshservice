# frozen_string_literal: true
module Csat
  class SurveyContactValidation < ApiValidation
    attr_accessor :contacts

    validates :contacts, data_type: { rules: Array }, array: { data_type: { rules: Hash }, hash: {
      id: { data_type: { rules: String } },
      transaction_id: { data_type: { rules: String, allow_nil: true } }}
    }
    validate :contacts_limit

    def contacts_limit
      return if contacts.size <= ApiConstants::MAX_BULK_ITEMS
      errors.add(:contacts, :bulk_api_limit_exceed, resource: :contacts, current: contacts.size, max: ApiConstants::MAX_BULK_ITEMS)
    end
  end
end
