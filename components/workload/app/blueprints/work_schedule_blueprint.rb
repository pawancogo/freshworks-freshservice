# frozen_string_literal: true
class WorkScheduleBlueprint < ApplicationBlueprint
  view :private_api_index do
    fields :id, :name, :description, :business_calendar_id, :is_default, :created_at, :updated_at
    association :business_calendar, blueprint: BusinessCalendarBlueprint, view: :workload, if: ->(_field_name, _options) { _options[:include_association]&.include?(:business_calendar) }
  end

  view :basic_info do
    fields :id, :name
  end

  view :config_export do
   fields :name, :description, :is_default
   field(:business_calendar) { |work_schedule| work_schedule.business_calendar.api_name }
   field(:members) { |work_schedule| work_schedule.users.pluck(:api_name) }
   field(:workspace_api_name) { |work_schedule| work_schedule.business_calendar.workspace.api_name }
 end
  view :config_dependencies do
    association :users, blueprint: InstanceManagement::EntityDependencyBlueprint do |work_schedule, _options|
      work_schedule.users.map.each { |user| user&.im_dependency_root }
    end
    association :business_calendar, blueprint: InstanceManagement::EntityDependencyBlueprint
    transform InstanceManagement::DependencyTransformer
  end
end
