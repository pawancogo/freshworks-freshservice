# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  view_change_risk_profiles do
    resource :"risk_profiles/risk_profile", only: [:index, :show, :fetch_associated_policies]
  end

  create_change_risk_profiles do
    resource :"risk_profiles/risk_profile", only: [:create]
  end

  edit_change_risk_profiles do
    resource :"risk_profiles/risk_profile", only: [:update, :save_draft, :activate_profile]
  end

  delete_change_risk_profiles do
    resource :"risk_profiles/risk_profile", only: [:destroy]
  end
end
