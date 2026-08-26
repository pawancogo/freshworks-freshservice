# frozen_string_literal: true

class SmtpMailbox < ApplicationRecord
  include ::CustomMailbox

  def error_type_name
    return unless error_state?
    error_key_name = ERROR_MAP[error_type.to_i]
    if Account.current.custom_mailbox_enhancements?
      error_key_name ||= (graph_connection? ? MS_GRAPH_OUT_CODE_MAPPING : SMTP_INTERNAL_ERROR_CODES_MAPPING)[error_type.to_i]
    end
    error_key_name || ERROR_MAP[UNKNOWN_ERROR_TYPE]
  end

  def graph_connection?
    server_name == MailboxConstants::MS_GRAPH_URL
  end

  private

  # will remove these methods as part of ERM cleanup
  def clear_cache
    return unless Account.current.custom_mailbox_enhancements?
    super
  end

  def check_error_and_send_mail
    return unless Account.current.custom_mailbox_enhancements?
    super
  end
end