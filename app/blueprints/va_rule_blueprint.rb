# frozen_string_literal: true
class VaRuleBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :name, :description
  end

  view :public_api do
    field :visibility do |obj, options|
      Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:users].eql?(options[:access_types][obj.id]) ? 'personal' : 'shared'
    end
    field :workspace_id
  end

  view :config_export do
    fields :name, :description, :match_type, :filter_data, :action_data, :rule_type, :active, :position
    transform VaRuleTransformer
  end

  view :config_dependencies do
    transform VaRuleTransformer.new({dependency: true})
    transform InstanceManagement::DependencyTransformer
  end
end
