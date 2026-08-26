# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  manage_tickets do
    resource :"status_page/status_page", only: %i[index]
    resource :"status_page/incident", only: %i[show], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
    resource :"status_page/incident_update", only: %i[index], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
    resource :"status_page/service_components/tickets/ticket", only: [:publishable_services, :publishable_itam_services], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
    resource :"status_page/accounts/tickets/incident", only: %i[index], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
  end

  manage_status_page_configs do
    resource :"status_page/status_page", only: %i[create index]
    resource :"status_page/service", only: [:index]
  end

  # adding status page list to this privilege since we use this while creating incident to get status page ID
  # adding status page services list to this privilege since we use this while creating incident to get impacted services
  manage_status_page_incidents do
    resource :"status_page/status_page", only: %i[index]
    resource :"status_page/service", only: [:index]
    # Since `manage_tickets` is the base privilege for `manage_status_page_incidents`. An agent having `manage_status_page_incidents` will
    # be able to access all endpoints that are given under `manage_tickets`
    resource :"status_page/incident", only: %i[create update], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
    resource :"status_page/incident_update", only: %i[create update], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
    resource :"status_page/templates/incident_template", only: %i[preview], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
  end

  delete_status_page_incidents do
    resource :"status_page/incident", only: %i[destroy], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
    resource :"status_page/incident_update", only: %i[destroy], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
  end

  view_changes do
    resource :"status_page/status_page", only: %i[index]
    resource :"status_page/change/maintenance", only: %i[show], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"status_page/change/maintenance_update", only: %i[index], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"status_page/service_components/changes/change", only: [:publishable_services, :publishable_itam_services], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"status_page/accounts/changes/maintenance", only: %i[index], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
  end

  manage_change_lifecycle do
    resource :"status_page/status_page", only: %i[index]
    resource :"status_page/maintenance_window/maintenance", only: %i[show]
    resource :"status_page/maintenance_window/maintenance_update", only: %i[index]
    resource :"status_page/service_components/maintenance_windows/maintenance_window", only: [:publishable_services, :publishable_itam_services], owned_by: { scoper: :change_windows, param_name: :maintenance_window_id }
    resource :"status_page/accounts/maintenance_windows/maintenance", only: %i[index], owned_by: { scoper: :change_windows, param_name: :maintenance_window_id }
  end

  upsert_change_status_page_maintenances do
    resource :"status_page/change/maintenance", only: %i[create update], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"status_page/change/maintenance_update", only: %i[create update], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"status_page/templates/change/maintenance_template", only: %i[preview], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
  end

  delete_change_status_page_maintenances do
    resource :"status_page/change/maintenance", only: %i[destroy], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"status_page/change/maintenance_update", only: %i[destroy], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
  end

  upsert_status_page_maintenances do
    resource :"status_page/maintenance_window/maintenance", only: %i[create update], owned_by: { scoper: :change_windows, param_name: :maintenance_window_id }
    resource :"status_page/maintenance_window/maintenance_update", only: %i[create update], owned_by: { scoper: :change_windows, param_name: :maintenance_window_id }
    resource :"status_page/templates/maintenance_window/maintenance_template", only: %i[preview], owned_by: { scoper: :change_windows, param_name: :maintenance_window_id }
  end

  delete_status_page_maintenances do
    resource :"status_page/maintenance_window/maintenance", only: %i[destroy], owned_by: { scoper: :change_windows, param_name: :maintenance_window_id }
    resource :"status_page/maintenance_window/maintenance_update", only: %i[destroy], owned_by: { scoper: :change_windows, param_name: :maintenance_window_id }
  end
end
