# frozen_string_literal: true
module ItilWebhook
  class WebhookValidation < ApiValidation
    include Utils::Sanitizer
    include ItilWebhook::Constants

    def initialize(request_params, action)
      super(request_params)
      @current_action = action
    end

    attr_accessor :id, :payload_type, :payload_subtype, :subscription_url, :secret

    validates :id, data_type: { rules: Integer }, custom_numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
    validates :payload_type, data_type: { rules: String }, custom_inclusion: { in: ALLOWED_EVENT_TYPE }
    validates :payload_subtype, data_type: { rules: String }, custom_inclusion: { in: ALLOWED_EVENT_SUBTYPE }, allow_nil: true
    validates :subscription_url, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING * 2, minimum: 11 }
    validates :secret, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
    validates :payload_type, :subscription_url, presence: true, if: -> { @current_action.eql?(:create) }

    validate :valid_url_check
    validate :xss_check_for_url_and_secret

    def xss_check_for_url_and_secret
      errors.add(:subscription_url, message: :invalid_input_xss) unless assert_val_to_be_xss_free?(subscription_url)
      errors.add(:secret, message: :invalid_input_xss) unless assert_val_to_be_xss_free?(secret)
    end

    def valid_url_check
      errors.add(:subscription_url, message: :invalid_url) unless UriParser.valid_url?(subscription_url, %w(https http))
    end
  end
end
