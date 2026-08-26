# frozen_string_literal: true

class Dashboard::BoardDelegator < BaseDelegator
  include Dashboard::Constants

  validate :dashboards_count, unless: -> { @item.id }
  validate :visibility_options, if: -> { @item.is_shared }
  validate :widgets_count, unless: -> { validation_context == :clone }

  def initialize(record, options)
    @item = record
    @widgets_attributes = options['widgets_attributes'] || []
    @visibility_options = options['visibility'] || {}
    @new_wdigets = Hash.new(0)
    super(record)
  end

  def dashboards_count
    max_reached = (User.current.agent.shared_dashboards.count < Dashboard::Constants::SHARED_DASHBOARD_MAX_COUNT) ? false : true
    @errors.add(:max_dashboard_reached, 'true') if max_reached
  end

  def visibility_options
    if Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:all_agents].eql?(@visibility_options['visibility']) and
                      !can_manage_team_dashboard?
      @errors.add('invalid', I18n.t('validation.dashboard.unauthorized'))
    elsif Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents].eql?(@visibility_options['visibility']) and !valid_group_id?
      @errors.add(:group_id, I18n.t('validation.dashboard.invalid_group'))
    elsif Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me].eql?(@visibility_options['visibility']) and
      !(@visibility_options['group_id'].nil? || @visibility_options['group_id'].blank?)
      @errors.add(:group_id, I18n.t('validation.dashboard.invalid_group'))
    elsif Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:workspace_agents].eql?(@visibility_options['visibility']) && !valid_workspace_id?
      @errors.add(:workspace_id, I18n.t('validation.dashboard.invalid_workspace'))
    end
  end

  def can_manage_team_dashboard?
    # In a multi-WS account, the creation or updating of a dashboard with all_agents visibility is limited to IT agents who have privileges at the account level.
    return User.current.it_agent? && User.current.ws_global_access?(:manage_team_dashboards) if Workspace.multi_workspace_mode?
    return true
  end

  def valid_workspace_id?
    # Business agent is not allowed to change the dashboard visibility (agents in workspace) to IT workspace
    return false if User.current.business_agent? && Account.current.workspaces.visible.find_by(display_id: @visibility_options[:workspace_id])&.it_like_template?
    User.current.user_workspaces_exclude_global(:manage_team_dashboards).map(&:display_id).include?(@visibility_options[:workspace_id])
  end

  def valid_group_id?
    if Workspace.multi_workspace_mode?
      workspace_id = Account.current.groups.find_by(id: @visibility_options['group_id'])&.workspace_id
      # Business agent is not allowed to change the dashboard visibility (Agents in group) to IT workspace groups
      return false if User.current.business_agent? && Account.current.workspaces.visible.find_by(display_id: workspace_id)&.it_like_template?
      return false unless User.current.user_workspace_ids(:manage_team_dashboards).include?(workspace_id)
    end
    User.current.agent_groups.where(group_id: @visibility_options['group_id']).exists?
  end

  def widgets_count
    plan = Account.current.subscription_from_cache.subscription_plan.canon_name
    max_reached = false
    plan_limit = WIDGET_COUNT_LIMITATION_PER_PLAN[plan]
    gamification_limit = Account.current.workspaces.visible.length
    plan_limit = plan_limit.deep_dup.merge!({leaderboard: gamification_limit, achievement: gamification_limit})
    error_hash = {}
    grouped_widgets.each do |k, v|
      widget = WIDGET_MODULES_BY_NAME[k].to_sym
      if v > plan_limit[widget] && @new_wdigets[k] > 0
        error_hash[widget] = plan_limit[widget].to_s
        max_reached = true
      end
    end
    @errors.add(:max_reached, error_hash.to_json) if max_reached
    return false if max_reached
  end

  def grouped_widgets
    @grouped_widgets ||= @widgets_attributes.each_with_object({}) do |widget, hsh|
      next if widget['widget_type'].nil?
      if ES_WIDGETS.value?(widget['widget_type'].to_i)
        type = WIDGET_MODULE_TOKEN_BY_NAME['es_widget']
        hsh[type] ||= ES_WIDGETS.values.inject(0) { |sum, sub_type| sum + saved_widgets[sub_type].to_i }
      elsif FRESHVISUAL_WIDGETS.value?(widget['widget_type'].to_i)
        type = WIDGET_MODULE_TOKEN_BY_NAME['freshvisual']
        hsh[type] ||= FRESHVISUAL_WIDGETS.values.inject(0) { |sum, sub_type| sum + saved_widgets[sub_type].to_i }
      else
        type = widget['widget_type']
        hsh[type] ||= saved_widgets[widget['widget_type']].to_i
      end
      hsh[type] += 1 if widget['id'].nil?
      @new_wdigets[type] += 1 if widget['id'].nil?
      hsh[type] -= 1 if widget['_destroy'] == true# to handle widget deletion in case of plan downgrades
    end
  end

  def saved_widgets
    @saved_widgets ||= @item.widgets.all_active.group(:widget_type).count
  end
end
