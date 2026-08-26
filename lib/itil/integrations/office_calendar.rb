# frozen_string_literal: true
class Itil::Integrations::OfficeCalendar
  include Change::ChangeWindowHelper
  include IntegratedResourceConcern

  attr_accessor :current_account, :resource, :object, :installed_app

  def initialize(model_obj, installed_app)
    @current_account = Account.current || model_obj.account
    @object = model_obj
    @installed_app = installed_app
    @class_name = object.is_a?(Helpdesk::Ticket) ? object.class.name + ' calendar' : object.class.name
    @resource = Integrations::IntegratedResource.find_by(local_integratable_id: object.id, installed_application_id: @installed_app.id, local_integratable_type: @class_name)
  end

  def create(integration_options = {})
    condition = ((!object.is_a?(Itil::ChangeWindow)) && object.validate_calendar_event_date?(installed_app) && object.owner_id)
    return unless (condition || integration_options[:previous_owner_id] || object.is_a?(Itil::ChangeWindow)) && WorkspaceStrategies::Helpers::MarketplaceApps.fetch('calendar_sync_integration_enabled?', object, installed_app)

    integrated_resource = resource || create_integrated_resources(@installed_app, @current_account, @object, @class_name)
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::OfficeCalendar,
      calendar_params(integrated_resource, integration_options).merge!({action: "create"})
    ) if integrated_resource.save
  end

  def update(integration_options)
    if !object.is_a?(Itil::ChangeWindow) && integration_options[:previous_owner_id] == object.owner_id
      SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::OfficeCalendar,
        calendar_params(resource, integration_options).merge!({action: "update"})
        ) if WorkspaceStrategies::Helpers::MarketplaceApps.fetch('calendar_sync_integration_enabled?', object, installed_app) && object.validate_calendar_event_date?(installed_app)
    elsif object.is_a?(Itil::ChangeWindow) && WorkspaceStrategies::Helpers::MarketplaceApps.fetch('calendar_sync_integration_enabled?', object, installed_app)
      SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::OfficeCalendar,
        calendar_params(resource, integration_options).merge!({action: "update"}))
    else
      create(integration_options)
    end
  end

  def delete(integration_options = {})
    SidekiqWorker.enqueue(Integrations::OperationsHandlerWorker::OfficeCalendar,
      calendar_params(resource, integration_options).merge!({action: "delete"})
    ) if WorkspaceStrategies::Helpers::MarketplaceApps.fetch('calendar_sync_integration_enabled?', object, installed_app) && object.validate_calendar_event_date?(installed_app)
  end

  private

  def calendar_params(integrated_resource = nil, integration_options)
    owner = object.is_a?(Itil::ChangeWindow) ? object.last_updated_by : object.owner_id
    params = {
      account_id: current_account.id,
      object_id: object.id,
      owner_id: owner,
      integration_options: integration_options,
      resource_id: integrated_resource.id,
      object_class: object.class.name,
      operation_name: "office_calendar",
      object: object,
      payload_time_zone: 'UTC'.freeze,
      payload: build_office_payload
    }
    params.merge!({completed: object.completed?}) unless object.is_a?(Itil::ChangeWindow)
    params
  end

  def build_office_payload(payload = {})
    if payload.blank?
      payload = {
        subject: (object.status_name + " - ") << object.subject,
        start_time: object.calendar_event_start.utc,
        end_time: object.calendar_event_end.utc,
        description: object.description&.gsub(/\n/, "<br/>"),
        reminder: object.is_a?(Itil::ItTask) ? (object.notify_before) / 60 : nil,
        url: generate_url(object.to_liquid)
      }
    end
    payload
  end

  def generate_url(drop_obj)
    drop_obj.url
  end
end
