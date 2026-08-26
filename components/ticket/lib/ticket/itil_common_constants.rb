# frozen_string_literal: true

module Ticket
  module ItilCommonConstants
    TICKET_ID = %w(ticket_id)
    INDEX_FIELDS = %w(format version) | TICKET_ID
    UPDATE_FIELDS = %w(id type)
    LINK = 'link'
    UNLINK = 'unlink'
  end
end
