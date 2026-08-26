# frozen_string_literal: true
class CustomMailboxStatusProcessor < BaseWorker
  include MailboxConstants
  sidekiq_options queue: :custom_mailbox_status_poller

  attr_reader :is_smtp, :message

  def perform(args)
    newrelic_begin_rescue(args) do
      @message = args.deep_symbolize_keys!
      return unless valid_mailbox_type? && valid_status? && (check_suspension_warning? || valid_internal_code?)
      set_mailbox_type
      return if can_skip_event?
      process_event
    end
  end

  private

  def valid_mailbox_type?
    MailboxConstants::TYPE.include?(message[:protocol_type])
  end

  def valid_status?
    MailboxConstants::STATUS.include?(message[:status].downcase)
  end

  def valid_internal_code?
    return true unless Account.current.custom_mailbox_enhancements?
    internal_code_lookup.present?
  end

  # Look up the message's internal_code in the right map (IMAP/SMTP/MS_GRAPH). Returns the mapped value or nil.
  def internal_code_lookup
    @internal_code_lookup ||= lookup_internal_code_by_protocol
  end

  def lookup_internal_code_by_protocol
    code = message[:internal_code]
    mapped = case message[:protocol_type]
             when IMAP then IMAP_INTERNAL_ERROR_CODES[code]
             when MS_GRAPH_API then ms_graph_internal_error_code(code)
             else SMTP_INTERNAL_ERROR_CODES[code]
    end
    Rails.logger.info("Custom mailbox internal code #{code} is not supported") unless mapped
    mapped
  end

  def ms_graph_internal_error_code(code)
    (ms_graph_mail_type == :incoming) ? MS_GRAPH_IN_CODE_IDS[code] : MS_GRAPH_OUT_CODE_IDS[code]
  end

  # SendAsDenied occurs when an email is submitted using the settings of mailbox A, but the FROM address used belongs to mailbox B. It's a issue with the product, not the mailbox.
  def can_skip_event?
    return if check_suspension_warning?
    error_msg = message.dig(:error, :message) || ''
    is_smtp && (error_msg.include?(SEND_AS_DENIED_ERROR) || error_msg.include?(CONN_LIMIT_EXCEEDED_ERROR))
  end

  def valid_imap_message?
    MailboxConstants::MANDATORY_IMAP_FIELDS.all? { |mandatory_key| (message.key?(mandatory_key) && message[mandatory_key].present?) }
  end

  def valid_smtp_message?
    MailboxConstants::MANDATORY_SMTP_FIELDS.all? { |mandatory_key| (message.key?(mandatory_key) && message[mandatory_key].present?) }
  end

  def set_mailbox_type
    @is_smtp = message[:protocol_type].eql?('SMTP')
  end

  def process_event
    email_config = Account.current.email_configs.find_by(id: message[:mailbox_id])
    error_code = get_error_code
    if Account.current.custom_mailbox_enhancements? && (is_smtp || outgoing_graph) && valid_smtp_message?
      mailbox = email_config&.smtp_mailbox
    elsif (message[:protocol_type].eql?('IMAP') || incoming_graph) && valid_imap_message?
      mailbox = email_config&.imap_mailbox
    end
    unless email_config && mailbox
      Rails.logger.info("custom mailbox status : Email config or IMAP/SMTP mailbox is missing - #{message.inspect}")
      return
    end
    send_custom_mailbox_notification(mailbox, error_code)
  end

  def send_custom_mailbox_notification(mailbox, error_code)
    if error_code.to_i == SUSPENSION_WARNING
      mailbox.send_warning_notification_mail(message)
    else
      mailbox.process_and_update_error_type(error_code)
    end
  end

  def get_error_code
    if message[:status].casecmp?('failed')
      error_code = message.dig(:error, :code).to_i
      error_code = MailboxConstants::UNKNOWN_ERROR_TYPE unless MailboxConstants::KNOWN_ERROR_MAP.key?(error_code)
      error_code = internal_code_lookup if Account.current.custom_mailbox_enhancements?
    elsif message[:status].casecmp?('running')
      error_code = MailboxConstants::RUNNING
    elsif message[:status].casecmp?('suspended')
      error_code = MailboxConstants::SUSPENDED
    elsif message[:status].casecmp?('suspension_warning')
      error_code = MailboxConstants::SUSPENSION_WARNING
    end
    error_code
  end

  def ms_graph_mail_type
    return nil unless message[:protocol_type] == MS_GRAPH_API
    return :outgoing if message[:mail_type].eql?('CUSTOM_SMTP')
    return :incoming if message[:mail_type].eql?('INCOMING')
    nil
  end

  def outgoing_graph
    ms_graph_mail_type == :outgoing
  end

  def incoming_graph
    ms_graph_mail_type == :incoming
  end

  def check_suspension_warning?
    message[:status].casecmp?('suspension_warning')
  end
end
