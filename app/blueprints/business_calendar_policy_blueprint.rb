# frozen_string_literal: true
class BusinessCalendarPolicyBlueprint < ApplicationBlueprint
  view :private_api do
    fields :id, :name, :description, :position, :data,
           :business_calendar_id, :module_type, :workspace_id
  end

  view :config_export do
    fields :name, :description, :position, :data, :module_type
    field :business_calendar_api_name do |obj|
      obj.business_calendar.api_name
    end
    transform BusinessCalendarPolicyTransformer
  end

  view :config_dependencies do
    association :business_calendar, blueprint: InstanceManagement::EntityDependencyBlueprint
    field :dependencies do |bp, _options|
      BusinessCalendarPolicyTransformer.new.transform_dependency(bp.attributes.with_indifferent_access, bp)
    end
    transform InstanceManagement::DependencyTransformer
  end
end
