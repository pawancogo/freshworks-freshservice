# frozen_string_literal: true

class Itil::WorkflowLogsController < ApiApplicationController
  include PersonalisedColumnsViewConcern
  include Workflow::TransactionalViewConstants
  include Va::TimerNode

  before_action :sanitize_params, only: :filtered_index
  before_action :validate_params, only: :filtered_index
  before_action :validate_permission_based_params, only: :filtered_index
  skip_before_action :load_object, only: :sort_data
  before_action :load_personalised_columns, only: [:filtered_index, :sort_data]

  def filtered_index
    begin
      index = 0
      fetch_all_fields.sort_by! { |ele|  [ele[:position] ? 0 : (index += 1), ele[:position]] } if params[:list_headers]
      @response_data = { data: fetch_data_for_table_view, cname: cname, sort_info: sort_info, cursor: @next_cursor, count: @count, curr_count: @curr_count }
      @response_data[:headers] = Itil::WfLogBlueprint.render_as_hash(@header_fields, view: :wf_logs_view) if params[:list_headers]
      @response_data[:updated_at] = @personalised_columns_view.updated_at.to_i if @personalised_columns_view
      render '/response'
    rescue => e
      Rails.logger.error("Error while getting table info #{e.inspect}")
      @response_data = {status: 'failure'}
      render '/response', status: 400
    end
  end

  def sort_data
    data = @personalised_columns_view&.data_set
    if data.present? && data['columns']['ts'].present?
      order = data['sort'].present? ? data['sort']['order'] : 'desc'
      position = data['columns'].keys.find_index { |key, _| key if key == 'ts' }
      @response_data = [[position, order]]
    elsif data && data['columns']['ts'].nil?
      pos = data['columns'].size
      @response_data = [[pos, 'desc']]
    else
      @response_data = [[0, 'desc']]
    end
    render '/response'
  end

  def requires_feature(feature_name)
    render_request_error(:require_feature, 403, feature: feature_name) unless current_account.workflow_feature_enabled?
  end

  private

  def cname
    'wf_log'
  end

  def feature_name
    'workflow'
  end

  def sort_info
    @personalised_columns_view && @personalised_columns_view.data_set['sort'] || {'order' => 'desc'}
  end

  def exec_log_response
    request_id = SecureRandom.uuid
    Rails.logger.info("Requesting to Haystack Flash Service Request ID:: #{request_id}")
    headers = { 'Content-Type' => 'application/json', 'X-Auth-Token' => HaystackConfig.auth_token, 'X-Request-Id' => request_id }
    client = ServiceHelpers::ServiceClient.new(headers, query_params.to_json, 'post', HaystackConfig.end_point, :workflow_logs)
    response = client.make_request
    data = JSON.load(response)
    @curr_count = data['results'].length
    @count = data['total']
    @next_cursor = data['cursor']
    data['results']
  end

  def query_params
    query_hash = { account_id: Account.current.id, workspace_id: Workspace.current.display_id }
    requested_source_type = params[:source_type]

    # Add other filters from params (except source_type, handled separately)
    params.each do |key, value|
      next if key.to_s == 'source_type'
      query_hash[key] = value if FILTER_PARAMS_LIST.include?(key) && value.present?
    end

    query_params = fresh_query(query_hash, 'AND')

    query_params += " AND '#{escape_query_value(params[:search_term])}'" if params[:search_term].present?
    # Add source_type filter based on permissions
    # If user explicitly requested a source_type and it's valid, use that
    # Otherwise, add automatic filter based on permissions
    if requested_source_type.present?
      query_params += " AND source_type:'#{requested_source_type}'"
    else
      source_type_filter = build_source_type_filter
      query_params += " AND #{source_type_filter}" if source_type_filter.present?
    end

    search_params = {freshquery: query_params, start_time: params[:start_time], end_time: params[:end_time], per_page: 30,
                     sort_direction: sort_info['order']}
    search_params[:cursor] = params[:cursor] unless params[:cursor].nil?
    return search_params
  end

  def fresh_query(hash, operator)
    query_str = []
    hash.each { |k, v| query_str << "#{k}:'#{escape_query_value(v)}'" }
    query_str.join(" #{operator} ")
  end

  def escape_query_value(value)
    value.to_s.gsub("'") { "\\'" }
  end

  def fetch_all_fields
    @selected_columns = @personalised_columns_view ? @personalised_columns_view.data_set['columns'].symbolize_keys! : {}
    @header_fields = TABLE_VIEW_COLUMNS.map { |c| c.select { |key, _| WF_LOG_LIST_FIELDS.include?key } }
    fetch_position_and_selected if @personalised_columns_view
    @header_fields
  end

  def fetch_data_for_table_view
    @selected_columns ||= @personalised_columns_view.data_set['columns'].symbolize_keys! if @personalised_columns_view
    log_response = exec_log_response.map! do |h|
      selected = h.select { |k, _| k.to_sym.in?DEFAULT_VIEW_COLUMNS }
      if Account.current.er_subflows? && h['subflow'].present?
        selected['subflow'] = h['subflow']
        selected['subflow_id'] = h['subflow_id']
        selected['subflow_title'] = h['subflow_title']
      end
      if Account.current.er_wf_loop_node? && h['loop_block'].present?
        selected['loop_block'] = h['loop_block']
        selected['loop_block_id'] = h['loop_block_id']
        selected['loop_block_title'] = h['loop_block_title']
      end
      selected
    end

    log_response.each do |data|
      data['message'] = append_time_to_central(data['message']) if data.dig('node_type') == 'timer' && data['status'] == 'success'
      data['ts'] = Time.parse(data['ts']).in_time_zone(current_user.time_zone) if data && data['ts'].present?
    end
  end

  def fetch_position_and_selected
    @header_fields.map! do |column|
      position = @selected_columns[column[:name]] || ((column[:name] == :ts) ? 9 : nil)
      column[:position] = position
      column[:selected] = (column[:fixed] || !!position)
      column[:frozen] = frozen?(column[:name])
      column
    end
  end

  def validate_params
    render_request_error(:term_length_error, 400, feature: feature_name) if params[:search_term] && params[:search_term].size > 70
    start_time = Time.zone.parse(params[:start_time]).utc + 1.days
    end_time = Time.zone.parse(params[:end_time]).utc - 1.days
    start_time_month_ago = Time.zone.now.beginning_of_day.utc - 31.days
    # Handling day light saving with difference of 1 hour
    if ((start_time < start_time_month_ago) && ((start_time_month_ago.to_time - start_time.to_time) / 1.hour) > 1) ||
        ((end_time > Time.zone.now.end_of_day.utc) && ((end_time.to_time - Time.zone.now.end_of_day.utc.to_time) / 1.hour > 1))
      render_request_error(:invalid_date_error, 400, feature: feature_name)
    end
    if (params[:status].present? && !params[:status].in?(LOG_STATUS_LIST)) ||
        (params[:source_type].present? && !params[:source_type].in?(Workflow::TransactionalViewConstants.source_type_list))
      render_request_error(:invalid_param_error, 400, feature: feature_name)
    end
  end

  def sanitize_params
    params[:start_time] = Time.zone.parse(params[:start_time]).beginning_of_day.utc.strftime(DATE_FORMAT) if params[:start_time].present?
    params[:end_time] = Time.zone.parse(params[:end_time]).end_of_day.utc.strftime(DATE_FORMAT)  if params[:end_time].present?
    params[:ref_wf_title] = RailsFullSanitizer.sanitize(params[:ref_wf_title].to_s)
    params[:ref_wf_type] = RailsFullSanitizer.sanitize(params[:ref_wf_type].to_s)
  end

  def load_personalised_columns
    @personalised_columns_view = current_user.safe_send("#{cname}_personalised_columns_view")
  end

  def admin_module
    true
  end

  def validate_permission_based_params
    # User must have at least one permission
    render_request_error(:access_denied, 403) and return unless alert_permission? || dispatch_permission?

    # If user has both permissions, allow any source_type
    return if alert_permission? && dispatch_permission?

    # If user requested a specific source_type, validate it
    validate_requested_source_type
  end

  def validate_requested_source_type
    requested_source_type = params[:source_type]
    return if requested_source_type.blank?

    validate_alert_only_access(requested_source_type) if alert_permission?
    validate_dispatch_only_access(requested_source_type) if dispatch_permission?
  end

  def validate_alert_only_access(requested_source_type)
    return if requested_source_type == 'alert'

    # User with only alert permission cannot request non-alert data
    render_request_error(:access_denied, 403)
  end

  def validate_dispatch_only_access(requested_source_type)
    return unless requested_source_type == 'alert'

    # User with only dispatch permission cannot request alert data
    render_request_error(:access_denied, 403)
  end

  def build_source_type_filter
    return nil if alert_permission? && dispatch_permission?

    return "source_type:'alert'" if alert_permission?

    if dispatch_permission?
      filter_str = "-source_type:'alert'"
      return filter_str
    end

    nil
  end

  def alert_permission?
    @alert_permission ||= current_user.privilege?(:manage_alert_workflows, nil, options: { workspace_id: Workspace.current.display_id })
  end

  def dispatch_permission?
    @dispatch_permission ||= current_user.privilege?(:manage_dispatch_rules, nil, options: { workspace_id: Workspace.current.display_id })
  end
end
