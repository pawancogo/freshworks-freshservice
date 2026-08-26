# frozen_string_literal: true
class ApprovalModuleMapping < ApplicationRecord
  include Itil::ApprovalModelHelper
  include Itil::ApprovalActions
  include SecurityNotification
  include ::UtilityConcerns::CentralService

  belongs_to_account
  belongs_to :actionable, polymorphic: true
  has_many :approvals, as: :approvable, class_name: 'Itil::Approval', dependent: :destroy
  before_save :collect_changes
  before_create :set_workspace_id, if: -> { workspace_id.nil? }
  after_commit :create_leader_approvals, on: :create
  after_commit -> { update_approvals_statuses(latest_approvals) }
  after_commit :process_approval, on: :update
  after_commit :cancel_approvals, on: :update
  attr_accessor :status_approval

  central_publishable central_target: :approval_module_mapping, blueprint: ApprovalModuleMappingBlueprint

  scope :requested, -> { where(approval_status: APPROVAL_KEYS_BY_TOKEN[:requested]) }
  scope :agent_actions, -> { where(actionable_method: ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_addition, :member_leader_addition, :observer_addition, :observer_leader_addition, :grant_leader_permission)) }
  scope :admin_approvals, -> { where(actionable_method: ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:disable_approval, :disable_restriction, :delete_restricted_group)) }
  scope :disable_add_agent_approval, -> { where(actionable_method: ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:disable_approval)) }
  scope :disable_restriction_approval, -> { where(actionable_method: ACTIONABLE_METHODS_KEYS_BY_TOKEN[:disable_restriction]) }
  scope :delete_restricted_group_approval, -> { where(actionable_method: ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_group]) }
  scope :admin_actions, -> { where(actionable_method: ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:disable_approval, :disable_restriction, :delete_restricted_group)) }

  APPROVALS_STATUSES = [
    [:requested, 0],
    [:approved,  1],
    [:rejected,  2],
    [:cancelled, 3]
  ]
  APPROVAL_KEYS_BY_TOKEN = Hash[APPROVALS_STATUSES.map { |i| [i[0], i[1]] }]
  APPROVAL_TOKENS_BY_KEY = Hash[APPROVALS_STATUSES.map { |i| [i[1], i[0]] }]

  ACTIONABLE_METHODS = [
    [:member_addition, 0],
    [:observer_addition, 1],
    [:member_leader_addition, 2],
    [:observer_leader_addition, 3],
    [:grant_leader_permission, 4],
    [:disable_approval, 5],
    [:disable_restriction, 6],
    [:delete_restricted_group, 7],
    [:delete_restricted_workspace, 8]
  ]

  ACTIONABLE_METHODS_KEYS_BY_TOKEN = Hash[ACTIONABLE_METHODS.map { |i| [i[0], i[1]] }]
  ACTIONABLE_METHODS_TOKENS_BY_KEY = Hash[ACTIONABLE_METHODS.map { |i| [i[1], i[0]] }]

  def to_liquid
    @approval_module_mapping_drop ||= ApprovalModuleMappingDrop.new self
  end

  def collect_changes
    @model_changes = changes.symbolize_keys
  end

  def model_changes
    @model_changes
  end

  def resend_approval
    approvals.requested_approvals.each do |approval|
      approval.update({
      approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested],
      remainder: true
    })
    end
  end

  def cancel
    self.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
    save
  end

  def create_leader_approvals
    leaders_to_be_notfied = actionable.leaders.map(&:id)
    leaders_to_be_notfied.each do |user_id|
      approval = approvals.build(member_id: user_id)
      approval.user_id = User.current.id
      approval.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
      approval.approval_type = Itil::Approval::APPROVAL_TYPES_KEYS_BY_TOKEN[:first_responder]
      approval.save!
      approval
    end
  end

  def portal_host
    account.host
  end

  def requested_for
    return nil unless actionable_data
    @requested_for ||= account.technicians.find_by(id: actionable_data)
  end

  def subject
    action_method = action_type.to_s
    I18n.t("mailer_notifier.security_notification.#{action_method}_approval_requested_subject",  group_name: actionable.name, agent_name: requested_for&.name )
  end

  def iris_notification_subject
    action_method = action_type.to_s
    I18n.t("mailer_notifier.security_notification.#{action_method}_iris_notification_subject",  group_name: actionable.name, agent_name: requested_for&.name )
  end

  # rubocop:disable Style/RedundantSelf
  def set_approval_status(status, approval)
    self.update(approval_status:  status, status_approval: approval)
    return unless status == APPROVAL_KEYS_BY_TOKEN[:approved]
    if agent_added? || grant_leader?
      actionable.user_addition_on_approval(self)
    elsif actionable_method.eql?(ACTIONABLE_METHODS_KEYS_BY_TOKEN[:disable_approval])
      disable_approval_or_restriction_on_approval({approval_required: false})
    elsif actionable_method.eql?(ACTIONABLE_METHODS_KEYS_BY_TOKEN[:disable_restriction])
      disable_approval_or_restriction_on_approval({restricted: false})
    elsif actionable_method.eql?(ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_group])
      actionable.destroy
    elsif actionable_method.eql?(ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace])
      actionable.update(state: Workspace::WORKSPACE_STATE[:archived])
    end
  end
  # rubocop:enable Style/RedundantSelf

  def disable_approval_or_restriction_on_approval(params)
    actionable.update(params)
  end

  # rubocop:disable Metrics/AbcSize
  def process_approval
    return unless model_changes.include?(:approval_status) && Itil::Approval.is_rejected_or_approved.include?(approval_status)
    to_emails = if actionable.is_a?(Workspace) && APPROVAL_TOKENS_BY_KEY[approval_status].to_s == 'rejected'
      [status_approval.user.email]
    elsif actionable.is_a?(Workspace)
      actionable.leaders.map(&:email)
    else
      actionable.leaders.map(&:email) - [status_approval.member.email]
    end
    to_emails = to_emails | account.admin_task_agents.map(&:email) if leader_added? && approved?
    return if to_emails.blank?
    action_method = action_type.to_s
    requested_for = account.technicians.find_by(id: actionable_data) if actionable_data
    group_name = actionable.name
    changed_attributes = { performed_by: status_approval.member, approval_raised_by: status_approval.user , sandbox_enabled: false, requested_for: requested_for, group_name: group_name}
    changed_attributes[:remark] = status_approval.remark
    if account.is_sandbox_account?
      changed_attributes[:sandbox_enabled] = true
      Sharding.select_shard_of(account.fetch_prod_account_id) do
        prod_account = Account.fetch_by_id(account.fetch_prod_account_id)
        changed_attributes[:prod_account_name] = prod_account.name
        changed_attributes[:prod_account_url] = prod_account.full_domain
      end
    end
    if action_method == 'disable'
      changed_attributes[:action_type] = action_method
      changed_attributes[:user_addition_auto_approve_info] = "#{action_method}_approval_approved_user_addition_auto_approve_info"
      changed_attributes[:leader_conversion_auto_approve_info] = "#{action_method}_approval_approved_leader_conversion_auto_approve_info"
      user_addition_approvals = actionable.approval_module_mappings.where(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_addition, :member_leader_addition, :observer_addition, :observer_leader_addition)).requested
      leader_conversion_approvals = actionable.approval_module_mappings.where(actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:grant_leader_permission)).requested
      changed_attributes[:users_to_be_added] = account.technicians.where(id: user_addition_approvals.map(&:actionable_data)).map { |user| { name: user.name, email: user.email } }
      changed_attributes[:leaders_to_be_converted] = account.technicians.where(id: leader_conversion_approvals.map(&:actionable_data)).map { |user| { name: user.name, email: user.email } }
    end
    changed_attributes[:action_performed] = APPROVAL_TOKENS_BY_KEY[approval_status].to_s
    changed_attributes[:action_key] = "#{action_method}_approval_approved_or_rejected_info"
    changed_attributes[:additional_info] = actionable.is_a?(Workspace) ? "#{action_method}_approval_#{APPROVAL_TOKENS_BY_KEY[approval_status].to_s}_additional_info_2" : "#{action_method}_approval_#{APPROVAL_TOKENS_BY_KEY[approval_status].to_s}_additional_info"
    subject = "mailer_notifier.security_notification.#{action_method}_approval_#{APPROVAL_TOKENS_BY_KEY[approval_status].to_s}_subject"
    template_name = actionable.is_a?(Workspace) ? 'restricted_workspace_approval_approved_or_rejected_mail' : 'restricted_group_approval_approved_or_rejected_mail'
    notify_admins(self, subject, template_name, changed_attributes, {to_emails: to_emails, requested_for: requested_for, group_name: group_name})
  end

  def cancel_approvals
    return unless model_changes.include?(:approval_status) && approval_status == APPROVAL_KEYS_BY_TOKEN[:cancelled]
    to_emails = approvals.requested_approvals.map(&:member).map(&:emails).flatten
    approvals.requested_approvals.each { |approval| approval.cancel! }
    action_method = action_type.to_s
    requested_for = account.technicians.find_by(id: actionable_data) if actionable_data
    group_name = actionable.name
    changed_attributes = { performed_by: User.current,  sandbox_enabled: false, requested_for: requested_for, group_name: group_name}
    changed_attributes[:action_key] = "#{action_method}_approval_withdrawn_info"
    subject = "mailer_notifier.security_notification.#{action_method}_approval_withdrawn_subject"
    notify_admins(self, subject, 'restricted_group_approval_withdrawn_mail', changed_attributes, {to_emails: to_emails, requested_for: requested_for, group_name: group_name})
  end
  # rubocop:enable Metrics/AbcSize

  def push_actionable_to_central(approval)
    return unless actionable_type.in?(%w[Group Workspace]) && APPROVAL_TOKENS_BY_KEY.key?(approval.approval_status)
    actionable.requested_by = nil if actionable_type == 'Group'
    params = actionable.collect_properties_v2
    params[:central_changes][:model_changes] = central_data(approval)
    generate_event_id
    push_to_central_v2(params)
    actionable.requested_by = approval.user if actionable_type == 'Group' && approved?
  end

  def leader_added?
    ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_leader_addition, :observer_leader_addition, :grant_leader_permission).include?(actionable_method)
  end

  def agent_added?
    ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_addition, :member_leader_addition, :observer_addition, :observer_leader_addition).include?(actionable_method)
  end

  def grant_leader?
    ACTIONABLE_METHODS_KEYS_BY_TOKEN[:grant_leader_permission] == actionable_method
  end

  def member_added?
    ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_addition, :member_leader_addition).include?(actionable_method)
  end

  def observer_added?
    ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:observer_addition, :observer_leader_addition).include?(actionable_method)
  end

  def added_agent_type
    if ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_addition, :member_leader_addition).include?(actionable_method)
      :member
    elsif ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:observer_addition, :observer_leader_addition).include?(actionable_method)
      :observer
    end
  end

  def action_type
    if ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_addition, :observer_addition).include?(actionable_method)
      :member_addition
    elsif ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:member_leader_addition, :observer_leader_addition).include?(actionable_method)
      :member_leader_addition
    elsif grant_leader?
      :grant_leader
    elsif ACTIONABLE_METHODS_KEYS_BY_TOKEN.fetch_values(:disable_approval).include?(actionable_method)
      :disable
    else
      ACTIONABLE_METHODS_TOKENS_BY_KEY[actionable_method]
    end
  end

  APPROVAL_KEYS_BY_TOKEN.keys.each do |approval_status|
    define_method("#{approval_status}?") do
      self.approval_status == APPROVAL_KEYS_BY_TOKEN[approval_status]
    end
  end

  def central_data(approval)
    approval_changes = approval.instance_variable_get(:@central_changes)
    params = approval_changes.slice(*[:approvable_id, :approval_status])
    params.tap do
      params[:approver] = approval.member.slice(:id, :name, :email)
      params[:actionable_method] = actionable_method
      params[:actionable_type] = actionable_type
      params[:requested_for] = requested_for.slice(:id, :name, :email) if requested_for
    end
    {approvals: params}
  end

  def set_workspace_id
    if actionable.is_a?(Workspace)
      self.workspace_id = actionable.display_id
    else
      self.workspace_id = actionable.workspace_id.presence
    end
  end
end
