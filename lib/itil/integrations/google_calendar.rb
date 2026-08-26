# frozen_string_literal: true
class Itil::Integrations::GoogleCalendar
  include IntegratedResourceConcern

  attr_accessor :current_account, :resource, :model_object, :installed_app

  def initialize(model_object, installed_app)
    @current_account = Account.current || model_object.account
    @model_object = model_object
    @installed_app = installed_app
    @class_name = model_object.is_a?(Helpdesk::Ticket) ? model_object.class.name + ' calendar' : model_object.class.name
    @add_to_gcal = model_object.is_a?(Itil::ChangeWindow) ? model_object.change_event.additional_info["add_to_gcal"] : ( model_object.respond_to?(:addtogoogle) ? model_object.addtogoogle : true )
    @resource = Integrations::IntegratedResource.find_by(local_integratable_id: model_object.id, installed_application_id: @installed_app.id, local_integratable_type: @class_name)
  end

  def create
    return unless WorkspaceStrategies::Helpers::MarketplaceApps.fetch('calendar_sync_integration_enabled?', model_object, installed_app) && @add_to_gcal && model_object.validate_calendar_event_date?(installed_app)
    integrated_resource = create_integrated_resources(@installed_app, @current_account, @model_object, @class_name)
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::GoogleCalendar,
                          google_calendar_params.merge!({action: "create", resource_id: integrated_resource.id})) if integrated_resource.save
  end

  def update
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::GoogleCalendar,
                          google_calendar_params.merge!({action: "update", resource_id: resource.id})) if WorkspaceStrategies::Helpers::MarketplaceApps.fetch('calendar_sync_integration_enabled?', model_object, installed_app) && model_object.validate_calendar_event_date?(installed_app)
  end

  def delete
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::GoogleCalendar,
                          google_calendar_params.merge!({action: "delete", resource_id: resource.id})) if model_object.validate_calendar_event_date?(installed_app)
  end

  def google_calendar_params(params = {})
    if params.blank?
      owner_id = model_object.owner_id
      attendee = owner_id ? [{email: current_account.technicians.find(owner_id).email}] : []
      params = {
        start_date: Time.zone.parse(model_object.calendar_event_start.to_s).to_datetime.rfc3339,
        end_date: Time.zone.parse(model_object.calendar_event_end.to_s).to_datetime.rfc3339,
        title: I18n.t('integrations.google_calendar.title.' + model_object.class.name.gsub('::', '_')) + ': ' + model_object.subject,
        account_id: current_account.id,
        object_id: model_object.id,
        operation_name: "google_calendar",
        attendee: attendee,
        description: generate_url(model_object.to_liquid)
      }
    end
    params
  end

  private

  def generate_url(drop_obj)
    drop_obj.url
  end
end
