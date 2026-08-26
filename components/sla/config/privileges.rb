# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  admin_tasks do
    resource :"helpdesk/sla_policy"
    resource :"api_sla_policy", only: [:index]
    resource :"helpdesk/ola_policy", only: [:new, :edit]
    resource :"sla/admin/sla_policy", only: [:new, :edit, :enable_feature]
    resource :"sla/api/sla_policy", only: [:index, :create, :show, :update, :destroy, :filter_component_source_data, :reorder]
  end

  manage_business_calendars_and_sla_policies do
    resource :"helpdesk/ola_policy", only: [:new, :edit], visible_to: [:business_agent]
    resource :"helpdesk/sla_policy", visible_to: [:business_agent]
    resource :"api_sla_policy", only: [:index], visible_to: [:business_agent]
    resource :"sla/admin/sla_policy", only: [:new, :edit, :enable_feature]
    resource :"sla/api/sla_policy", only: [:index, :create, :show, :update, :destroy, :filter_component_source_data, :reorder]
  end
end
