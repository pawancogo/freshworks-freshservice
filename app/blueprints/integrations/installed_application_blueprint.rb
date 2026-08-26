# frozen_string_literal: true
class Integrations::InstalledApplicationBlueprint < ApplicationBlueprint
  include ApiIntegrations::WidgetConstants

  view :application_defaults do
    field :id, name: :installed_application_id
    association :application, blueprint: Integrations::ApplicationBlueprint, view: :app_widget_data
  end

  view :associated_integrated_resources do
    association :integrated_resources, blueprint: Integrations::IntegratedResourceBlueprint, view: :app_widget_data, default: nil do |installed_app, options|
      resources = installed_app.integrated_resources.where(local_integratable_id: options[:local_integratable_id]) if options[:two_way_sync_app]
      resources.present? ? resources : nil
    end
  end

  view :associated_office365_integrated_resources do
    association :integrated_resources, blueprint: Integrations::IntegratedResourceBlueprint, view: :app_widget_data, default: nil do |installed_app, options|
      resources = installed_app.integrated_resources.where(local_integratable_id: options[:local_integratable_id], local_integratable_type: TicketConstants::HELPDESK_TICKET_MODEL) if options[:two_way_sync_app]
      resources.presence ? resources : nil
    end
  end

  view :default_app_widget_data do
    include_view :application_defaults
    field :configs do |installed_app|
      configs_hash = installed_app.configs[:inputs].delete_if do |k, _v|
        ApiIntegrations::WidgetConstants.const_get("#{installed_app.application.name.upcase}_CONFIG_KEYS").exclude?(k)
      end
      configs_hash.merge!({ 'api_url' => WF_MAX_API_URL }) if installed_app.application.name == 'workflow_max'
      configs_hash.merge!({ 'domain' => Rails.env.production? ? QUICKBOOKS_DOMAIN_URL : QUICKBOOKS_SANDBOX_DOMAIN_URL }) if installed_app.application.name == 'quickbooks'
      configs_hash
    end
  end

  view :office365_widget do
    include_view :default_app_widget_data
    include_view :associated_office365_integrated_resources
  end

  view :app_widget_data do
    include_view :default_app_widget_data
    include_view :associated_integrated_resources
  end
end
