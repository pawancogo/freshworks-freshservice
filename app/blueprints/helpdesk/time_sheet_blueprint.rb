class Helpdesk::TimeSheetBlueprint < ApplicationBlueprint

  view :skeleton do
    fields :start_time, :timer_running, :billable, :time_spent, :workable_id, :workable_type, :user_id
    field :executed_at do
      |obj| obj.read_attribute(:executed_at)
    end
    field :it_task_id, name: :task_id
    field :workspace_id do |f|
      f&.workable&.workspace_id
    end
  end

  view :central_heavy_fields do
    fields :note, :start_time, :timer_running, :billable, :time_spent, :updated_at, :user_id
    field :it_task_id, name: :task_id
    field :custom_field_hash_v2, name: :custom_fields
    field :workspace_id do |f|
      f.workable.workspace_id
    end
    field :executed_at do
      |obj| obj.read_attribute(:executed_at)
    end
  end

  view :central_associations do
    association :user, blueprint: UserBlueprint, view: :associated_skeleton
    association :it_task, name: :task, blueprint: Itil::ItTaskBlueprint, view: :associated_skeleton
    association :workable, blueprint: -> (workable) { workable.blueprint }, view: :polymorphic_associated_skeleton
  end

   view :summary do #used this view for summary and detail in API V2
    include_view :skeleton
    field :note
    field :user_id, name: :agent_id
    field :time_spent do |obj|
      hours, minutes = obj.time_spent.divmod(60).first.divmod(60)
      format('%02d:%02d', hours, minutes)
    end
    field :it_task_id, name: :task_id do |obj|
      obj.it_task.try(:display_id)
    end
    field :custom_fields, name: :custom_fields
    excludes :workable_id, :workable_type, :user_id
  end

  view :time_entries_index_api do
    include_view :skeleton
    excludes :workable_id, :workable_type, :user_id
    fields :note, :id, :created_at, :updated_at
     field :user_id, name: :agent_id
     field :agent_name do |obj|
       obj.user.name
     end
     field :agent_email do |obj|
       obj.user.email
     end
     field :ticket_id do |obj|
       obj.try(:display_id) || obj.workable.display_id
     end
     field :time_spent do |obj|
       hours, minutes = obj.time_spent.divmod(60).first.divmod(60)
       format('%02d:%02d', hours, minutes)
     end
   end

  view :private_summary do
    include_view :summary
    field :time_spent do |obj|
      minutes, seconds = obj.time_spent.divmod(60)
      hours, minutes = minutes.divmod(60)
      format('%02d:%02d:%02d', hours, minutes, seconds)
    end
    association :user, blueprint: UserBlueprint, view: :support, name: :agent
    association :it_task, name: :task, blueprint: Itil::ItTaskBlueprint, view: :autocomplete, if: -> (obj, _options) { obj.task_id }
    field :it_task_id
  end

  view :private_index do
    include_view :skeleton
    field :note
    field :user_id, name: :agent_id
    field :time_spent do |obj|
      minutes, seconds = obj.time_spent.divmod(60)
      hours, minutes = minutes.divmod(60)
      format('%02d:%02d:%02d', hours, minutes, seconds)
    end
    association :user, blueprint: UserBlueprint, view: :support, name: :agent
    field :custom_fields
    field :it_task_id
    excludes :workable_id, :workable_type, :user_id, :task_id
  end
end

