# frozen_string_literal: true

module Ticket
  module Suggest
    class InitiatingChangesValidation < ApiValidation
      attr_reader :ids, :include

      validates :ids, required: true
      validates :ids, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
      validate :validate_url_params, if: -> { include.present? }

      private

      def validate_url_params
        validation = ApiIncludeValidation.new({include: include}, Ticket::FreddyTicketConstants::INITIATING_CHANGES[:allowed_include_params])
        errors.merge!(validation.errors) unless validation.valid?
      end
    end
  end
end
