# frozen_string_literal: true
class AnnouncementDelegator < BaseDelegator
  validate :department_validations, :group_validations, :agent_group_validations, :workspaces_validations, if: -> { @announcement.visibility == Itil::Announcement::VISIBILITY_BY_SYMBOL[:grouped_visibility] }
  validate :start_and_end_time_validation, if: -> { errors[:visible_from].blank? }
  validate :validate_workspace_id, if: -> { @workspace_id.present? }
  validate :validate_workspace_access, if: -> { @workspace_id.present? && @action == :update }
  validate :validate_start_date
  validate :slack_send_as
  validate :validate_grouped_visibility_update
  validate :validate_slack_integration
  GROUPED_VISIBILITY_KEYS = {
    grouped_visibility_options: 'grouped_visibility_options',
    agent_group_accessibles: 'agent_groups',
    group_accessibles: 'groups',
    department_accessibles: 'departments',
    workspace_accessibles: 'workspaces',
  }.with_indifferent_access

  def initialize(args, item = nil, current_user = nil)
    @announcement = item
    @announcement_args = args['itil_announcement']
    @departments = @announcement_args[:department_accessibles]
    @agent_groups = @announcement_args[:agent_group_accessibles]
    @groups = @announcement_args[:group_accessibles]
    @workspaces = @announcement_args[:workspace_accessibles]
    @workspace_id = @announcement_args['workspace_id']
    @action = args['action']&.to_sym
    super(item)
  end

  def validate_grouped_visibility_update
    return if !@action.eql?(:update) || visibility_is_grouped?
    grouped_visibility_keys.each do |grouped_visibility_key|
      key = GROUPED_VISIBILITY_KEYS[grouped_visibility_key]
      errors.add(key, message: 'must be blank')
    end
  end

  def slack_send_as
    return if valid_send_as
    errors.add(:slack_send_as, :only_logged_in_user_allowed)
  end

  def validate_start_date
    return unless active_announcement_updated?
    errors.add(:visible_from, :active_announcement_start_date)
  end

  def department_validations
    if (invalid_department_ids = @departments - Account.current.departments.where(id: @departments).ids).present?
      errors.add(:departments, :invalid_department_id, invalid_department_ids: invalid_department_ids.join(', '))
    end unless @departments.nil?
  end

  def group_validations
    if (invalid_groups = @groups - Account.current.requester_groups.where(id: @groups).ids).present?
      errors.add(:groups, :invalid_group_id, invalid_group_ids: invalid_groups.join(", "))
    end unless @groups.nil?
  end

  def workspaces_validations
    return if @workspaces.nil?

    invalid_groups = @workspaces - Account.current.workspaces_from_cache.visible.active_workspaces.where(display_id: @workspaces).pluck(:display_id)
    return if invalid_groups.blank?

    errors.add(:visible_to_workspace_ids, :invalid_client_id, invalid_client_ids: invalid_groups.join(', '), code: :invalid_workspace_id)
  end

  def agent_group_validations
    return unless invalid_group_ids_present?
    errors.add(:agent_groups, :invalid_group_id, invalid_group_ids: invalid_groups.join(', '))
  end

  def start_and_end_time_validation
    zonal_time = Time.zone.now
    end_date_changed = @announcement.planned_end_date_changed?
    start_date_changed = @announcement.planned_start_date_changed?
    errors.add(:visible_from, :gt_today) if start_date_changed && @announcement.planned_start_date < zonal_time.beginning_of_day
    errors.add(:visible_till, :start_time_gt_end_time) if end_date_changed && !@announcement.planned_end_date.nil? && @announcement.planned_end_date <= @announcement.planned_start_date
  end

  def validate_workspace_id
    active_workspace = Account.current.workspaces.where(state: Workspace::WORKSPACE_STATE[:active], display_id: @workspace_id).exists?
    errors.add(:workspace_id, message: :inactive_workspace_id, module_name: 'Announcements') unless active_workspace
  end

  def validate_workspace_access
    return if errors[:workspace_id].present?
    return if User.current.privilege?(:create_announcements, nil, options: { workspace_id: @workspace_id })
    errors.add(:workspace_id, message: :unaccessible_workspace_id)
  end

  def validate_slack_integration
    return if !@action.eql?(:update) || slack_enable_allowed?
    errors.add(:slack_enabled, message: :slack_enabled_not_allowed)
  end

  private

  def slack_enable_allowed?
    Account.current.slack_app || !@announcement_args.dig(:additional_config, :slack) || !@announcement.slack_enabled?
  end

  def visibility_is_grouped?
    @announcement_args['visibility'] && @announcement_args['visibility'].eql?('grouped_visibility') || @announcement.visibility.eql?(Itil::Announcement::VISIBILITY_BY_SYMBOL[:grouped_visibility])
  end

  def grouped_visibility_keys
    @announcement_args.keys & %w(grouped_visibility_options agent_group_accessibles group_accessibles department_accessibles workspace_accessibles)
  end

  def invalid_group_ids_present?
    @agent_groups.present? && invalid_groups.present?
  end

  def invalid_groups
    @_invalid_groups ||= (@agent_groups - Account.current.groups.where(id: @agent_groups).ids)
  end

  def valid_send_as
    send_as = @announcement_args.dig(:additional_config, :slack, :send_as)
    !send_as || User.current.email.eql?(send_as)
  end

  def active_announcement_updated?
    !@announcement.new_record? && @announcement.was_active? && @announcement.changes.key?(:planned_start_date)
  end
end
