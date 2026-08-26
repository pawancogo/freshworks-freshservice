# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Slack::ApprovalStatus::OpenApprovalStatusModalHelper
  include ServiceBot::ExperienceHandler::Helper::OpenApprovalStatus::CommonParams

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
      user_info = get_user_info_from_channel(approval.member.email)
      {
        approver_name: approval.member.name,
        approval_status: approval_status(approval),
        remarks: remarks(approval: approval),
        user_handle: slack_user_handle(user_info, approval),
        approver_image: approver_image(user_info)
      }
    end
  end

  def get_user_info_from_channel(user_email)
    ServiceBot::Slack::UserInfo.new(params: { user_email: user_email}).call
  end

  def slack_user_handle(user_info, approval)
    user_info&.dig(:user_handle) || approval.member.name
  end

  def approver_image(user_info)
    image_url = user_info&.dig(:user_image)
    image_url.presence || default_user_image
  end

  def default_user_image
    "#{ASSETS_PATH}/avatar.png"
  end

  def approval_status(approval)
    status = Itil::Approval::APPROVAL_NAMES_BY_KEY[approval.approval_status]
    status.in?([:approved, :rejected]) ? I18n.t("answer_bot.slack.#{status}") : I18n.t("answer_bot.slack.pending")
  end
end
