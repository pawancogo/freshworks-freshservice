# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  view_agents do
    resource :"skill_core/agent_skill", only: [:index]
    resource :"skill_core/skill", only: [:index]
  end

  manage_agent_skills do
    resource :"skill_core/agent_skill", only: [:update, :associate, :dissociate, :index, :disable, :enable]
    resource :"skill_core/skill", only: [:index]
  end

  admin_tasks do
    resource :"skill_core/skillset", only: [:index, :show, :presets, :create, :update, :destroy, :archive, :restore, :discard, :publish, :changes]
    resource :"skill_core/skillset_config", only: [:show]
  end
end
