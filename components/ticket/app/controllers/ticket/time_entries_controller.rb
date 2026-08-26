# frozen_string_literal: true
class Ticket::TimeEntriesController < Ticket::ApplicationController
  include Ticket::TicketConcern
  include TimeEntriesValidationMethods
  include ArchivalConcern
  include TimeTracking::TimeEntriesConcern

  before_action_for_account :restrict_esm_api, only: [:toggle_timer, :time_entries], mode: :msp, if: :respond_with_tt_service?
  before_action :can_update_time_entries?, only: [:toggle_timer, :update, :destroy]

  def create
    return render_tt_response(invoke_tt_service) if respond_with_tt_service?

    # If any validation is introduced in the TimeSheet model,
    # update_running_timer and @item.save should be wrapped in a transaction.
    time_entry_delegator = TimeEntryDelegator.new(@item, parent: @parent, action_params: params[cname])
    if !time_entry_delegator.valid?
      render_custom_errors(time_entry_delegator, true)
    else
      update_running_timer params[cname][:user_id] if @timer_running
      if @item.save
        @json_response = Helpdesk::TimeSheetBlueprint.render(@item, view: (private_api? ? :private_summary : :summary), root: :time_entry)
        render '/json_response', status: 201
      else
        render_custom_errors
      end
    end
  end

  def show
    return render_tt_response(invoke_tt_service) if respond_with_tt_service?

    super
    @json_response = Helpdesk::TimeSheetBlueprint.render(@item, view: (private_api? ? :private_summary : :summary), root: :time_entry)
    render "/json_response"
  end

  def update
    return render_tt_response(invoke_tt_service) if respond_with_tt_service?

    user_stop_timer =  params[cname].key?(:user_id) ? params[cname][:user_id] : @item.user_id
    # Should stop other timers for the above user_stop_timer
    # if timer is on for this time_entry in this update call
    # or user_id is newly assigned to already running time_entry in this update call
    @item.assign_attributes(validatable_delegator_attributes)
    time_entry_delegator = TimeEntryDelegator.new(@item, parent: @parent, action_params: params[cname])
    if !time_entry_delegator.valid?
      render_custom_errors(time_entry_delegator, true)
    else
      update_running_timer user_stop_timer if should_stop_running_timer? || running_timer_user_id_updated?(user_stop_timer)
      if @item.update(params[cname])
        @json_response = Helpdesk::TimeSheetBlueprint.render(@item, view: (private_api? ? :private_summary : :summary), root: :time_entry)
        render "/json_response"
      else
        render_custom_errors
      end
    end
  end

  def toggle_timer
    timer_running = @item.timer_running
    changed = fetch_changed_attributes(timer_running)
    changed.merge!(timer_running: !timer_running)
    render_errors @item.errors and return unless @item.update(changed)
    @json_response = Helpdesk::TimeSheetBlueprint.render(@item, view: (private_api? ? :private_index : :summary), root: :time_entry)
    render "/json_response"
  end

  #this method acts as index only for the time entries of a particular parent
  def index
    return render_tt_response(invoke_tt_service) if respond_with_tt_service?

    @items = paginate_items(get_filtered_items)
    @json_response = Helpdesk::TimeSheetBlueprint.render(@items, view: (private_api? ? :private_index : :summary), root: :time_entries)
    render "/json_response"
  end

  def destroy
    if respond_with_tt_service?
      invoke_tt_service
      head :no_content unless performed?
    else
      super
    end
  end

  def time_entries
    return if validate_filter_params
    @items = paginate_items(get_filtered_items)
    render_view(Helpdesk::TimeSheetBlueprint, @items, :ok, view: :time_entries_index_api)
  end

  def meta
    head :not_found and return unless respond_with_tt_service?
    params[:filter] ||= DEFAULT_PUBLIC_TIME_ENTRY_FILTER.to_s
    return if validate_filter_params
    render_tt_response(invoke_tt_service)
  end

  private

    def set_time_zone
      return super unless current_action?('time_entries')
      Time.zone = ApiConstants::UTC
    end

    def before_load_object
      return unless action_name == 'toggle_timer'
    end

    def load_object(items = scoper)
      return if respond_with_tt_service?

      super(items)
    end

    def after_load_object
      return if respond_with_tt_service?

      # Ensure that no parameters are passed along with the toggle_timer request
      return unless action_name == 'toggle_timer' && params[cname].present?
      render_request_error :no_content_required, 400
    end

    def build_object
      return if respond_with_tt_service?

      super
    end

    def fetch_changed_attributes(timer_running)
      if timer_running
        { time_spent: @item.running_time }
      else
        # If any validation is introduced in the TimeSheet model,
        # update_running_timer and @item.update should be wrapped in a transaction.
        update_running_timer @item.user_id
        { start_time: Time.zone.now }
      end
    end

    def feature_name
      FeatureConstants::TIME_ENTRIES
    end

    def load_parent_object
      @parent ||= fetch_workable
      log_and_render_404 unless @parent
      @parent
    end

    def scoper
      if @parent && @parent.is_a?(Helpdesk::Ticket)
        @parent.time_sheets
      else
        current_account.time_sheets
      end
    end

    def validate_filter_params
      fields = TimeEntryConstants::INDEX_FIELDS + ApiConstants::DEFAULT_INDEX_FIELDS
      fields = fields + TimeTracking::Constants::TimeEntry::TT_MS_INDEX_FIELDS if private_tt_api?
      params.permit(*fields)
      timeentry_filter = TimeEntryFilterValidation.new(params, nil, string_request_params?)
      render_errors timeentry_filter.errors, timeentry_filter.error_options unless timeentry_filter.valid?
    end

    def should_stop_running_timer?
      # Should stop timer if the timer is on as part of this update call
      return true if params[cname][:timer_running] #as timer restricted to be set to true existing true
    end

    def running_timer_user_id_updated?(updated_user_id)
      updated_user_id != @item.user_id && @timer_running
    end

    def check_privilege
      return false unless super # break if there is no enough privilege.

      # load parent and return 404 if parent doesn't exist in case of APIs which has its id in url
      return false if !time_entries? && !load_parent_object

      return unless @parent.is_a?(Helpdesk::Ticket)

      allows_account_level_time_entry_access? || verify_ticket_permission(api_current_user, @parent)
    end

    def update_running_timer(user_id)
      @time_cleared = current_account.time_sheets.timer_active.where(user_id: user_id)
      @time_cleared.each { |tc| tc.update(timer_running: false, time_spent: tc.running_time) }
    end

    def get_filtered_items
      time_entry_filter_params = params.slice(*TimeEntryConstants::INDEX_FIELDS)
      order_by = params[:order_by] || :executed_at
      order_type = params[:order_type] || :desc
      if !time_entries?
        eager_load = [:it_task, :flexifield_0, :flexifield_1]
        filtered_items = @parent.time_sheets.reorder("").preload(eager_load).filter_records(time_entry_filter_params, nil, false)
      else
        eager_load = [ :user, :it_task, :workable]
        filtered_items = current_account.ticket_time_sheets.reorder("").preload(eager_load).filter_records(time_entry_filter_params)
      end
      filtered_items.order(order_by => order_type)
    end

    def time_entries?
      current_action?('time_entries')
    end

    def load_archive_supported_actions
      [:index, :show, :meta]
    end

    def fetch_workable
      if params.has_key?(:ticket_id)
        workable_scoper.find_by(display_id: params[:ticket_id]) || fetch_archived_entity(params[:ticket_id])
      end
    end

    #to permit only ticket_id in show apart from default api params
    def validate_url_params
      params.permit(*TimeEntryConstants::SHOW_FIELDS, *ApiConstants::DEFAULT_PARAMS)
    end

    # for MSP mode accounts we need not check for parent workable (ticket) access, time entries specific privilege is sufficient for index and show.
    def allows_account_level_time_entry_access?
      private_tt_api? && %w(index show meta).include?(action_name)
    end

  def validatable_workspace_id
    load_parent_object unless time_entries?
    @parent.workspace_id if @parent.is_a?(Helpdesk::Ticket)
  end

  def workable_scoper
    WorkspaceStrategies::Helpers::TimeTracking.fetch('mode', :msp) ? current_account.tickets : current_account.tickets.visible
  end
end
