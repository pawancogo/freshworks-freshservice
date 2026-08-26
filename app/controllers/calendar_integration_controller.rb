# frozen_string_literal: true
class CalendarIntegrationController < ApiApplicationController
  skip_before_action :before_load_object, :load_object, :after_load_object
  skip_before_action :check_privilege
  before_action :validate_payload

  CALENDAR_EVENTS = { issue_create: :issue_create, issue_update: :issue_update, issue_destroy: :issue_destroy }.freeze

  attr_accessor :calendar_event_start, :calendar_event_end

  APPS = {
    office365: Itil::Integrations::OfficeCalendar,
    google_calendar: Itil::Integrations::GoogleCalendar
  }

  RESOLVED_STATUSES = ['closed']

  def event_callback
    process_calendar_event
    render '/response', status: :ok
  end

  private

  def execute_operation
    installed_apps_hash = Account.current.installed_apps_from_cache.symbolize_keys
    APPS.each do |k, v|
      yield(installed_apps_hash, k, v) if installed_apps_hash[k]
    end
  end

  def input_params
    params.require(:calendar_integration).permit(:entity_id, :owner_id, :start_date, :end_date, :event_type, :title, :description, :status, :url)
  end

  def calendar_event
    CALENDAR_EVENTS[input_params[:event_type].to_sym]
  end

  def validate_payload
    return render_request_error(:bad_request, 400) if params[:entity_id].blank? || params[:status].blank? || params[:url].blank? || calendar_event.nil?
  end

  def completed?
    RESOLVED_STATUSES.include?(input_params[:status])
  end

  def process_calendar_event
    execute_operation do |installed_apps_hash, k, _v|
      send("call_#{k.to_s}".to_sym, installed_apps_hash[k])
    end
  end

  def call_google_calendar(installed_app)
    return unless validate_calendar_event_date? && input_params[:owner_id].present?
    resource = Integrations::IntegratedResource.find_by(local_integratable_id: input_params[:entity_id], installed_application_id: installed_app.id, local_integratable_type: 'Project_task')
    operation = calendar_event
    if operation == :issue_create
      create_gcal_event(installed_app)
    elsif operation == :issue_update
      if completed?
        delete_gcal_event(resource)
      elsif input_params[:owner_id]
        resource.present? ? update_gcal_event(resource, installed_app) : create_gcal_event(installed_app)
      end
    else
      delete_gcal_event(resource)
    end
  end

  def call_office365(installed_app)
    return unless validate_calendar_event_date?
    resource = Integrations::IntegratedResource.find_by(local_integratable_id: input_params[:entity_id], installed_application_id: installed_app.id, local_integratable_type: 'Project_task')
    if calendar_event == :issue_create
      create_office_event(installed_app)
    elsif calendar_event == :issue_update
      integration_options = { previous_owner_id: input_params[:owner_id] }
      if completed?
        integration_options[:dismiss_reminder] = true
        update_office_event(resource, installed_app, integration_options) if resource
      else
        resource ? update_office_event(resource, installed_app, integration_options) : create_office_event(installed_app)
      end
    elsif calendar_event == :issue_destroy
      delete_office_event(resource)
    end
  end

  def create_gcal_event(installed_app)
    integrated_resource = create_integrated_resources(installed_app)
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::GoogleCalendar,
                          google_calendar_params.merge!({action: 'create', resource_id: integrated_resource.id})) if calendar_sync_integration_enabled?(installed_app) && integrated_resource.save
  end

  def create_office_event(installed_app)
    integrated_resource = create_integrated_resources(installed_app)
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::OfficeCalendar,
      office_calendar_params(integrated_resource, {}).merge!({action: 'create'})
    ) if calendar_sync_integration_enabled?(installed_app) && integrated_resource.save
  end

  def update_gcal_event(resource, installed_app)
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::GoogleCalendar,
      google_calendar_params.merge!({action: 'update', resource_id: resource.id})) if calendar_sync_integration_enabled?(installed_app)
  end

  def update_office_event(resource, installed_app, integration_options)
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::OfficeCalendar,
      office_calendar_params(resource, integration_options).merge!({action: 'update'})
      ) if calendar_sync_integration_enabled?(installed_app)
  end

  def delete_gcal_event(resource)
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::GoogleCalendar,
      google_calendar_params.merge!({action: 'delete', resource_id: resource.id})) if resource.present?
  end

  def delete_office_event(resource)
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::OfficeCalendar,
      office_calendar_params(resource, {}).merge!({action: 'delete'})
    ) if resource.present?
  end

  def google_calendar_params
    {
      start_date: format_date(calendar_event_start),
      end_date: format_date(calendar_event_end),
      title: I18n.t('integrations.google_calendar.title.Issue') + ': ' + input_params[:title],
      account_id: current_account.id,
      operation_name: 'google_calendar',
      attendee: [{email: get_email(input_params[:owner_id])}],
      description: input_params[:url]
    }
  end

  def get_email(owner)
    current_account.technicians.find(owner).email
  end

  def format_date(input)
    Time.zone.parse(input.to_s).to_datetime.rfc3339
  end

  def format_date_utc(input)
    Time.zone.parse(input.to_s).to_datetime.utc
  end

  def office_calendar_params(integrated_resource, integration_options)
    {
      owner_id: input_params[:owner_id],
      integration_options: integration_options,
      resource_id: integrated_resource.id,
      operation_name: 'office_calendar',
      payload_time_zone: 'UTC'.freeze,
      completed: completed?,
      payload: build_office_payload
    }
  end

  def build_office_payload
    {
      subject: (input_params[:status] + ' - ') << input_params[:title],
      start_time: format_date_utc(calendar_event_start),
      end_time: format_date_utc(calendar_event_end),
      description: input_params[:description].gsub(/\n/, '<br/>'),
      reminder: nil,
      url: input_params[:url]
    }
  end

  def calendar_sync_integration_enabled?(installed_app)
    Account.current.calendar_integration? && installed_app.configs_allow_project_task
  end

  def validate_calendar_event_date?
    set_calendar_event_date
    return calendar_event_start && calendar_event_end && calendar_event_end >= Time.zone.now
  end

  def set_calendar_event_date
    unless input_params[:start_date]
      @calendar_event_start = input_params[:end_date]
      @calendar_event_end = input_params[:end_date].to_datetime + 30.minutes if input_params[:end_date].present?
    else
      @calendar_event_start = input_params[:start_date]
      @calendar_event_end = input_params[:end_date] ? input_params[:end_date] : input_params[:start_date].to_datetime + 30.minutes
    end
  end

  def create_integrated_resources(installed_app)
    integration_data = {
        integrated_resource: {
        installed_application_id: installed_app.id,
        account: Account.current,
        local_integratable_id: input_params[:entity_id],
        local_integratable_type: 'Project_task'
        },
      'application_id' => installed_app.application.id
    }
    Integrations::IntegratedResource.createResource(integration_data)
  end
end
