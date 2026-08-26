# frozen_string_literal: true

module Workload::ConfigHelper
  include PlanningFieldsHelperMethods
  include Workload::ClearAgentsCacheHelper

  private

  def seed_wlm_data
    return unless wlm_enabled?
    enable_planning_fields
    populate_default_work_schedule_to_users unless account.features_included?(:work_schedule)
    clear_agent_groups_from_cache
    migrate_historical_data
  end

  def populate_default_work_schedule_to_users
    # TO-DO: following lines need to cleaned after GA of workschedule feature as seeding is handled in app/models/features/work_schedule_feature.rb (FS-273767)
    account.all_users.technicians.update_all_in_batches({ work_schedule_id: account.default_work_schedule.id }, { work_schedule_id: nil })
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:agents, account.id))
    requester_pm_user_ids = BaseRedis.smembers(Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: account.id })
    account.all_users.update_all_in_batches({ work_schedule_id: account.default_work_schedule.id }, { id: requester_pm_user_ids, work_schedule_id: nil }) if requester_pm_user_ids.present?
  end

  def wlm_enabled?
    previous_changes.key?(:config) && !previous_changes[:config][0][:enabled] && config[:enabled]
  end

  def workload_enabled?
    workload_previously_toggled? && config[:enabled] == true
  end

  def workload_disabled?
    workload_previously_toggled? && config[:enabled] == false
  end

  def workload_previously_toggled?
    previous_changes.key?(:config) && previous_changes[:config][0]&.key?(:enabled) && previous_changes[:config][0][:enabled] != previous_changes[:config][1][:enabled]
  end

  def workload_toggled?
    changes.key?(:config) && changes[:config][0]&.key?(:enabled) && changes[:config][0][:enabled] != changes[:config][1][:enabled]
  end

  def workload_turned_off?
    config_type_workload? && workload_toggled? && config[:enabled] == false
  end

  def disable_planning_fields
    update_planning_fields_state(false)
  end

  def enable_planning_fields
    update_planning_fields_state(true)
  end

  def set_last_turn_off_date
    config[:last_turn_off_date] = Time.zone.now
  end

  def delete_workflow_mappings
    return true unless RequestStore.store[:delete_wlm_workflows]
    deleted_wflow_mappings = config[:workload_settings]&.delete(:workflow_mappings)
    Rails.logger.info "Deleting workflow mappings: #{deleted_wflow_mappings}"
  end

  def disable_wlm
    return unless workload_disabled?
    disable_planning_fields
    delete_workflows if RequestStore.store[:delete_wlm_workflows]
    # needs to be handled after feature enablement
  end

  def migrate_historical_data
    migrate_changes_and_releases
    migrate_fr_project_tasks if account.new_gen_pm_enabled?
  end

  def migrate_changes_and_releases
    # from_date = Time.zone.today.prev_month.beginning_of_month - 1.day
    # count = 0
    # %w[Change Release].each do |mod|
    #   entities = "Itil::#{mod}".constantize.where.not(owner_id: nil).where('planned_start_date >= ? OR planned_end_date >= ?', from_date, from_date)
    #   entities = entities.where('updated_at >= ?', config[:last_turn_off_date]) if config[:last_turn_off_date].present?
    #   count += entities.count
    # end
    # if count < 100
    #   Workload::MigrateHistoricalDataWorker.new.perform
    # else
    #   SidekiqWorker.enqueue(Workload::MigrateHistoricalDataWorker)
    # end
    SidekiqWorker.enqueue(Workload::MigrateHistoricalDataWorker, { last_turn_off_date: config[:last_turn_off_date]&.to_s })
  end

  def migrate_fr_project_tasks
    SidekiqWorker.enqueue(Workload::NotifyFrMigrationWorker, {})
  end

  def delete_workflows
    workflow_ids = previous_changes[:config][0].fetch(:workload_settings, {})&.fetch(:workflow_mappings, {})&.values
    SidekiqWorker.enqueue(Workload::DeleteDefaultWorkflowsWorker, { workflow_ids: workflow_ids }) if workflow_ids.present?
    RequestStore.store[:delete_wlm_workflows] = false
  end
end
