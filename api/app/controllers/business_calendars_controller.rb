# frozen_string_literal: true

class BusinessCalendarsController < ApiApplicationController
  around_replica_for(actions: %i[index show all_calendars])

  before_action only: [:create, :update] do |c|
    c.requires_feature(:multiple_business_hours)
  end

  skip_before_action :load_object, only: [:all_calendars]

  def index
    super
    render_business_calendar(200, @items)
  end

  def create
    @item.position = scoper.maximum(:position).to_i + 1
    @item.save ? render_business_calendar(201) : render_custom_errors
  end

  def update
    @item.update(params[cname]) ? render_business_calendar : render_custom_errors
  end

  def show
    render_business_calendar
  end

  def all_calendars # used to set values in dropdown, returns all calendars in current workspace.
    render_business_calendar(200, scoper, :basic)
  end

  private

  def validate_filter_params
    additional_fields = %i[workspace_id scope]
    super(additional_fields)
  end

  def account_scoped_business_calenders
    return Account.current.business_calendar.default if !Account.current.features_included?(:multiple_business_hours) && action == :index
    Account.current.business_calendar
  end

  def scoper
    return account_scoped_business_calenders if params[:scope]&.to_sym == BusinessCalendarConstants::ALLOWED_SCOPES[:account] && User.current.privilege?(:admin_tasks)
    Workspace.current.send(scope)
  end

  def scope
    index? ? :business_calendar : :ws_business_calendars
  end

  def render_business_calendar(status = 200, item = @item, view = :public_api)
    render_view(BusinessCalendarBlueprint, item, status, { view: view, root: :business_hours }) # it should be business_hour for non-index view, but previous implementation was business_hours (both public and private apis are in use)
  end

  def accessible_permit_keys
    BusinessCalendarConstants::ACCESSIBLE_ATTRIBUTES
  end

  def validate_params
    validation = BusinessCalendarValidation.new(params.to_h)
    render_custom_errors(validation, true) if validation.invalid?
  end

  def sanitize_params # no need to add "if check" since working hours is mandatory.
    params[cname][:business_time_data][:working_hours].transform_keys!(&:to_i)
  end

  def params_hash(param)
    param.deep_symbolize_keys
  end

  def admin_module
    true
  end

  def account_scoper
    Account.current.business_calendar
  end

  def self.wrap_params
    [:business_calendar, exclude: [], format: [:json]]
  end

  wrap_parameters(*wrap_params)
end
