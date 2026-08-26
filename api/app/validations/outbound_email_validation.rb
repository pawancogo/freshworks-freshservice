# frozen_string_literal: true

class OutboundEmailValidation < ApiValidation
  attr_accessor :to, :from, :cc, :bcc, :reply_to, :subject, :body, :agent_notification, :placeholders, :attachments,
                :attachment_ids, :action, :s3_file_path, :template, :error_message, :app_name, :import_metrics,
                :installed_application_id, :attachment_id

  validates :from, data_type: { rules: String }, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }

  validates :to, required: true, data_type: { rules: Array }, array: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' } }, unless: :incoming_from_devops?

  validates :cc, :bcc, :reply_to, data_type: { rules: Array }, array: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' } }
  validates :cc, :bcc, :reply_to, :to, custom_length: { maximum: -> { ::Ticket::ApiTicketConstants.max_email_count }, message_options: { element_type: :values } }

  validates :subject, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
  validates :body, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT, message: :too_long_too_short }
  validates :agent_notification, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
  validates :placeholders, data_type: { rules: Hash }
  validates :s3_file_path, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }, on: :outbound_email_by_user_id
  validates :template, data_type: { rules: String }, custom_inclusion: { in: EmailNotifierRequestParams::EMAIL_TEMPLATE_MAP }, on: :outbound_email_by_user_id
  validates :error_message, data_type: { rules: String }, on: :outbound_email_by_user_id
  validates :app_name, data_type: { rules: String }, custom_inclusion: { in: %w[azure_devops jira github app_not_found] }, on: :outbound_email_by_user_id
  validates :import_metrics, data_type: { rules: Hash }, hash: {
    total: { data_type: { rules: Integer } },
    failed: { data_type: { rules: Integer } },
    uploaded: { data_type: { rules: Integer } }
  }, on: :outbound_email_by_user_id
  validates :installed_application_id, data_type: { rules: Integer }, on: :outbound_email_by_user_id
  validates :attachment_id, data_type: { rules: Integer }, on: :outbound_email_by_user_id
  validates :attachments,
    {
      data_type: { rules: Array },
      array: {
        data_type: { rules: Hash },
        hash: {
          name: { data_type: { required: true, rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
          content: { data_type: { required: true, rules: String } },
          content_type: { data_type: { required: true, rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } }
        }
      }
    }
  validates :attachment_ids,
    data_type: { rules: Array, allow_nil: true },
    array: { data_type: { rules: Integer } }

  def initialize(request_params, item = nil, allow_string_param = false, action = nil)
    self.skip_hash_params_for_parameters = ['to_workspace_roles']
    @action = action
    super(request_params, item, allow_string_param)
  end

  def incoming_from_devops?
    action.eql?(:outbound_email_by_user_id)
  end
end
