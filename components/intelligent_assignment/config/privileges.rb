# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  view_assignment_policies do
    resource :'intelligent_assignment/policy', only: [:index, :show, :filter_component_source_data, :preview],
             visible_to: [:business_agent]
  end

  create_assignment_policies do
    resource :'intelligent_assignment/policy', only: [:create], visible_to: [:business_agent]
  end

  edit_assignment_policies do
    resource :'intelligent_assignment/policy', only: [:update, :toggle, :reorder_policies],
             visible_to: [:business_agent]
  end

  delete_assignment_policies do
    resource :'intelligent_assignment/policy', only: [:destroy], visible_to: [:business_agent]
  end

end
