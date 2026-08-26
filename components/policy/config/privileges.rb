# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  # Add Privileges here
  helpdesk_actions do
    resource :'policy/xla_policy', only: [:index, :show, :create, :update, :destroy, :toggle]
  end

  view_change_risk_policies do
    resource :'policy/risk_policy', only: [:index, :show]
  end

  create_change_risk_policies do
    resource :'policy/risk_policy', only: [:create]
  end

  edit_change_risk_policies do
    resource :'policy/risk_policy', only: [:update, :toggle, :reorder, :filter_component_source_data, :publish, :save_draft]
  end

  delete_change_risk_policies do
    resource :'policy/risk_policy', only: [:destroy]
  end
end
