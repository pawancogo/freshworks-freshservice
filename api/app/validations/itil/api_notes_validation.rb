# frozen_string_literal: true
class Itil::ApiNotesValidation < ApiValidation
  include Itil::AttachmentValidation
  include TimestampFieldsValidationConcern
  attr_accessor :body,  :user_id, :attachments, :notify_emails, :item, :request_params, :to_emails, :cloud_attachments, :private

  validates :body, data_type: { rules: String, required: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT }
  validates :private, data_type: { rules: 'Boolean' }
  validates :notify_emails, :attachments, data_type: { rules: Array }
  validates :notify_emails, array: { custom_format: { with: proc { |x| x.email_validator_regex }, allow_nil: true, accepted: :'valid email address' } }

  def initialize(request_params, item = nil, allow_string_param = false)
    super(request_params, item, allow_string_param)
    @body = item.body_html if !request_params.key?(:body) && item
    @item = item
  end

  def email_validator_regex
    private_api? ? ApiConstants::EMAIL_REGEX : ApiConstants::EMAIL_VALIDATOR
  end

  private

  def validate_attachment_size?
    private_api?
  end
end
