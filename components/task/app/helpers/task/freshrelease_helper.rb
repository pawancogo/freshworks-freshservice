# frozen_string_literal: true
module Task
  module FreshreleaseHelper
    include FreshreleaseConfig
    include Itil::ItilHelperMethods

    SUPPORTED_FILTER_KEYS = %i(owner_id taskable_type created_at due_date)
    ES_FR_SUPPORTED_KEYS = %i(owner_id created_at due_date)
    DEFAULT_SORT_COLUMN = 'created_at'
    FS_FR_SORT_COLUMN_KEYS = [%w(created_at created_at), %w(due_date due_by)]
    DEFAULT_SORT_BY = 'desc'
    DEFAULT_PER_PAGE_SIZE = 100
    UNASSIGNED_VALUE_IN_FR = -999
    UNASSIGNED_VALUE_IN_FS = -1
    MY_TASK_VALUE = '0'
    FS_FR_SORT_MAPPING = Hash[FS_FR_SORT_COLUMN_KEYS.map { |i| [i[0], i[1]] }]
    FR_FS_TASK_TRANSFORM_KEYS_HASH = {id: :id, key: :human_display_id, title: :title, due_by: :due_date, created_at: :created_at, status: :status, fs_owner_id: :owner_id, status_category: :status_name, description: :description, priority: :priority, start_date: :planned_start_date, effort: :planned_effort }

    def load_freshrelease_project_tasks(conditions, params, only_count = false)
      final_resp = { with_due_date: [], without_due_date: []}
      new_query_resp = construct_query_hash(conditions, params)
      freshrelease_project_tasks, final_resp[:count] = filter_freshrelease_tasks((params[:page] * params[:per_page]), new_query_resp, only_count)
      return final_resp if only_count
      assigned_agent_ids = freshrelease_project_tasks.flatten.map { |x| x['fs_owner_id'] }.uniq
      @user_details_hash = params[:selected_columns].include?(:assigned_to) ? load_owner_details(assigned_agent_ids) : {}
      transform_freshrelease_tasks(freshrelease_project_tasks.flatten, final_resp)
      final_resp
    end

    def fetch_freshrelease_task(issue_id)
      begin
        issue_params = { placeholder: { issueId: issue_id, projectId: issue_id.split('-').first } }
        issue_response = make_api(:fetch_issue, freshrelease_domain, issue_params, { user_email: User.current.email } )
        handle_freshrelease_error(issue_response)
        @user_details_hash = load_owner_details([issue_response[:body].dig('issue', 'fs_owner_id')])
        { task: transform_to_fs_format(issue_response[:body]['issue']) }
      rescue Exception => e
        Rails.logger.error "Freshrelease Task issues api failed. Exception: - #{e.message} - #{e.backtrace.first}"
        raise e
      end
    end

    def handle_freshrelease_error(issue_response)
      error_details = issue_response[:error] ? issue_response[:error].inspect : ''

      case issue_response[:status]
      when 200
        return
      when 404
        Rails.logger.warn 'Freshrelease API: Record not found'
        raise ActiveRecord::RecordNotFound, 'Record not found'
      else
        # Handle other errors
        raise StandardError, "Freshrelease API Failed - StatusCode: #{issue_response[:status]}, Error: #{error_details}"
      end
    end

    def filter_freshrelease_tasks(total_tasks_to_be_loaded, query_conditions, only_count = false)
      fr_tasks = []
      total_count = 0
      (0..(total_tasks_to_be_loaded / DEFAULT_PER_PAGE_SIZE)).each do |page_index|
        response = make_api(:filter_issues, freshrelease_domain, filter_query_params(page_index, total_tasks_to_be_loaded, query_conditions), { user_email: User.current.email })
        total_count = response[:body]['meta']['total']
        fr_tasks << response[:body]['issues']
        return fr_tasks, total_count if only_count
      end
      return fr_tasks.flatten, total_count
    end

    def filter_query_params(page_index, total_tasks_to_be_loaded, query_hash)
      project_params = { setting: query_hash }
      project_params[:setting][:per_page] = ( page_index.eql?(total_tasks_to_be_loaded / DEFAULT_PER_PAGE_SIZE) ? (total_tasks_to_be_loaded % DEFAULT_PER_PAGE_SIZE) : DEFAULT_PER_PAGE_SIZE)
      project_params[:setting][:offset] = page_index * DEFAULT_PER_PAGE_SIZE
      project_params.deep_stringify_keys!
    end

    def transform_freshrelease_tasks(freshrelease_tasks, final_tsk_resp)
      freshrelease_tasks.each do |fr_task|
        transformed_response = transform_to_fs_format(fr_task)
        transformed_response[:due_date] ? (final_tsk_resp[:with_due_date] << transformed_response) : (final_tsk_resp[:without_due_date] << transformed_response)
      end
      final_tsk_resp
    end

    def transform_to_fs_format(fr_task)
      fr_task.deep_symbolize_keys!.slice!(:id, :key, :title, :due_by, :created_at, :status, :status_category, :fs_owner_id, :description, :priority, :start_date, :effort )
      new_tsk_hsh = fr_task.transform_keys { |k| FR_FS_TASK_TRANSFORM_KEYS_HASH[k] }
      new_tsk_hsh[:taskable_human_display_id] = new_tsk_hsh[:human_display_id].split('-').first
      [:due_date, :created_at, :planned_start_date].each do |date_fld|
        new_tsk_hsh[date_fld] = new_tsk_hsh[date_fld] && Time.zone.parse(new_tsk_hsh[date_fld])
      end
      new_tsk_hsh[:planned_end_date] = new_tsk_hsh[:due_date]
      new_tsk_hsh[:agent] = @user_details_hash[new_tsk_hsh[:owner_id]] || {}
      new_tsk_hsh[:search_fr_id] = "FR-#{new_tsk_hsh[:id]}" if Account.current.itsm_task_search?
      new_tsk_hsh[:id] = new_tsk_hsh[:human_display_id]
      new_tsk_hsh.merge!( { project_task: true, is_editable: false } ) # Editing New gen project tasks from task list view not supported.
      new_tsk_hsh
    end

    def load_freshrelease_tasks?(conditions)
      User.current.pm_access? && (Account.current.features_included?(:freshrelease) || Account.current.features_included?(:fr_project)) && Account.current.fr_app.present? && valid_freshrelease_filters?(conditions)
    end

    def load_freshrelease_project_ids
      total_pages = 1
      page = 1
      project_ids = []
      while page <= total_pages
        project_params = { setting: {per_page: DEFAULT_PER_PAGE_SIZE, offset: (page - 1) * DEFAULT_PER_PAGE_SIZE} }.deep_stringify_keys!
        response = make_api(:fetch_projects, freshrelease_domain, project_params , { user_email: User.current.email })
        break unless response[:body] && response[:body]['projects']
        project_ids.concat(response[:body]['projects'].map { |x| x['id'] })
        total_pages = response[:body].dig('meta', 'total_pages') || 1
        page += 1
      end
      project_ids
    end

    def valid_freshrelease_filters?(conditions)
      remove_workspace_conditions(conditions)
      only_valid_keys = (conditions.keys - SUPPORTED_FILTER_KEYS).blank?
      conditions[:taskable_type].first.include?('Freshrelease::Projects') && (only_valid_keys || my_completed_task_filter?(conditions))
    end

    def remove_workspace_conditions(conditions)
      Task::FilterConstants::TASK_FILTERING_WORKSPACE_FIELDS.each do |workspace_fld|
        conditions.delete(workspace_fld) if conditions[workspace_fld]&.eql?([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]) || Workspace.single_workspace_mode
      end
    end

    def my_completed_task_filter?(conditions)
      conditions[:owner_id].eql?([User.current.id.to_s]) && conditions[:status].eql?([Itil::ItTask::STATUS_KEYS_BY_TOKEN[:completed].to_s])
    end

    def construct_query_hash(fr_conditions, options)
      conditions = []
      options[:order_by] = FS_FR_SORT_MAPPING[options[:order_by]] || DEFAULT_SORT_COLUMN
      options[:order_type] ||= DEFAULT_SORT_BY
      query_hsh = { query_hash: {}, sort: options[:order_by] , sort_type: options[:order_type]}
      fr_conditions.each do |fld, value|
        value.flatten!
        case fld
        when :owner_id
          add_owner_conditions(conditions, value)
        when :due_date
          add_due_date_conditions(conditions, value.first)
        when :created_at
          add_created_at_conditions(conditions, value.first)
        when :status
          # filtering freshrelease tasks by status field not supported
          conditions << { condition: 'resolved', operator: 'is', value: '1' }
        when :id
          conditions << { condition: 'id', operator: 'is_in', value: value.join(',') } if Account.current.itsm_task_search?
        end
      end
      conditions.each_with_index do |query, index|
        query_hsh[:query_hash][index.to_s] = query
      end
      query_hsh
    end

    def load_owner_details(values)
      return {} unless values.any?
      {}.tap { |hsh| Account.current.all_agents_from_cache.collect { |agt| hsh[agt.user_id] = { id: agt.user_id, name: agt.name } } }
    end

    def add_owner_conditions(conditions, value)
      if value.first.include?(UNASSIGNED_VALUE_IN_FS.to_s)
        fr_user_ids = value.first.split(',')
        fr_user_ids.delete(UNASSIGNED_VALUE_IN_FS.to_s)
        fr_user_params = { query_hash: [{ condition: 'fs_user_id', operator: 'is_in', value: fr_user_ids.join(',') }]}
        fr_user_ids = Integrations::Freshrelease::Client.new.filter_users(fr_user_params).dig(:users).map { |user| user[:id] } if fr_user_ids.present?
        fr_user_ids << UNASSIGNED_VALUE_IN_FR
        conditions << { condition: 'owner_id', operator: 'is_in', value: fr_user_ids.join(',') }
      else
        conditions << { condition: 'owner.fs_user_id', operator: 'is_in', value: value.join(',') }
      end
    end

    def add_due_date_conditions(conditions, value)
      query = date_range_selected?(value) ? date_range_fld_value(value) : due_date_query(value)
      conditions << { condition: 'due_by', operator: query.first.to_s, value: query.last }
      conditions << { condition: 'resolved', operator: 'is', value: '0' }
    end

    def add_created_at_conditions(conditions, value)
      query = date_range_selected?(value) ? date_range_fld_value(value) : get_created_at_query(value)
      conditions << { condition: 'created_at', operator: query.first.to_s, value: query.last }
    end

    def due_date_query(value)
      due_by_mapping_hash = { Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:all_due] => [:is_before, Time.zone.now.to_fs(:db)],
          Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_today] => [:is_in_the_range, [Time.zone.now.beginning_of_day.to_fs(:db), Time.zone.now.end_of_day.to_fs(:db)].join(',') ],
          Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_tomo] => [:is_in_the_range, [Time.zone.now.tomorrow.beginning_of_day.to_fs(:db), Time.zone.now.tomorrow.end_of_day.to_fs(:db)].join(',') ],
          Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_next_eight] => [:is_in_the_range, [Time.zone.now.to_fs(:db), (Time.zone.now + 8.hours).to_fs(:db)].join(',') ],
          Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:upcoming] => [:is_after, (Time.zone.now).to_fs(:db)]
        }
      due_by_mapping_hash[value.to_i]
    end

    def get_created_at_query(value)
      created_at_mapping_hash = {
        'six_months' => [ Time.zone.now.ago(6.months).to_fs(:db), Time.zone.now.to_fs(:db)],
        'month' => [ Time.zone.now.beginning_of_month.to_fs(:db),  Time.zone.now.end_of_month.to_fs(:db) ],
        'week' => [ Time.zone.now.beginning_of_week.to_fs(:db) ,  Time.zone.now.end_of_week.to_fs(:db) ],
        'today' => [ Time.zone.now.beginning_of_day.to_fs(:db),  Time.zone.now.end_of_day.to_fs(:db) ],
        'yesterday' => [ Time.zone.now.yesterday.beginning_of_day.to_fs(:db), Time.zone.now.yesterday.end_of_day.to_fs(:db)],
        '240' => [ Time.zone.now.ago(value.to_i.minutes).to_fs(:db), Time.zone.now.to_fs(:db)],
        '60' => [ Time.zone.now.ago(value.to_i.minutes).to_fs(:db), Time.zone.now.to_fs(:db)],
        '1440' => [ Time.zone.now.ago(value.to_i.minutes).to_fs(:db), Time.zone.now.to_fs(:db)]
      }
      return [:is_in_the_range, [created_at_mapping_hash[value].join(',')]]
    end

    def date_range_selected?(value)
      value.include?('-')
    end

    def date_range_fld_value(value)
      start_range, end_range = value.split('-')
      [:is_in_the_range, [Time.zone.parse(start_range).to_fs(:db), Time.zone.parse(end_range).end_of_day.to_fs(:db)].join(',')]
    end
  end
end
