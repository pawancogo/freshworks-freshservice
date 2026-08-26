# frozen_string_literal: true

module Channel
  module Internal
    class UserValidation < ApiValidation
      attr_accessor :emails

      validates :emails, data_type: { rules: Array, required: true, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_BULK_ITEMS, element_type: 'emails', message: :too_long }
    end
  end
end
