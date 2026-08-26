# frozen_string_literal: true
module Task
  module TaskFiltersTestHelperMethods
    def create_task_filter(filter_params = {})
      params = {
        filter_name: filter_params[:filter_name] || Faker::Lorem.characters(number: 5),
        data_hash: filter_params[:query_hash] || default_task_filter_query_params,
        wf_model: 'Itil::ItTask'
      }
      task_filter = Task::Filters::CustomTaskFilter.deserialize_from_params(params)
      task_filter.visibility = { visibility: filter_params[:visibility] || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        user_id: filter_params[:user_id] || @agent.id,
        group_id: filter_params[:group_id] || nil
      }
      task_filter.workspace_id = filter_params[:workspace_id] || nil
      task_filter.save!
      task_filter
    end

    def default_task_filter_query_params(params = {})
      taskable_field_value = params[:taskable_type] || 0
      filter_conditions = [
        { 'condition' => 'taskable_type', 'operator' => 'is_in', 'type' => 'default', 'value' => [taskable_field_value.to_s] },
        { 'condition' => 'owner_id', 'operator' => 'is_in', 'type' => 'default', 'value' => ['0'] },
        { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'type' => 'default', 'value' => 'six_months'}
      ]
      filter_conditions.concat(params[:query_hash]) if params[:query_hash]
      filter_conditions
    end
  end
end
