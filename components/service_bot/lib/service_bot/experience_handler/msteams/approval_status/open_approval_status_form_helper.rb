# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Msteams::ApprovalStatus::OpenApprovalStatusFormHelper
  include ServiceBot::ExperienceHandler::Helper::OpenApprovalStatus::CommonParams
  APPROVAL_LABEL_MAP = { rejected: 'Rejected_Label', approved: 'Approved_Label' }
  APPROVAL_LABEL_MAP.default = 'Pending_label'
  def initialize(params:)
    @params = params
  end

  def template_params
    {
      approval_details: approval_details,
    }.merge(common_template_params)
  end

  private

  def approval_details
    approvals.map do |approval|
      {
        approver_name: approval.member.name,
        approval_status_image: approval_status_image(approval),
        remarks: remarks(approval: approval),
        current_user: approval.member.id == User.current.id
      }
    end
  end

  def approval_status_image(approval)
    "#{ASSETS_PATH}/#{APPROVAL_LABEL_MAP[approval_status(approval)]}_2x.png"
  end

  def approval_status(approval)
    Itil::Approval::APPROVAL_NAMES_BY_KEY[approval.approval_status]
  end
end
