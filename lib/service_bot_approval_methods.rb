# frozen_string_literal: true
module ServiceBotApprovalMethods
  def custom_fields_title
    approvable.is_a?(Helpdesk::Ticket) ? ServiceBot::Approval::CustomFieldTitle.new(approval: self).call : {}
  end

  def approvable_custom_fields
    approvable.is_a?(Helpdesk::Ticket) ? Itil::Approval::ApprovableCustomFields.new(approval: self).call : []
  end

  def approvable_default_fields
    approvable.is_a?(Helpdesk::Ticket) ? Itil::Approval::ApprovableDefaultFields.new(approval: self).call : []
  end
end
