# frozen_string_literal: true
Authority::Authorization::PrivilegeList.build do
  admin_tasks do
    resource :"offboarding/initiator_form", only: [:update], visible_to: [:business_agent]
    resource :"offboarding/approval", only: [:update, :show], visible_to: [:business_agent]
    resource :"offboarding/initiator_forms/actor", only: [:index, :show, :create, :update, :destroy], visible_to: [:business_agent]
    resource :"offboarding/asset_forms/actor", only: [:index, :show, :create, :update, :destroy], visible_to: [:business_agent]
    resource :"offboarding/software_forms/actor", only: [:index, :show, :create, :update, :destroy], visible_to: [:business_agent]
    resource :"support/offboarding", only: [:destroy], visible_to: [:business_agent]
    resource :"offboarding/template", only:[:index, :show, :create, :update, :destroy, :edit, :new], visible_to: [:business_agent]
  end

  helpdesk_actions do
    resource :"support/offboarding", only: [:index, :show, :create, :update], visible_to: [:business_agent]
    resource :"offboarding/initiator_form", only: [:show], visible_to: [:business_agent]
    resource :"offboarding/api/request", only:[:index, :show, :create, :form, :tickets], visible_to: [:business_agent]
  end
end
