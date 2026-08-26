# frozen_string_literal: true
class Itil::Approval::ApprovableDefaultFieldHelper
  def initialize(approval: , field: )
    @approval = approval
    @field = field
  end

  def call
    default_field_json
  end

  private

  def default_field_json
    case @field
    when 'requested_for'
      requested_for_hash
    when 'approval_requested_by'
      approval_requested_by_hash
    when 'total_cost'
      default_field_hash(total_cost)
    when 'category'
      category_hash
    when 'department'
      department_hash
    when 'agent'
      agent_hash
    when 'group'
      group_hash
    else
      default_field_hash(@approval.approvable.safe_send(:"#{@field}_name"))
    end
  end

  def total_cost
    "#{Account.current&.currency_symbol} #{'%.2f' % (@approval.approvable.service_request_cost || 0)}"
  end

  def category_hash
    default_field_hash(@approval.approvable.category) if @approval.approvable.category?
  end

  def department_hash
    default_field_hash(@approval.approvable.department_name) if @approval.approvable.department.present?
  end

  def msteams_label
    I18n.t("answer_bot.templates.#{@field}_with_emoji")
  end

  def slack_label
    I18n.t("answer_bot.templates.#{@field}_with_emoji_name")
  end

  def default_field_hash(value)
    {
      msteams_label: msteams_label,
      slack_label: slack_label,
      value: value
    }
  end

  def user_handles_hash(name, email)
    {
      name: name,
      user_handles: channel_user_info(email: email) || name
    }
  end

  def requested_for_hash
    value = user_handles_hash(@approval.approvable.requested_for_user&.name&.strip, @approval.approvable.requested_for_user.email)
    default_field_hash(value)
  end

  def approval_requested_by_hash
    value = user_handles_hash(@approval.user&.name&.strip, @approval.user.email)
    default_field_hash(value)
  end

  def agent_hash
    return unless @approval.approvable.responder_id?
    value = agents_handles_hash(@approval.approvable.agent_name, agent_email)
    default_field_hash(value)
  end

  def group_hash
    default_field_hash(@approval.approvable.group_name) if @approval.approvable.group_id?
  end

  def channel_user_info(email:)
    ServiceBot::Slack::UserInfo.new(params: { user_email: email }).call[:user_handle]
  end

  def agents_handles_hash(name, email)
    {
      name: name,
      user_handles: channel_user_info(email: email) || name
    }
  end

  def agent_email
    Account.current.users.find_by(id: @approval.approvable.responder_id).email
  end
end
