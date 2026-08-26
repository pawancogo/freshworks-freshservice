# frozen_string_literal: true
class OutgoingEmailEventProcessor < BaseWorker
  include EmailFailureConstants
  sidekiq_options queue: :outgoing_email_event_processor, retry: 3

  attr_reader :message

  def perform(args)
    begin
      log_with_tags("Processing Message: #{args}")
      @message = args.deep_symbolize_keys!
      if valid_message?
        load_ticket_or_note
        process_and_save_event if (@ticket && notification_email? && !duplicate_record?(@ticket)) || (@note && conversation_email? && !duplicate_record?(@note) && valid_to_email?)
      else
        log_with_tags('Invalid Message')
      end
    rescue ActiveRecord::RecordNotUnique => e
      log_with_tags("Exception duplicate entry: #{e.message}")
    rescue => e
      log_with_tags("Exception while processing msg: #{e.message}, exp: #{e}")
      raise 'Retrying job to process the event!'
    end
  end

  private

  def valid_message?
    valid_params? && valid_email_failure? && valid_internal_code? && valid_email_type? && valid_event? && not_fs_internal_email?
  end

  def valid_params?
    MANDATORY_FIELDS.all? { |mandatory_key| message.key?(mandatory_key) }
  end

  def valid_email_failure?
    [:event, :internal_code, :email_type].all? { |key| message[key].present? && message[key].is_a?(String) }
  end

  def valid_email_type?
    EmailNotification::TICKET_EMAIL_NOTIFICATION_TYPES.value?(message[:email_type])
  end

  def valid_event?
    FAILURE_EVENTS.include?(message[:event].downcase.to_sym)
  end

  def valid_internal_code?
    valid_code = FAILURE_INTERNAL_CODE_KEYS.include?(message[:internal_code])
    log_with_tags('Internal code is not supported') unless valid_code
    valid_code
  end

  def not_fs_internal_email?
    FS_INTERNAL_EMAILS.exclude?(message[:to_email])
  end

  # When the pipeline echoes our X-FD-Skip-Email-Failure-Workflow header in the failure payload, we still create OEF but mark it so workflow is not enqueued.
  def skip_wf_agent_comment_email?
    key = EMAIL_CONTEXT_PAYLOAD_KEY
    (message[key.to_sym] || message[key]).eql?('wf_agent_comment_email')
  end

  def log_with_tags(msg)
    Rails.logger.tagged('OUTGOING_EMAIL_EVENT') { Rails.logger.info(msg) }
  end

  def process_and_save_event
    build_object
    return unless @item.save!
    update_schema_less_column
  end

  def update_schema_less_column
    if notification_email? && @ticket.schema_less_ticket.header_info[:email_notification_failure].nil?
      update_schema_less_ticket
    elsif conversation_email? && (@note.schema_less_note.header_info.nil? || @note.schema_less_note.header_info[:email_conversation_failure].nil?)
      update_schema_less_note_and_ticket
    end
  end

  def update_schema_less_ticket
    @ticket.schema_less_ticket.update_columns(text_tc01: @ticket.schema_less_ticket.text_tc01.deep_merge(email_notification_failure: true))
  end

  def update_schema_less_note_and_ticket
    @note.schema_less_note.update_columns(text_nc01: (@note.schema_less_note.text_nc01 || {}).deep_merge(email_conversation_failure: true))
    return unless @ticket.schema_less_ticket.text_tc01[:email_conversation_failure].nil?
    @ticket.schema_less_ticket.update_columns(text_tc01: @ticket.schema_less_ticket.text_tc01.deep_merge(email_conversation_failure: true))
  end

  def build_object
    @item = (notification_email? ? @ticket : @note).outgoing_email_failures.build({ email_type: get_email_type, email: message[:to_email], failure_reason: get_failure_reason })
    @item.skip_workflow_enqueue = true if skip_wf_agent_comment_email?
  end

  def valid_to_email?
    is_valid = included_in_to_cc_bcc_emails?(@note)
    log_with_tags('Invalid to email address') unless is_valid
    is_valid
  end

  def load_ticket_or_note
    @ticket = Account.current.tickets.find_by(display_id: message[:ticket_id]) if message[:ticket_id].present? && message[:ticket_id] > 0
    @note = Account.current.notes.find_by(id: message[:note_id]) if message[:note_id].present? && message[:note_id] > 0
    log_with_tags('No ticket/note with the give id') unless @ticket || @note
  end

  def get_failure_reason
    EmailFailureConstants::BOUNCED_CATEGORY[message[:internal_code]] || EmailFailureConstants::DROPPED_CATEGORY[message[:internal_code]]
  end

  def get_email_type
    EmailNotification::TICKET_EMAIL_NOTIFICATION_TYPES.key(message[:email_type].downcase)
  end

  def notification_email?
    @notification_email ||= NOTIFICATION_EMAIL_FAILURE_TYPES.include?(message[:email_type].downcase)
  end

  def conversation_email?
    @conversation_email ||= CONVERSATION_EMAIL_FAILURE_TYPES.include?(message[:email_type].downcase)
  end

  def duplicate_record?(obj)
    duplicate = obj.outgoing_email_failures.where('email_type = ? AND email = ? AND failure_reason = ?', get_email_type, message[:to_email], get_failure_reason).exists?
    log_with_tags('Duplicate record') if duplicate
    duplicate
  end

  def included_in_to_cc_bcc_emails?(note)
    to_emails, cc_emails, bcc_emails = note.to_cc_bcc_emails
    to_emails.include?(message[:to_email]) || cc_emails.include?(message[:to_email]) || bcc_emails.include?(message[:to_email])
  end
end
