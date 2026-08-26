# frozen_string_literal: true
module Change::ChangeEventHelper
  CHANGE_INFO_PRELOAD = [:itil_module_status, :owner, { responder: :avatar }].freeze

  def validate_filter_params
    cname_params.slice!(*Change::ApiChangeWindowConstants::CHANGE_PLANNING_INDEX_FIELDS, *ApiConstants::DEFAULT_INDEX_FIELDS, *controller_specific_fields)
    return unless cname_params[:filter].present?
    @filter = cname_params[:filter].split(',')
    convert_filter_hash
    return if (@filter - Change::ApiChangeWindowConstants::FILTER).blank?
    render_request_error :invalid_filter, 400
  end

  def cname_params
    return params if action.to_sym == :generate_pdf
    params[cname]
  end

  def change_window_filter
    result = {}
    return result if cname_params[:filter].empty?
    start_date, end_date = Time.zone.parse(cname_params[:start_date]).utc,  Time.zone.parse(cname_params[:end_date]).end_of_day.utc
    conditions = @filter.map(&:to_sym)
    if conditions.delete(:itil_changes).present?
      result[:itil_changes] = load_change_info(start_date, end_date, cname_params[:workspace_id])
    end
    window_types = conditions.map { |condition| Itil::ChangeEvent::EVENT_TYPES[condition] }
    result.merge!(load_change_windows(window_types, start_date, end_date)) if window_types.present?
    result
  end

  def load_change_info(start_date, end_date, workspace_id = nil)
    items = filters_v2_pdf? ? Change::CalendarExport::Pdf.new(cname_params, start_date, end_date, workspace_id).fetch_es_items : fetch_change_items(start_date, end_date, workspace_id)
    Change::ChangeBlueprint.render_as_hash(items, view: :private_api_calendar_data)
  end

  def load_change_windows(window_types, start_date, end_date)
    result = { maintenance_window: [], blackout_window: [], cab_meeting: []}
    change_window_conditions = ['((DATEDIFF(start_time,?) * DATEDIFF(?,end_time)) >= 0) and workspace_id = ?', end_date, start_date, cname_params["workspace_id"]] if cname_params["workspace_id"].present?
    if cname_params["workspace_id"].blank?
      workspace_ids = User.current.user_workspaces_exclude_global(:create_changes).map(&:display_id)
      change_window_conditions = ['((DATEDIFF(start_time,?) * DATEDIFF(?,end_time)) >= 0) and workspace_id in (?)', end_date, start_date, workspace_ids]
    end
    includes = :visible_changes if window_types.include? Itil::ChangeEvent::EVENT_TYPES[:maintenance_window]
    data_source = current_account.change_windows.includes(includes).select(:id, :name, :description, :start_time, :end_time)
    items = data_source.joins(:change_event).select(:event_type).where('itil_change_events.event_type in (?)', window_types).where(change_window_conditions).group_by(&:event_type)
    items.each do |event_type, windows|
      type = Itil::ChangeEvent::EVENT_TYPES_ID_TO_VAL[event_type]
      result[type] = Change::ChangeWindowBlueprint.render_as_hash(windows, view: :private_api_calendar_data, type: type)
    end
    result
  end

  private

  def controller_specific_fields
    []
  end

  def convert_filter_hash
    if cname_params[:data_hash].present?
      convert_to_system_format(:data_hash)
    elsif cname_params[:advanced_data_hash].present?
      convert_to_system_format(:advanced_data_hash)
    end
  end

  def convert_to_system_format(query_hash_key)
    system_format = Change::ChangeFilterQueryHash.new(JSON.parse(cname_params[query_hash_key]), current_account, query_hash_key == :advanced_data_hash).to_system_format
    cname_params[query_hash_key] = system_format.to_json
  end

  def filters_v2_pdf?
    action.to_sym == :generate_pdf
  end

  def fetch_change_items(start_date, end_date, workspace_id)
    cond_hash = { change_window_id: nil, workspace_id: fetch_workspace_id(workspace_id) }
    items = current_account.itil_changes.permissible(User.current).visible.includes(CHANGE_INFO_PRELOAD).overdue_inside(start_date, end_date).where(cond_hash)
    fetch_filtered_changes(items)
  end

  def fetch_workspace_id(workspace_id)
    workspace_id.presence || User.current.user_workspaces_exclude_global(:view_changes).map(&:display_id)
  end

  def fetch_filtered_changes(items)
    return items unless cname_params.key?(:data_hash)
    args = { raw_query: true, data_hash: cname_params[:data_hash] }
    items.filter_records(params: args, filter: Itil::Filters::CustomChangeFilter)
  end
end
