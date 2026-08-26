# frozen_string_literal: true
class Solution::ApprovalsController < ApiApplicationController
  APPROVAL_TO_ARTICLE_STATUS_MAP = {
    Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved] => Solution::Constants::STATUS_KEYS_BY_TOKEN[:approved],
    Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected] => Solution::Constants::STATUS_KEYS_BY_TOKEN[:edits_suggested]
  }.freeze

  before_action :validate_params, only: :update
  before_action :check_if_approval_belongs_to_user, :check_approval_responded_to, :check_force_authn_redis_key, only: [:update, :approve_and_publish]
  before_action :check_if_approval_belongs_to_user, only: [:update]
  before_action :check_approval_responded_to, only: [:update]
  after_action :remove_force_authn_redis_key, only: [:update, :approve_and_publish]

  def approve_and_publish
    if @item.approve! && @item.approvable.publish!
      head 204
    else
      render_errors({not_published: I18n.t("solutions.errors.not_published")})
    end
  end

  def update
    if set_approval_status_and_remark(@item, params)
      head 204
    else
      render_base_error(:internal_error, 500)
    end
  end

  private

  def check_if_approval_belongs_to_user
    return if @item.member_id == current_user.id || @item.delegatee_id == current_user.id
    render_request_error(:not_owner_of_approval, 403) and return
  end

  def remove_force_authn_redis_key
    current_user&.remove_force_authn_redis_key(session.id) if current_account && current_account.force_authn_for_public_url?
  end

  def check_force_authn_redis_key
    return unless current_account && current_account.force_authn_for_public_url? && Itil::Approval::APPROVAL_TOKEN_BY_KEY[params[:approval_status]] != :rejected
    val = current_user&.check_force_authn_redis_key(session.id)
    expected_val = "#{Itil::Approval::APPROVALS_PATH_BY_CLASS[@item.approvable.class.name]}#{@item.approvable.id}"
    render_request_error(:credentials_required, 401) if val != expected_val
  end

  def set_approval_status_and_remark(item, params)
    item.approval_status = params[:approval_status]
    item.remark ||= []
    item.remark << [params[:approval_status], params[:remark], Time.now.to_i]
    item.remark.last << { delegatee_id: item.delegatee_id } if current_user.id == item.delegatee_id
    item.approvable.status = APPROVAL_TO_ARTICLE_STATUS_MAP[params[:approval_status]] if Account.current.mee_article_lifecycle?
    item.save
  end

  def check_approval_responded_to
    current_status = Itil::Approval::APPROVAL_TOKEN_BY_KEY[@item.approvable.approval_status]
    render_request_error(:approval_already_responded, 403) and return if Itil::Approval::COMPLETED_APPROVAL_STATUS.include?(current_status)
  end

  def scoper
    current_account.approvals.includes(:approvable).where(approvable_type: Solution::Article)
  end

  def feature_name
    :solution_approvals
  end

  def validate_params
    params[cname].permit(:approval_status, :remark)
    approval = Solution::ApprovalValidation.new(params)
    render_custom_errors(approval, true)  unless approval.valid?
  end
end
