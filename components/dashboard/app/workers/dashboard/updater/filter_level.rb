# frozen_string_literal: true

class Dashboard::Updater::FilterLevel < BaseWorker
  sidekiq_options queue: :dashboard_updater

  def perform(args)
    @args = args.deep_symbolize_keys!
    @account = Account.current
    User.current ||= @account.users.find_by(id: @args[:current_user_id]) if @args[:current_user_id]
    if @args[:group_deleted].present?
      @account.user_accesses.where(group_id: @args[:group_deleted], accessible_type: 'Dashboard::Board').update_all(group_id: nil, visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me])
    elsif @args[:agent_deleted].present?
      @account.handle_agent_dashboards(@args[:agent_deleted])
    elsif @args[:agent_removed].present?
      handle_group_dashboard_ownership(@args[:agent_removed], @args[:group_id])
    else
      scoper.find_each(batch_size: 100) do |widget|
        widget.active = false
        widget.save!
      end
    end
  rescue => e
    NewRelic::Agent.notice_error(e, { args: @args })
    raise e
  end

  private

  def scoper
    if access_changes.is_a?(Hash)
      access_changes_caller
    elsif @args[:group].present?
      group_deletion_or_auto_assignment_disabled
    elsif @args[:category].present?
      category_field_deleted
    elsif @args[:workspace_id].present?
      ws_widgets_deleted
    else
      filter_deleted
    end
  end

  def access_changes_caller
    if access_changes[:restricted_to_user_id].present?
      restricted_to_user
    elsif access_changes[:restricted_to_group_id].present?
      restricted_to_group
    elsif access_changes[:removed_from_group_id].present?
      user_removed_from_group
    elsif access_changes[:db_itil_downgraded].present?
      account_downgrade_itil
    elsif access_changes[:db_quest_restricted].present?
      disable_quest_widget
    elsif access_changes[:db_round_robin_disabled].present?
      disable_rr_widget
    end
  end

  def group_deletion_or_auto_assignment_disabled
    # readonly was failing for JSON extract
    filter_ids = @account.user_accesses.where(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
        accessible_type: 'Wf::Filter', group_id: @args[:group] ).pluck(:accessible_id)
    @args[:deleted] ? group_deleted(filter_ids) : auto_assignment_disabled(filter_ids)
  end

  def group_deleted(filter_ids)
     active_widgets.where("(JSON_EXTRACT(`config_data`, '$.group') = ? AND dashboard_widgets.module_type = ?) OR dashboard_widgets.filter_id in (?)", @args[:group].to_s, @args[:module_type], filter_ids )
  end

  def auto_assignment_disabled(filter_ids)
    active_widgets.where("((JSON_EXTRACT(`config_data`, '$.group') = ? AND dashboard_widgets.module_type = ?) OR dashboard_widgets.filter_id in (?)) AND widget_type = (?)", @args[:group].to_s, @args[:module_type], filter_ids, Dashboard::Constants::WIDGET_MODULE_TOKEN_BY_NAME["agent_availability"] )
  end

  def category_field_deleted
    # readonly was failing for JSON extract
    active_widgets.where("JSON_UNQUOTE(JSON_EXTRACT(`config_data`, '$.category')) in (?) AND dashboard_widgets.module_type = ?", @args[:category], @args[:module_type] )
  end

  def ws_widgets_deleted
    active_widgets.where("JSON_UNQUOTE(JSON_EXTRACT(`config_data`, '$.workspace_id')) in (?) AND dashboard_widgets.module_type = ?", @args[:workspace_id], @args[:module_type] )
  end

  def restricted_to_user
    active_widgets.joins(:dashboard)
                  .where('dashboard_widgets.filter_id = ? AND dashboard_widgets.module_type = ?
                  AND dashboards.user_id != ? AND dashboards.is_shared = false', @args[:filter_id], @args[:module_type], access_changes[:restricted_to_user_id])
                  .readonly(false)
  end

  def restricted_to_group
    agent_ids = @account.agent_groups.where(group_id: access_changes[:restricted_to_group_id]).pluck(:user_id)
    agent_ids = 0 if agent_ids.empty?
    active_widgets.joins(:dashboard)
                  .where('dashboard_widgets.filter_id = ? AND dashboard_widgets.module_type = ?
                  AND dashboards.user_id not in (?) AND dashboards.is_shared = false', @args[:filter_id], @args[:module_type] , agent_ids)
                  .readonly(false)
  end

  def user_removed_from_group
    filter_ids = @account.user_accesses
                         .where(visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents],
                                accessible_type: 'Wf::Filter', group_id: access_changes[:removed_from_group_id] )
                         .pluck(:accessible_id)
    active_widgets.joins(:dashboard)
                  .where('dashboard_widgets.filter_id in (?) AND dashboards.user_id = ? AND dashboards.is_shared = false', filter_ids, access_changes[:agent_id]).readonly(false)
  end

  def filter_deleted
    active_widgets.where('dashboard_widgets.filter_id = ? AND dashboard_widgets.module_type = ?', @args[:filter_id], @args[:module_type] )
  end

  def disable_quest_widget
    active_widgets.where('dashboard_widgets.widget_type in (?) ', access_changes[:widget_type]).readonly(false)
  end

  def disable_rr_widget
    active_widgets.where('dashboard_widgets.widget_type in (?) ', access_changes[:widget_type]).readonly(false)
  end

  def handle_group_dashboard_ownership(user_id, group_id)
    system_user_id = @account.system_user_from_cache.id
    @account.dashboards.joins(:accessible).where("dashboards.user_id = ? AND admin_user_accesses.visibility = ? AND admin_user_accesses.group_id = ?", user_id, Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:group_agents], group_id).each do |dashboard|
      dashboard.user_id = system_user_id
      dashboard.save!
      dashboard.accessible.update(user_id: system_user_id)
    end
  end

  def access_changes
    @args[:access_changes]
  end

  def account_downgrade_itil
    module_type = Dashboard::Constants::MODULE_NAME_VS_TYPE.slice(:change, :problem, :release).values
    active_widgets.where('dashboard_widgets.module_type in (?) ', module_type).readonly(false)
  end

  def active_widgets
    @account.dashboard_widgets.all_active
  end
end
