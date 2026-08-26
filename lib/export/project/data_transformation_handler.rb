# frozen_string_literal: true
class Export::Project::DataTransformationHandler
  def initialize(entity_key, ar_query_result)
    @entity_key = entity_key
    @ar_query_result = ar_query_result
  end

  def apply_transformation
    return unless Export::Project::Constants::ENTITY_TRANSFORMATION_REQUIRED_LIST.include?(@entity_key) && @ar_query_result.present?
    safe_send("transform_#{@entity_key.to_s}_meta_data".to_sym, @ar_query_result)
  end

  private

  # rubocop:disable Metrics/AbcSize
  def transform_project_task_attachments_meta_data(ar_query_result)
    ar_query_result.columns << 'download_url' # adding custom column
    download_url_col_index = ar_query_result.columns.length - 1
    ar_query_result.columns << 'project_id'
    project_id_col_index = ar_query_result.columns.length - 1
    attach_type_col_index = ar_query_result.columns.index('attachable_type')
    ar_query_result.rows.each do |row|
      attachment = Account.current.itil_attachments.find(row.first)
      row[download_url_col_index] = attachment.attachment_url_for_api
      if row[attach_type_col_index].eql?('Project')
        row[project_id_col_index] = row[attach_type_col_index - 1]
      else
        task = Itil::ItTask.unscoped.find(row[attach_type_col_index - 1])
        row[project_id_col_index] = task.taskable_id
      end
    end
    ar_query_result.rows.sort_by { |row| [row.last] }
  end

  def transform_projects_meta_data(ar_query_result)
    ar_query_result.columns << 'status_str' # adding custom column
    status_str_col_index = ar_query_result.columns.length - 1
    ar_query_result.columns << 'priority_str' # adding custom column
    priority_str_col_index = ar_query_result.columns.length - 1
    ar_query_result.columns << 'key' # adding custom column
    key_col_index = ar_query_result.columns.length - 1
    status_col_index = ar_query_result.columns.index('status')
    priority_col_index = ar_query_result.columns.index('priority')
    disp_id_col_index = ar_query_result.columns.index('display_id')
    ar_query_result.rows.each do |row|
      row[status_str_col_index] = Export::Project::Constants::PROJECT_STATUS_BY_KEY[row[status_col_index]]
      row[priority_str_col_index] = Export::Project::Constants::PROJECT_PRIORITY_BY_KEY[row[priority_col_index]]
      row[key_col_index] = "PRJ-#{row[disp_id_col_index]}"
    end
  end

  def transform_tasks_and_time_watchers(ar_query_result)
    ar_query_result.columns << 'project_id' # adding custom column
    project_id_col_index = ar_query_result.columns.length - 1
    ar_query_result.rows.each do |row|
      task = Itil::ItTask.unscoped.find(row.second)
      row[project_id_col_index] = task.taskable_id
    end
    ar_query_result.rows.sort_by { |row| [row.second, row.last] }
  end

  alias_method :transform_project_task_comments_meta_data,  :transform_tasks_and_time_watchers
  alias_method :transform_project_task_time_watchers_meta_data,  :transform_tasks_and_time_watchers

  def transform_account_users_meta_data(ar_query_result)
    ar_query_result.columns << 'abilities' # adding custom column
    abilities_col_index = ar_query_result.columns.length - 1
    ar_query_result.rows.each do |row|
      user = Account.current.all_users.find(row.first)
      row[abilities_col_index] = (user.abilities & Export::Project::Constants::NEW_GEN_PROJECT_ABILITIES).join(',')
    end
  end

  def transform_project_tasks_meta_data(ar_query_result)
    ar_query_result.columns << 'status_str' # adding custom column
    status_str_col_index = ar_query_result.columns.length - 1
    ar_query_result.columns << 'fr_type'
    fr_type_col_index = ar_query_result.columns.length - 1
    ar_query_result.columns << 'key' # adding custom column
    key_col_index = ar_query_result.columns.length - 1
    status_col_index = ar_query_result.columns.index('status')
    disp_id_col_index = ar_query_result.columns.index('display_id')
    parent_id_col_index = ar_query_result.columns.index('parent_id')
    root_id_col_index = ar_query_result.columns.index('root_id')
    due_date_col_index = ar_query_result.columns.index('due_date')
    start_date_col_index = ar_query_result.columns.index('start_date')
    ar_query_result.rows.each do |row|
      row[status_str_col_index] = Export::Project::Constants::TASK_STATUS_BY_KEY[row[status_col_index]]
      start_date = row[start_date_col_index]
      due_date = row[due_date_col_index]
      row[due_date_col_index] = nil if start_date > due_date
      row[key_col_index] = "TSK-#{row[disp_id_col_index]}"
      row[fr_type_col_index] = resolve_fr_task_type(row.first, row[parent_id_col_index], row[root_id_col_index])
    end
  end

  def transform_project_members_meta_data(ar_query_result)
    ar_query_result.columns << 'abilities' # adding custom column
    abilities_col_index = ar_query_result.columns.length - 1
    user_id_col_index = ar_query_result.columns.index('user_id')
    ar_query_result.rows.each do |row|
      user = Account.current.all_users.find(row[user_id_col_index])
      row[abilities_col_index] = (user.abilities & Export::Project::Constants::NEW_GEN_PROJECT_ABILITIES).join(',')
    end
  end

  def resolve_fr_task_type(task_id, parent_id, root_id)
    @hierarchy_level ||= {} # used for memoization
    is_root_task = root_id.blank? && parent_id.blank?
    is_second_level_subtask = !is_root_task && root_id != parent_id
    return 'Subtask' if is_second_level_subtask
    @hierarchy_level[task_id] ||= Itil::ItTask.unscoped.where(root_id: task_id, account_id: Account.current.id).select(:parent_id).distinct.count
    if is_root_task
      return (@hierarchy_level[task_id].to_i > 1) ? 'Tasklist' : 'Task'
    end
    # below applicable for 1st level tasks only
    has_child = @hierarchy_level[task_id].to_i > 0
    has_its_root_got_more_than_one_child = (@hierarchy_level[root_id] ||= Itil::ItTask.unscoped.where(root_id: root_id, account_id: Account.current.id).select(:parent_id).distinct.count) > 1 unless has_child
    is_task = has_child || has_its_root_got_more_than_one_child
    return is_task ? 'Task' : 'Subtask'
  end
  # rubocop:enable Metrics/AbcSize
end
