class BusinessCalendarBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :name, :description, :is_default, :time_zone
  end

  view :central_skeleton do
    fields  :holiday_data, :workspace_id, :version, :condition_data,  :deleted, :position, :created_by, :updated_by
    field :business_hours_data
    field :business_time_data_with_offset, name: :business_time_data
    transform ::BusinessCalendarTransformer
  end

  view :public_api do
    field :workspace_id, account_mode: :itsm
    field :workspace_ids, account_mode: :msp do |bc, _options|
      Array(bc.workspace_id)
    end
    field :service_desk_hours do |obj|
      obj.working_hours({ api_v2: true})
    end
    field :list_of_holidays do |obj|
      obj.holidays(nil, { api_v2: true})
    end
  end

  view :workload do
    fields :business_time_data, :holiday_data, :is_default, :name, :time_zone, :workspace_id
  end

  view :config_export do
    fields :business_time_data, :holiday_data, :name, :description, :time_zone, :is_default, :condition_data,  :deleted
    transform ::BusinessCalendarTransformer
  end

  view :config_dependencies do
    field :dependencies do |bc, _options|
      ::BusinessCalendarTransformer.new.transform_dependency(bc.attributes.with_indifferent_access, bc)
    end
    transform InstanceManagement::DependencyTransformer
  end

  view :basic do
    fields :id, :name
  end
end
