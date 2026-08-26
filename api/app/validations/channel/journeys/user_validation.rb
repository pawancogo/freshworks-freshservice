# frozen_string_literal: true

module Channel
  module Journeys
    class UserValidation < ApiValidation
      attr_accessor :email, :journey_request_id

      validates :email, data_type: { rules: String, required: true }, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
      validates :journey_request_id, data_type: {rules: Integer }, required: { allow_nil: false, message: :missing_field}, if: -> { @action == 'create' }

      def initialize(request_params, action)
        @request_params = request_params
        @action = action
        super(request_params)
      end
    end
  end
end
