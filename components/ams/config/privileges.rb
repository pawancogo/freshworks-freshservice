# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  configure_alert_management do
    resource :"ams/alert_rule", only: [:create, :update, :show, :index, :destroy, :reorder]
    resource :"ams/source", only: [:index, :show]
    resource :"ams/integration", only: [:create, :index, :update, :show, :destroy, :regex_validate, :autocomplete]
    resource :"ams/account", only: [:create]
    resource :"ams/alert_intelligence", only: [:index, :toggle, :insights]
    resource :"ams/automation_setting", only: [:index, :toggle]
    resource :"ams/workspace", only: [:create]
    resource :debug_log, only: [:logs]
    resource :"ams/assets/service_integration", only: [:create, :index, :update, :show, :destroy]
    resource :"asset/asset_type", only: [:index, :subtypes]
  end

  manage_alerts do
    resource :"ams/alert", only: [:bulk_update, :ticket, :update, :destroy, :bulk_destroy, :attach, :detach, :unarchive]
    resource :"ams/ticket", only: [:index, :search]
    resource :"ams/alert_note", only: [:create, :update, :destroy]
    resource :"ams/ticket", only: [:create]
  end

  view_alerts do
    resource :"ams/alert", only: [:show, :index, :searchprops, :logs, :activities, :alert_resource, :tags]
    resource :"ams/ticket", only: [:index]
    resource :"ams/integration", only: [:autocomplete]
    resource :"ams/integration_asset_mapping", only: [:index]
    resource :"ams/alert_note", only: [:index]
    resource :"ams/service", only: [:index]
    resource :"asset/asset_type", only: [:index, :subtypes]
    resource :"search/v2/spotlight", only: [:alerts, :alert_filters]
    resource :"ams/alert_view", only: [:update_preference]
  end

  view_ci do
    resource :"ams/assets/service_integration", only: [:index]
    resource :"ams/alert", only: [:index]
    resource :"ams/source", only: [:index]
    resource :"ams/integration_asset_mapping", only: [:index]
    resource :"ams/service", only: [:index, :alerts, :integrations]
  end

  manage_tickets do
    resource :"ams/alert", only: [:index]
    resource :"ams/ticket", only: [:alerts], owned_by: { scoper: :tickets, find_by: :display_id }
  end

  manage_dispatch_rules do
    resource :"ams/integration", only: [:search]
  end

  manage_alert_workflows do
    resource :"ams/integration", only: [:search, :autocomplete]
  end
end
