class Phone::WebhookValidation < ApiValidation
  attr_accessor :payload_type, :status, :from, :number, :ticket_display_id, :contact_id

  validates :payload_type, custom_inclusion: { in: PhoneConstants::WEBHOOK_EVENTS }, data_type: { rules: String }
  validates :status, custom_inclusion: { in: PhoneConstants::ALLOWED_CALL_STATUSES }, data_type: { rules: String }
  validates :from, :number, :ticket_display_id, :contact_id, data_type: { rules: String }, 
  									custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }

  validate :check_valid_webhooks

  def check_valid_webhooks
    errors.add(:webhooks, :invalid_webhook) if @payload_type.eql?('call_updated') && @payload[:status].eql?('voicemail')
  end
end