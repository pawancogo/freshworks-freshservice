# frozen_string_literal: true
class Change::ChangeWindowsController < Change::ApplicationController
  include FormatDates
  include Change::ChangeWindowHelper
  include Change::MatchingWindowsHelper
  include BusinessRules::ExecControllerMethods
  include Change::ChangeEventHelper
  include StrongParams::ChangeWindow
  include StrongParams::Change

  around_replica_for(actions: %i[calendar_data])

  skip_before_action :load_object, :build_object, only: [:matching_windows, :calendar_data, :map_changes, :overlapping_windows, :show]
  before_action :validate_filter_params, only: :calendar_data

  WINDOW_DATETIME_FIELD = [:start, :end]
  MAX_WINDOW_COUNT = 24
  META_ATTR = %w(group_id owner_id department_id config_items impacted_service_ids)
  PRIVILEGES_FOR_MANAGE = [:manage_change_lifecycle].freeze
  PRIVILEGES_FOR_SHOW = [:view_changes, :manage_change_lifecycle].freeze

  def index
    super
    render_view(Change::ChangeWindowBlueprint, @items, 200 ,{view: :private_api, root: "#{params[:type].to_s.pluralize}"})
  end

  def create
    begin
      @item.save!
      SidekiqWorker.enqueue(Change::RecurrenceWindow, {window_id: @item.id, operation: :create, user_id: api_current_user.id}) if @repeat_info
      render_view(Change::ChangeWindowBlueprint, @item , 201 ,{view: :private_api, root: "#{params[:type]}"})
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error While creating change window #{e.message}")
      render_errors(nil)
    end
  end

  def update
    begin
      update_type = params[cname].delete(:update_type)
      update_change_event = params[cname].delete('change_event')
      @item.change_event.update!(update_change_event) if update_change_event.present?
      @item.update!(params[cname])
      SidekiqWorker.enqueue(Change::RecurrenceWindow, {window_id: @item.id, operation: :update,
                                                     user_id: api_current_user.id}) if update_type.eql?("all_events")
      @response_data = {success: true, message: "update_success" }
      render "/response"
    rescue => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error While updating change window #{e.message}")
      render_errors(nil)
    end
  end

  def show
    @item = scoper.includes(:change_event, itil_changes: [:requester]).find(params[:id])
    meta_values
    render_view(Change::ChangeWindowBlueprint, @item, 200 ,{view: :"private_api_#{params[:type]}", root: "#{params[:type]}"}.merge!(@meta_data))
  end

  def destroy
    if params[:delete_type] == "curr_event"
      ActiveRecord::Base.transaction do
        event = @item.change_event
        @item.destroy
        event.destroy if event.change_windows.empty?
      end
    else
      SidekiqWorker.enqueue(Change::RecurrenceWindow, {window_id: @item.id, operation: :delete})
    end
    @response_data = {success: true, message: "delete_success" }
    render "/response"
  end

  def matching_windows
    @response_data = nil
    begin
      if params[:itil_change].present? && params[:type].present?
        evaluate_on = build_change_object
        params['itil_change']['workspace_id'] ||= evaluate_on.workspace_id if Workspace.multi_workspace_mode?
        maintenance_options = get_windows(matching_events(evaluate_on, 'maintenance_events'), params['itil_change']['workspace_id']).select(:id, :name, :start_time, :end_time, :locked, :status_page_ref_id, :meta_info).sort_by { |window| window.start_time }
        if params[:type] == 'blackout_events'
          windows = get_windows(matching_events(evaluate_on, 'blackout_events'), params['itil_change']['workspace_id']).order(:start_time)
          if (evaluate_on.planned_start_date && evaluate_on.planned_end_date).present?
            start_time, end_time = get_start_and_end_time(evaluate_on.planned_start_date, evaluate_on.planned_end_date)
            matched_window = windows.find { |window| check_window_present_in_given_time_range?(window, start_time, end_time) }
          end
          @response_data = { blackout_found: matched_window.present?, maintenance_found: maintenance_options.any? { |x| x.start_time > "#{Time.zone.now.utc.to_fs(:db)}" } }
          add_blackout_window_details(matched_window) if matched_window.present?
        else
          @response_data = maintenance_options
        end
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
      error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
      Rails.logger.error("Get matching windows: #{current_account.id} \n#{error_msg}")
    end

    if params[:type] == 'maintenance_events' && !is_native_mobile?
      render_view(Change::ChangeWindowBlueprint, @response_data, 200, { view: :private_ember_maintenance_window, root: :change_windows })
    else
      render '/response'
    end
  end

  def calendar_data
    @response_data  = change_window_filter
    render "/response"
  end

  def map_changes
    change_list = current_account.itil_changes.where(id: params[cname][:change_list], workspace_id: privileged_user_workspace_ids(PRIVILEGES_FOR_MANAGE)).includes(:custom_field, :change_state, :itil_module_status, :requester, :life_cycle, :multi_select_values).to_a
    update_hash = {change_window_id: params[:window_id]}
    ActiveRecord::Base.transaction do
      change_list.each do |change|
        validate_business_rules(:agent, :edit_form, update_hash, nil, change, false, nil, {render: false})
        next if change.errors[:business_rules].any?
        change.skip_lifecycle_validation = true
        change.update(update_hash)
      end
    end
    render_map_changes(change_list)
  end

  def overlapping_windows
    start_time = parse_time(params[:start_date], params[:start_time])
    end_time = parse_time(params[:end_date], params[:end_time])
    matched_windows = check_overlap_events(start_time, end_time, params[cname][:criteria], params[:type], params[:workspace_id])
    @response_data = { match_found: matched_windows }
    render "/response"
  end

  def impacted_services
    services = Change::ChangeWindows::ImpactedServicesFetcher.call(change_window: @item).paginate(page: page, per_page: per_page)
    add_link_header(page: (page + 1)) if services.next_page.present?
    render_view(Asset::ConfigItemBlueprint, services, 200, { view: :impacted_services, root: :impacted_services, meta: ListMetaBuilder.new(services) })
  end

  private

  def add_blackout_window_details(blackout_window)
    @response_data[:blackout_window] = {
      name: blackout_window.name,
      id: blackout_window.id
    }
  end

  def meta_values
    groups, agents, attr_values = [], [], {}
    META_ATTR.each do |val|
      attr_values[val] = []
      attr_values.tap do |h|
        @item.change_event.criteria&.each do |x|
          if x["name"].eql?(val)
            x['value'].is_a?(Array) ? h[val].push(x['value'].map(&:to_i)) : h[val].push(x["value"].to_i)
          end
        end
      end
    end
    groups = {}.tap{|h| current_account.groups_from_cache.select{|x| x.id.in?(attr_values["group_id"])}.each{ |group| h[group.id] =  group.name}} if attr_values["group_id"].present?
    agents = current_account.users.where(id: attr_values["owner_id"]).pluck(:id,:name).to_h if attr_values["owner_id"].present?
    departments = current_account.departments.where(id: attr_values["department_id"]).pluck(:id,:name).to_h if attr_values["department_id"].present?
    assets = current_account.config_items.where(id: attr_values["config_items"]).pluck(:id,:name).to_h if attr_values["config_items"].present?
    impacted_services = current_account.config_items.where(id: attr_values["impacted_service_ids"]).pluck(:id, :name).map { |id, name| { id: id, name: name } } if attr_values["impacted_service_ids"].present?
    @meta_data = { meta: { owner_id: agents, department_id: departments, config_items: assets, group_id: groups, impacted_service_ids: impacted_services } }
    load_lookup_fields_meta if @item.change_event.criteria.present?
  end

  def load_lookup_fields_meta
    lookup_data_hash = {}
    @item.change_event.criteria.each do |criteria|
      data_source_key = criteria['data_source']
      next if data_source_key.blank?
      lookup_data_hash.key?(data_source_key) ? lookup_data_hash[data_source_key].push(*criteria['value']) : lookup_data_hash[data_source_key] = [*criteria['value']]
    end
    lookup_data_hash.each do |data_source, values|
      if data_source.starts_with?('bo_')
        bo_id = data_source.split('_').last.to_i
        @meta_data[:meta][data_source] = LookupFields::ViewHandler.bo_source_values(bo_id, values).to_h
      else
        source_id = LookupFields::Constants::DATA_SOURCES_BY_TOKEN[data_source.to_sym]
        @meta_data[:meta][data_source] = LookupFields::ViewHandler.get_datasource_value(source_id, values).to_h
      end
    end
  end

  def feature_name
    :itil_modules
  end

  def load_object
    @item = scoper.includes(:change_event).find(params[:id])
  end

  def scoper
    privileges = action_name.eql?('show') ? PRIVILEGES_FOR_SHOW : PRIVILEGES_FOR_MANAGE
    user_workspace_ids = privileged_user_workspace_ids(privileges)
    current_account.change_windows.where(workspace_id: user_workspace_ids).send(params[:type].to_s.pluralize)
  end

  def build_object
    event = current_account.change_events.new(params[cname].delete("change_event"))
    event.event_type = Itil::ChangeEvent::EVENT_TYPES[params[:type]]
    @item = current_account.change_windows.new(params[cname])
    @item.change_event = event
  end

  def build_change_object
    if params[:itil_change][:id].present?
      evaluate_on = current_account.itil_changes.find(params[:itil_change][:id])
    else
      evaluate_on = current_account.itil_changes.new(params[:itil_change])
      item_ids = params[:itil_change][:cmdb_requests_attributes][:item_ids].split(',') if params.dig(:itil_change, :cmdb_requests_attributes, :item_ids).present?
      config_items = current_account.config_items.where(id: item_ids)
      evaluate_on.config_items = config_items
    end
    if (params[:itil_change][:planned_start_date_date] && params[:itil_change][:planned_start_date_time]).present?
      evaluate_on[:planned_start_date] = parse_time(params[:itil_change][:planned_start_date_date], params[:itil_change][:planned_start_date_time])
    end 
    if (params[:itil_change][:planned_end_date_date] && params[:itil_change][:planned_end_date_time]).present?
      evaluate_on[:planned_end_date] = parse_time(params[:itil_change][:planned_end_date_date], params[:itil_change][:planned_end_date_time])
    end 
    evaluate_on
  end

  def sanitize_params
    WINDOW_DATETIME_FIELD.each do |dt|
      params[cname]["#{dt}_time"] = parse_time(params[cname]["#{dt}_date"], params[cname]["#{dt}_time"]) if params[cname]["#{dt}_date"] && params[cname]["#{dt}_time"]
      params[cname].delete("#{dt}_date")
    end
    @repeat_info = params[cname].dig(:change_event, :additional_info, :repeat_info)
    if @repeat_info
      if @repeat_info.key?(:ends_on)
        ends_on = Time.zone.parse(default_date_format(@repeat_info[:ends_on])).end_of_day.utc
        max_ends_on = params[cname][:start_time] + 6.months
        @repeat_info[:ends_on] = (ends_on > max_ends_on) ? max_ends_on : ends_on
      else
        count = @repeat_info[:occurrence_count]
        @repeat_info[:occurrence_count] = (count > MAX_WINDOW_COUNT) ? MAX_WINDOW_COUNT : count
      end
    end
    params[cname][:last_updated_by] = api_current_user.id
    params[:type] = params[:type].to_sym
    @user_list = params[cname].delete(:user_list)
    @cab_agenda = params[cname].delete(:cab_agenda)
  end

  def validate_params
    render_request_error :bad_request, 400 unless params[:type].to_s.in?(Itil::ChangeEvent::EVENT_TYPES.keys.map &:to_s)
  end

  def parse_time(date, time)
    formatted_date = default_date_format(date)
    Time.zone.parse("#{formatted_date} #{time}").utc
  end

  def allowed_permit_action?
    [:create, :update, :matching_windows].include?(action_name.to_sym)
  end

  def permit_cname
    action_name.eql?('matching_windows') ? :itil_change : super
  end

  def accessible_permit_keys
    return itil_change_permit_keys | [:id] if action_name.eql?('matching_windows')
    super
  end

  def accessible_except_keys
    :attachments if action_name.eql?('matching_windows')
  end

  protected

  def render_map_changes(objects)
    @response_data = {}
    @response_data[:changes] = objects.each_with_object([]) do |obj, responses|
      if obj.errors.any?
        log_error_response(obj.errors)
        view = :error
      end
      responses << BulkResponseBlueprint.render_as_hash(obj, { view: (view || :success), blueprint: { class: Change::ChangeBlueprint, options: { view: :summary } } })
    end
    render '/response', status: :multi_status
  end

  def validatable_workspace_id
    if %w[create update].include?(action_name)
      params[:change_window][:workspace_id]
    else
      super
    end
  end

  def privileged_user_workspace_ids(privileges)
    api_current_user.user_workspaces_for_privileges(privileges).map(&:display_id)
  end
end
