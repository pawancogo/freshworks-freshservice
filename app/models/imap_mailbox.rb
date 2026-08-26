# frozen_string_literal: true

class ImapMailbox < ApplicationRecord
  include ::CustomMailbox

  before_save :set_imap_timeout

  def selected_server_profile
    selected_profile = MailboxConstants::MAILBOX_SERVER_PROFILES.select {|server| server_name && server_name.casecmp("imap.#{server[4]}") == 0}
    selected_profile.first.nil? ?  "other" : selected_profile.first[0].to_s
  end

  def error_type_name
    return unless error_state?
    error_key_name = ERROR_MAP[error_type.to_i]
    if Account.current.custom_mailbox_enhancements?
      error_key_name ||= (graph_connection? ? MS_GRAPH_IN_CODE_MAPPING : IMAP_INTERNAL_ERROR_CODES_MAPPING)[error_type.to_i]
    end
    error_key_name || ERROR_MAP[UNKNOWN_ERROR_TYPE]
  end

  def graph_connection?
    server_name == MailboxConstants::MS_GRAPH_URL
  end
  private

  def set_imap_timeout
    self.timeout = 60 * MailboxConstants::TIMEOUT_OPTIONS[self.selected_server_profile.to_sym]
  end
end
