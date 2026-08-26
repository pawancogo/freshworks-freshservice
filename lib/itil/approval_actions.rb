module Itil::ApprovalActions
  include Itil::ApprovalHelperMethods

  def update_approvable_status(active_approvals)
    self.approval_status = get_approval_status(self.approval_type,active_approvals)
  end

  def update_approvals_statuses(approvals)
    return unless approvals.present? && self.is_approval_status_changed? 
    approval_type = get_approval_type(approvals)
    if (self.approval_approved? || self.approval_rejected?)
      update_approvals_in_requested_state approvals
    elsif self.approval_requested?
      update_approvals_in_peer_responded_state approvals
    end
  end

  def update_approvals_in_peer_responded_state approvals
    approvals.each do |approval|
      approval.update_attribute(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]) if approval.approval_peer_responded?
    end
  end

  def update_approvals_in_requested_state approvals
    approvals.each do |approval|
      approval.update_attribute(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]) if approval.approval_requested?
    end
  end

  %w(peer_responded requested approved rejected).each { |mod|
    define_method("approval_#{mod}?") { self.approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[mod.to_sym]) }
  }

  %w(approval_status approval_type created_at).each { |mod|
    define_method("is_#{mod}_changed?") { model_changes.key?(mod.to_sym) }
  }

  def get_approval_type(approvals)
    approvals[0].approval_type
  end

  def everyone_type?
    item = self.is_a?(Itil::Ticket) ? self.ticket : self
    approval_type = find_approval_type(item)
    approval_type.nil? || approval_type == Itil::Approval::APPROVAL_TYPES_BY_KEY.key(:everyone)
  end

end