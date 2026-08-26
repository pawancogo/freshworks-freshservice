# frozen_string_literal: true
module Itil::Search::FreshreleaseSearchHelper
  include ActionView::Helpers::TextHelper
  include FreshreleaseConfig
  include Itil::ItilHelperMethods

  def fetch_fr_tasks_count(filter)
    begin
      return 0 unless freshrelease_enabled?
      api_params = {'setting' => freshrelease_filter_api_params(filter, FRESHRELEASE_FILTER_CONSTANTS[:current_user])}
      response = make_api(:filter_issues, freshrelease_domain, api_params, {user_email: User.current.email})
      raise StandardError, 'fr filter issues api failed' unless response[:status] == 200
      response[:body]['meta']['total']
    rescue Exception => e
      Rails.logger.error "Fr filter issues api failed. Exception: - #{e.message} - #{e.backtrace.first}"
      0
    end
  end

  def process_fr_results(fr_search_api, page = 1, limit = 30, search_term = '', payload = {})
    begin
      search_query = "#{search_term}&limit=#{limit}&page=#{page}&include=owner"
      unless (@search_sort.to_s == 'relevance') or @suggest
        search_query += "&sort=#{@search_sort}&sort_type=#{@sort_direction}"
      end
      params = {placeholder: {query: search_query}, 'setting' => payload}
      response = make_api(fr_search_api, freshrelease_domain, params, {user_email: User.current.email})
      raise StandardError, 'Freshrelease search api failed' unless response[:status] == 200
      response[:body]
    rescue Exception => e
      Rails.logger.error "Freshrelease #{fr_search_api} Service Failure"
      Rails.logger.error "Freshrelease Search api exception - #{e.message} - #{e.backtrace.first}"
      raise e
    end
  end

  def fr_results_hash(user_data)
    {}.tap do |h|
      user_data.each do |u|
        h[u['id']] = u
      end
    end
  end

  def sanitize_fr_data(data, limit = 250)
    h(truncate(RailsFullSanitizer.sanitize(data), length: limit))
  end

  def format_end_date(issue_end_date)
    end_date = '--'
    return end_date if issue_end_date.nil?
    current_time_zone = ActiveSupport::TimeZone::MAPPING[current_user.time_zone]
    user_time_format = User.current ? User.current.time_format : (Account.current ? Account.current.time_format : '12h')
    t_frmt_str = (user_time_format == '12h') ? ('%I:%M%p') : ('%H:%M')
    strftime_form = date_time_format + ' ' + t_frmt_str
    issue_end_date.in_time_zone(current_time_zone).strftime(strftime_form)
  end

  # (data and time are used to show the format dates according to admin settings)
  def date_time_format
    date_format = ['', '%d %b, %Y', '%b %d, %Y', '%Y, %b %d']
    date_format[current_account.account_additional_settings_from_cache.date_format]
  end

  def add_fr_prj_meta_data(arr)
    @result_json[:current_page] = @result_set['meta']['page']
    @total_pages                = (@result_set['total_entries'].to_f / (@size)).ceil
    @result_json[:total_pages]  = @total_pages
    @search_results             = (@search_results.presence || []) + arr
  end

  # rubocop:disable Metrics/AbcSize
  def process_fr_project_results
    return if @project_results['projects'].nil? || @project_results['projects'].empty?
    @result_json[:results] << get_module_details('projects') unless @suggest
    user_hash = fr_results_hash(@project_results['users'])
    @project_results['projects'].each_with_index do |proj, ind|
      break if ind == @size
      project_json = (proj && !@suggest) ? append_fr_user_details(safe_send(:fr_project_json, proj, proj['id']), user_hash) : safe_send(:fr_project_json, proj, proj['id'])
      @result_json[:results] << project_json
    end
    @result_json[:results] << get_result_data('projects', @project_results['meta']['total'], 'project')
  end

  def process_fr_project_issues_results
    return if @project_issues_results['issues'].nil? || @project_issues_results['issues'].empty?
    @result_json[:results] << get_module_details('project_issues') unless @suggest
    user_hash = fr_results_hash(@project_issues_results['users'])
    project_data = fr_results_hash(@project_issues_results['projects'])
    @project_issues_results['issues'].each_with_index do |issue, ind|
      break if ind == @size
      p_data = project_data[issue['project_id']] if issue
      issue_json = (issue && issue['owner_id'] && !@suggest) ? append_fr_user_details_to_issue(safe_send(:fr_issue_json, issue, p_data), user_hash) : safe_send(:fr_issue_json, issue, p_data)
      @result_json[:results] << issue_json
    end
    @result_json[:results] << get_result_data('project_issues', @project_issues_results['meta']['total'], 'project_issue')
  end

  def fr_project_v2_json(skip_avatar = false)
    @result_json ||= { results: [] }
    return if @result_set['projects'].empty?
    array = @result_set['projects']
    @result_set['total_entries'] = @result_set['meta']['total']
    if @suggest
      @result_json[:results] << { heading: false }
      array.each_with_index do |project, ind|
        break if ind == @size
        project_name = sanitize_fr_data(project['name'])
        @result_json[:results] << safe_send(:project_suggest_json, project_name, fr_project_path(project['key']) ) if project
      end
    else
      user_hash = fr_results_hash(@result_set['users'])
      @result_set['projects'].each do |proj|
        @result_json[:results] << append_fr_user_details(safe_send(:fr_project_json, proj, proj['id']), user_hash)
      end
    end
    return @result_json[:results] if @size.nil?
    add_fr_prj_meta_data(array)
    @result_json[:results]
  end

  def fr_issues_v2_json(skip_avatar = false)
    @result_json ||= { results: [] }
    return if @result_set['issues'].empty?
    @result_set['total_entries'] = @result_set['meta']['total']
    fr_issues = @result_set['issues']
    user_hash = fr_results_hash(@result_set['users'])
    project_data = fr_results_hash(@result_set['projects'])
    if @suggest
      add_suggest_results_fr_issues(fr_issues, project_data)
    else
      fr_issues.each do |issue|
        p_data = project_data[issue['project_id']] if issue
        issue_json = (issue && issue['owner_id']) ? append_fr_user_details_to_issue(safe_send(:fr_issue_json, issue, p_data), user_hash) : safe_send(:fr_issue_json, issue, p_data)
        @result_json[:results] << issue_json
      end
    end
    return @result_json[:results] if @size.nil?
    add_fr_prj_meta_data(fr_issues)
    @result_json[:results]
  end

  def fr_issue_json(issue, project_data)
    end_date = format_end_date(issue['due_by'])
    description = issue['description'] || ''
    description = sanitize_fr_data(description)
    human_display_id = issue['key']
    title = sanitize_fr_data(issue['name'])
    return { result_type: 'project_issue', content: %{#{title} (#{human_display_id})}, path: fr_issue_path(project_data['key'], issue['key']) } if @suggest
    {
      id: issue['id'],
      result_type: 'project_issue',
      avatar_url: '',
      path: fr_issue_path(project_data['key'], issue['key']),
      title: title,
      status: issue['status'],
      display_id: issue['key'], # fresh release doesn't capture display_id for projects and issues.
      issue_display_id: issue['key'],
      owner: issue['owner_id'].nil? ? '-' : issue['owner_id'],
      project_title: sanitize_fr_data(project_data['name']),
      priority: issue['priority'],
      project_path: fr_project_path(project_data['key']),
      assigne: '-',
      end_date: end_date,
      status_label: t('search.project_issue.status_label'),
      priority_label: t('search.project_issue.priority_label'),
      owner_label: t('search.project_issue.owner_label'),
      end_date_label: t('search.project_issue.end_date_label'),
      project_label: t('search.project_issue.project_label'),
      assigne_label: t('search.project_issue.assigne_label'), # Owned by field for fr search results
      description: description
    }
  end

  # rubocop:disable Metrics/MethodLength
  def fr_project_json(project, id)
    human_display_id = project['key']
    title = sanitize_fr_data(project['name'])
    description = project['description'].blank? ? '' : project['description']
    description = sanitize_fr_data(description)
    prg = project['progress']
    percent_completion = (prg['done'] == 0) ? 0 : (prg['done'] * 100) / (prg['todo'] + prg['in_progress'] + prg['done'])
    current_time_zone = ActiveSupport::TimeZone::MAPPING[current_user.time_zone]
    return { result_type: 'project', content: %{#{title} (#{human_display_id})}, path: fr_project_path(project['key']) } if @suggest
    {
      id: id,
      result_type: 'project',
      avatar_url: '',
      project_path: fr_project_path(project['key']),
      title: title,
      project_info: 'search.project.fr_search_info', # Owned by field for fr search results
      project_status_label: t('search.project.project_status_label'),
      project_status: project['status'],
      status: project['status'],
      project_display_id: human_display_id,
      display_id: project['key'], # Fresh release doesn't capture display_id for projects.
      description: truncate(description, length: 250),
      owner_label: t('search.project.owner_label'),
      owner: project['owner_id'].nil? ? '-' : project['owner_id'],
      start_date_label: t('search.project.start_date_label'),
      start_date: project['start_date'].nil? ? '--' : project['start_date'].in_time_zone(current_time_zone).strftime(date_time_format),
      end_date_label: t('search.project.end_date_label'),
      end_date: project['end_date'].nil? ? '--' : project['end_date'].in_time_zone(current_time_zone).strftime(date_time_format),
      progress: {todo: project['progress']['todo'], in_progress: project['progress']['in_progress'], done: project['progress']['done']},
      percent_completion: percent_completion,
      project_progress_label: t('search.project.project_progress_label')
    }
  end
  # rubocop:enable Metrics/MethodLength
  # rubocop:enable Metrics/AbcSize

  def append_fr_user_details(proj, user_hash)
    owner = user_hash[proj[:owner]]
    return proj if owner.nil?
    proj[:owner] = owner['name']
    proj[:project_info] = t(proj[:project_info], owned_by: proj[:owner])
    proj[:avatar_url] = owner['avatar_url']
    proj.delete :user
    proj
  end

  def fr_project_path(project_key)
    fr_entity_base_url + "#{project_key}" # redirect uri to open individual fr projects
  end

  def fr_issue_path(project_key, issue_key)
    fr_project_path(project_key) + '/tasks/' + issue_key # redirect uri to open individual fr issues
  end

  def add_suggest_results_fr_issues(fr_issues, projects_data)
    @result_json[:results] << { heading: false }
    fr_issues.each_with_index do |issue, ind|
      break if ind == @size
      # This project is tracking this particular issue
      project_data = projects_data[issue['project_id']] if issue
      issue_name = sanitize_fr_data(issue['name'])
      @result_json[:results] << safe_send(:fr_issues_suggest_json, issue_name, fr_issue_path(project_data['key'], issue['key']) ) if issue
    end
  end

  def append_fr_user_details_to_issue(issue, user_hash)
    owner = user_hash[issue[:owner]]
    return issue if owner.nil?
    issue[:avatar_url] = owner['avatar_url']
    issue[:assigne] = owner['name']
    issue
  end

  def fr_issues_suggest_json(content, path)
    {
      result_type: 'project_issue',
      content: content,
      path: path
    }
  end
end
