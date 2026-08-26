# frozen_string_literal: true
module Itil::TimeEntriesConcern
  extend ActiveSupport::Concern

  include TimeEntriesValidationMethods

  DELETED_MODEL_SUPPORT = %w(itil_changes releases).deep_freeze

  included do
    before_action :parent_meta
    before_action :validate_filter_params, only: :index
    before_action :load_parent_object
    before_action :check_privilege
    before_action :load_object, except: [:index, :create]
    before_action :load_objects, only: :index
    before_action :validate_params, only: [:create, :update]
    before_action :sanitize_params, only: [:create, :update]
    before_action :build_object, only: [:create]
    before_action :can_update_time_entries?, only: [:toggle_timer, :update, :destroy]
  end

  def index
    render_response(item: @items, root: :time_entries, view: (private_api? ? :private_index : :summary))
  end

  def show
    render_response
  end

  def create
    if valid?
      @item.workable = @parent
      update_running_timer(params[cname][:user_id]) if @timer_running
      if @item.save
        render_response(status: :created)
      else
        render_custom_errors
      end
    end
  end

  def update
    if valid?
      user_id = params[cname].key?(:user_id) ? params[cname][:user_id] : @item.user_id
      update_running_timer(user_id) if (timer_started? || (user_id != @item.user_id && @timer_running))
      if @item.update(params[cname])
        render_response
      else
        render_custom_errors
      end
    end
  end

  def destroy
    render_errors @item.errors unless @item.destroy
    head 204
  end

  def toggle_timer
    timer_running = @item.timer_running
    changed = fetch_changed_attributes(timer_running)
    changed[:timer_running] = !timer_running
    render_errors @item.errors and return unless @item.update(changed)
    render_response(view: :private_index)
  end

  private

  def render_response(item: @item, status: :ok, root: :time_entry, view: (private_api? ? :private_summary : :summary))
    render_view(Helpdesk::TimeSheetBlueprint, item, status, { view: view, root: root })
  end

  def before_load_object
    return unless action_name == 'toggle_timer'
  end

  def after_load_object
    # Ensure that no parameters are passed along with the toggle_timer request
    return unless action_name == 'toggle_timer' && params[cname].present?
    render_request_error :no_content_required, 400
  end

  def valid?
    @item.assign_attributes(validatable_delegator_attributes) if @item.id
    timesheet_delegator = TimeEntryDelegator.new(@item, parent: @parent, action_params: params[cname])
    timesheet_delegator.valid? ? true : (render_custom_errors(timesheet_delegator, true) and return)
  end

  def scoper
    current_account.time_sheets.where(workable_type: @workable_type)
  end

  def load_objects
    items = scoper.includes([:flexifield_0, :flexifield_1]).where(workable_id: @parent.id)
    @items = paginate_items(items)
  end

  def load_object
    @item = scoper.where(id: params[:id], workable_id: @parent.id, workable_type: @workable_type).first
    log_and_render_404 unless @item
  end

  def load_parent_object
    # Deleted change/release should be loaded for time entries related API's.
    if private_api? && DELETED_MODEL_SUPPORT.include?(@parent_association)
      @parent = current_account.public_send(@parent_association).find_by(display_id: params[@parent_attr])
    else
      @parent = current_account.public_send(@parent_association).visible.find_by(display_id: params[@parent_attr])
    end
    log_and_render_404 unless @parent
    @parent
  end

  def update_running_timer(user_id)
    @time_cleared = current_account.time_sheets.timer_active.where(user_id: user_id)
    @time_cleared.each { |tc| tc.update(timer_running: false, time_spent: tc.running_time) }
  end

  def timer_started?
    params[cname][:timer_running] && !@item.timer_running
  end

  def fetch_changed_attributes(timer_running)
    return { time_spent: @item.running_time } if timer_running
    # If any validation is introduced in the TimeSheet model,
    # update_running_timer and @item.update should be wrapped in a transaction.
    update_running_timer @item.user_id
    { start_time: Time.zone.now }
  end

  def validate_filter_params(additional_fields = [@parent_attr.to_s, "type"])
    super
  end

  def check_privilege
    return false unless @parent && super
    mod = @parent.class.name.demodulize.downcase
    render_request_error(:access_denied, 403) unless api_current_user.safe_send("has_#{mod}_permission?", @parent)
  end

  def parent_meta
    @workable_type = params[:type].humanize.split.join("/").classify
    @parent_association = Itil::ApiChildObjectConstants::PARENT_MAPPING[params[:type]]
    parent_name = @parent_association.to_s.singularize
    @parent_attr = params[:type].eql?("itil_changes") ? parent_name.gsub("itil_", '').concat("_id").to_sym : parent_name.concat("_id").to_sym
  end

  # Overridden
  def respond_with_tt_service?
    false
  end
end
