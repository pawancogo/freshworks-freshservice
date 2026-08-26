module Itil::ApprovalModelHelper

  def approval_level
    @approval_level ||= self.approvals.maximum(:level_id).to_i
  end

  def approval_type
    approval = get_nth_level_approvals(approval_level).first
    approval.nil? ? nil : approval.approval_type
  end

  def latest_approvals
    self.approvals.where(:level_id => self.approval_level)
  end

  def matching_approvals
    approval_status.in?(Itil::Approval::is_rejected_or_approved) ? latest_approvals : approvals.nth_level(approval_level - 1)
  end

  def get_nth_level_approvals(level_id)
    self.approvals.where(:level_id => level_id)
  end

  def get_final_approval
    return get_final_approval_via_service if Account.current.approvals_writes_to_service?
    list = matching_approvals
    return unless list.present?
    status = get_nth_level_approval_status(self, list.first.level_id)
    list.where(:approval_status => status).order('updated_at DESC').first
  end

  def get_final_approval_via_service
    params = {}
    params[:scopes] = [
      {
        name: 'placeholder_approvals',
        arguments: {
          approvable_id: id,
          approvable_type: self.class.name
        }
      }
    ]
    params[:template_fields] = Itil::Notifier::APPROVAL_TEMPLATE_DATA.values
    data = ::Approval::ApprovalActionService.call(
      params: params,
      parent_obj: self,
      options: {client_type: :private},
      action: :approval_placeholder_data
    )
    ::Approval::Record::Base.call(response: data.response[:approval], placeholders: data.response[:placeholders]) if data.success?
  end

  # Added this to resolve workflow approval placeholders.
  def fetch_approval_details(evaluate_on, render_hash)
    approval = evaluate_on.get_final_approval
    return unless approval
    approver = approval&.member
    render_hash.update({'approval' => {'last_approver' => {'email' => approver.email, 'id' => approver.id}, 'last_approver_name' => approver.name, 'comments' => approval.latest_remark }}) if approver
  end
end
