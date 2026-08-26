# frozen_string_literal: true
module Itil::FormFieldHelperMethods
  def show_attachments_in_approvals_page?
    Account.current.safe_send("#{approval_attachment_key}_approval_attachment?")
  end

  def approval_attachment_key
    eql?(Helpdesk::TicketField) ? 'ticket' : 'change' # self.eql?
  end

  def enable_approval_page_attachments
    Account.current.safe_send("enable_#{approval_attachment_key}_approval_attachment!")
  end

  def disable_approval_page_attachments
    Account.current.safe_send("clear_#{approval_attachment_key}_approval_attachment!")
  end
end
