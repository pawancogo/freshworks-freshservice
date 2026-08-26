# frozen_string_literal: true
class AgentGroupBlueprint < ApplicationBlueprint
  view :export do
    fields :observer, :leader
    field(:user_api_name) { |ag| ag.user.api_name }
  end

  view :config_dependencies do
    association :user, blueprint: InstanceManagement::EntityDependencyBlueprint do |ag, _options|
      ag.user.im_dependency_root if ag.leader
    end
    transform InstanceManagement::DependencyTransformer
  end
end
