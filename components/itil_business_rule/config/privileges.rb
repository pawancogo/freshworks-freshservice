# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  manage_dispatch_rules do
    resource :"itil_business_rule/config", only: [:index, :create, :filter_component_source_data, :show, :update, :update_state, :reorder, :destroy]
  end
end
