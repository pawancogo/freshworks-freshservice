# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Workspace::TaskDataMigration < Workspace::DataMigration
  # rubocop:enable Style/ClassAndModuleChildren, Cop/CopDisableFinder

  private

  def scoper
    Account.current.itil_tasks.permissible(User.current)
  end

  def query_conditions
    @where_conditions ||= begin
                            @index_filter = Account.current.task_custom_filters.new(Task::Filters::CustomTaskFilter::MODEL_NAME).deserialize_from_params({data_hash: migration_params[:filter]})
                            sql_conditions = @index_filter.sql_conditions
                            add_triggered_date_condition(sql_conditions)
                            sql_conditions
                          end
  end

  def add_triggered_date_condition(sql_conditions)
    sql_conditions.first.concat('and itil_tasks.updated_at <= ? and deleted = ?')
    sql_conditions.push(Time.zone.parse(migration_params[:triggered_at]), false)
  end

  def joins
    @index_filter.get_joins(query_conditions)
  end

  def move_entity(task, attributes, callback = true)
    before_human_id = nil
    ActiveRecord::Base.transaction do
      before_human_id = task.human_display_id
      task.migrate(attributes, callback)
      Rails.logger.info "[WS_Mig]:: task update params a: #{Account.current.id}, #{task.id}, #{attributes.to_json}"
    end
    transaction_callbacks(task) unless callback
    [before_human_id, I18n.t('tools_migration.status.success'), '']
  end

  def transaction_callbacks(task)
    begin
      task.final_transaction_callback
    rescue => e
      Rails.logger.error "[WS_Mig]:: a: #{Account.current.id}, tkt: #{task.display_id} Is not successful with post transaction callbacks , Trace: #{e.backtrace.join("\n")} "
    end
  end

  def prepare_for_move(task)
    errors = []
    attributes = {workspace_id: target_workspace.display_id}
    target_group = nil
    if task.group_id.present?
      target_group = find_matching_group(task, errors)
      attributes[:group_id] = target_group.id if target_group.present?
    end
    if task.owner.present? && !task.owner.deactivated_user?
      owner_id = get_agent_id(task, target_group, errors)
      attributes[:owner_id] = owner_id if owner_id.present?
    end
    [attributes, errors]
  end

  def get_agent_id(task, target_group, errors)
    is_task_completed = task.status.eql?(Task::Status::COMPLETED.to_i)
    unless is_task_completed || task.owner.workspace_ids.include?(target_workspace.display_id)
      errors << I18n.t('tools_migration.agent_not_exist.workspace', agent_name: task.owner.name, workspace: target_workspace.name)
      return
    end
    if !is_task_completed && target_group.present? && !agent_group_member?(task.owner.id, target_group.id)
      errors << I18n.t('tools_migration.agent_not_exist.member_of', agent_name: task.owner.name, group_name: target_group.name, workspace: target_workspace.name)
      return
    end
    task.owner.id
  end

  def csv_headers
    [I18n.t('export_data.fields.task_id'), I18n.t('tools_migration.headers.status'), I18n.t('tools_migration.headers.reason_for_failure')]
  end
end
