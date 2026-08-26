class Ticket::ConversationValidation < ApiValidation
  attr_accessor :body, :private, :user_id, :incoming, :notify_emails, :add_to_related,
                :attachments, :cc_emails, :bcc_emails, :item, :from_email, :send_survey, :send_sm_link, :conversation_id, :full_text, :created_at, :updated_at,
                :conversation_thread_info, :post_to_collab_thread

  validate :utf8_invalid_sequences, if: :utf8_encoding_enabled?
  validates :conversation_thread_info, data_type: { rules: Hash, required: true }, hash: { thread_id: { custom_numericality: { only_integer: true, greater_than: 0, required: true } }, thread_url: { data_type: { rules: String, required: true } },
                                                                                           channel_name: { data_type: { rules: String, required: true } }, context_id: { custom_numericality: { only_integer: true, greater_than: 0, required: true } },
                                                                                           context: { data_type: { rules: String, required: true }, custom_inclusion: { in: %w[tickets] } },
                                                                                           tool: { data_type: { rules: String, required: true }, custom_inclusion: { in: %w[ms_teams slack] } },
                                                                                           group_id: { data_type: { rules: String, required: true } },
                                                                                           note_action_type: { data_type: { rules: String, required: true }, custom_inclusion: { in: Ticket::ConversationConstants::NOTE_ACTION_TYPE } } }, if: :create_collab_note_action?
  validates! :body, data_type: { rules: String, required: true }, unless: :validate_body?
  validate :validate_conversation_note_body, if: :validate_collab_note_body?
  validates :full_text, data_type: { rules: String, allow_nil: true }
  validates :user_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true, ignore_string: :allow_string_param }
  validates :conversation_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true }
  validates :private, :incoming, :add_to_related, :send_survey, :send_sm_link, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
  validates :from_email, custom_format: { with: proc { |x| x.email_validator_regex }, allow_nil: true, accepted: :'valid email address' }
  validates :notify_emails, :attachments, :cc_emails, :bcc_emails, data_type: { rules: Array }
  validates :notify_emails, :cc_emails, :bcc_emails, custom_length: { maximum: -> { ::Ticket::ApiTicketConstants.max_email_count }, message_options: { element_type: :values } }
  validates :notify_emails, :cc_emails, :bcc_emails, array: { custom_format: { with: proc { |x| x.email_validator_regex }, allow_nil: true, accepted: :'valid email address' } }
  validates :created_at, :updated_at, date_time: { allow_nil: true }
  # Both should be less than current time
  validate :validate_created_at, if: -> { created_at && errors[:created_at].blank? }
  validate :validate_updated_at, if: -> { updated_at && errors[:updated_at].blank? }
  validate :validate_summary_text, if: :create_note_action_type?
  validates :post_to_collab_thread, data_type: { rules: 'Boolean' }, if: :create_note_action_type?
  validates :attachments, array: { data_type: { rules: ApiConstants::UPLOADED_FILE_TYPE, allow_nil: true } }, unless: :private_api?
  validates :attachments, file_size: {
    max: proc { AccountConstants.max_attachment_size_bytes },
    base_size: proc { |x| ValidationHelper.attachment_size(x.item) }
  }, unless: :private_api?
  def initialize(request_params, item, allow_string_param = false, action_name = nil)
    super(request_params, item, allow_string_param)
    @action_name = action_name
    @body = item.body_html if !request_params.key?(:body) && item
    @item = item
  end

  def attributes_to_be_stripped
    Ticket::ConversationConstants::ATTRIBUTES_TO_BE_STRIPPED
  end

  def email_validator_regex
    private_api? ? ApiConstants::EMAIL_REGEX : ApiConstants::EMAIL_VALIDATOR
  end

  def utf8_invalid_sequences
    begin
      if @body.present?
        errors[:utf8_invalid_sequences] = "invalid byte sequence in body" unless @body.to_s.force_encoding('UTF-8').valid_encoding?
      end
    rescue Encoding::UndefinedConversionError, ArgumentError
      errors[:utf8_invalid_sequences] = "invalid byte sequence in body"
    end
  end

  def utf8_encoding_enabled?
    flag = BaseRedis.get_key(Redis::RedisKeys::GLOBAL_FLAG_FOR_UTF8_ENCODING_VALIDATION)
    flag.nil? ? true : flag
  end

  def utf8_error_message?
    errors[:utf8_invalid_sequences].present?
  end

  def validate_created_at
    errors[:created_at] << :notes_time_lt_now if created_at && invalid_timestamp?(created_at)
  end

  def validate_updated_at
    if updated_at && invalid_timestamp?(updated_at)
      errors[:updated_at] << :notes_time_lt_now
    elsif errors[:created_at].blank? && created_at && updated_at && invalid_timestamp?(created_at, updated_at)
      errors[:updated_at] << :gt_notes_created_at
    end
  end

  def invalid_timestamp?(time_a, time_b = Time.zone.now)
    time_a.to_time.utc > time_b.to_time.utc
  end

  private

  def validate_body?
    utf8_error_message? || create_note_action_type?(Ticket::ConversationConstants::NOTE_ACTION_TYPE[0], true)
  end

  def validate_collab_note_body?
    !utf8_error_message? && create_note_action_type?(Ticket::ConversationConstants::NOTE_ACTION_TYPE[0], true)
  end

  def create_collab_note_action?
    @action_name.present? && @action_name.eql?('create_collab_note')
  end

  def create_note_action_type?(note_action_type = Ticket::ConversationConstants::NOTE_ACTION_TYPE[1], default_value = false)
    create_collab_note_action? && (!errors.include?(:conversation_thread_info) ? conversation_thread_info[:note_action_type].eql?(note_action_type) : default_value)
  end

  def validate_conversation_note_body
    errors.add(:body, :string_type_value) if body.present? && !body.is_a?(String)
  end

  def validate_summary_text
    errors.add(':conversation_thread_info.summary_text', :string_type_value) if conversation_thread_info[:summary_text].blank? || !conversation_thread_info[:summary_text].is_a?(String)
  end
end
