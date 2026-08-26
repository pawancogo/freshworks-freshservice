# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  manage_dispatch_rules do
    # Remove below api automator when D42 introduce a new permission for Asset workflow
    resource :"workflow_service/api_automator", only: [:index, :filtered_index, :update, :clone, :settings, :update_settings, :restore, :trash_index, :bulk_restore, :bulk_delete_forever, :delete_forever, :empty_trash, :referenced_workflows], visible_to: [:business_agent]
    resource :"workflow_service/itam_automator", only: [:show, :edit]
  end
  manage_alert_workflows do
    resource :"workflow_service/alert_automator", only: [:show, :edit]
    resource :"workflow_service/api_automator", only: [:index, :filtered_index, :update, :clone, :settings, :update_settings, :restore, :trash_index, :bulk_restore, :bulk_delete_forever, :delete_forever, :empty_trash, :referenced_workflows], visible_to: [:business_agent]
  end
end
