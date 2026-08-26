# frozen_string_literal: true
class Itil::ItTaskBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :display_id, :human_display_id, :title, :taskable_id, :taskable_display_id, :taskable_type, :deleted, :notify_before
    field :status_hash, name: :status
    fields :is_dependent_task, :has_dependent_tasks
    field :task_type, if: -> (obj, _options) { obj.journey_task? }
    %i[resolved planned state parent_id parent_owner_id parent_group_id
       parent_status_id parent_workspace_id].each do |field_name|
      field field_name, if: ->(_obj, _options) { Itil::ItTask.search_migration_enabled? }
    end
    field :entity_type_for_search, name: :entity_type, if: ->(_obj, _options) { Itil::ItTask.search_migration_enabled? }
    field :start_date, datetime_format: ->(start_date) { start_date&.utc }, if: ->(_obj, _options) { Itil::ItTask.search_migration_enabled? }
  end

  view :central_heavy_fields do
    include_view :central_task_state_fields
    fields :description, :title, :group_id, :owner_id, :closed_at, :due_date, :deleted, :notify_before, :workspace_id
    field :status_hash, name: :status
    field :resolution_time_by_bhrs, name: :completion_time_bhrs
    field :custom_field_hash_v2, name: :custom_fields
    fields :planned_start_date, :planned_end_date, :planned_effort, :planned_effort_in_minutes, :stack_rank
    # Custom description field that converts HTML to plain text for search
    field :description_text, if: ->(_obj, _options) { Itil::ItTask.search_migration_enabled? }
  end

  view :skeleton do
    field :user_id
  end

  view :central_associations do
    association :taskable, blueprint: -> (taskable) { taskable.blueprint }, view: :polymorphic_associated_skeleton_extended
    association :owner, blueprint: UserBlueprint, view: :associated_skeleton
    association :group, blueprint: GroupBlueprint, view: :associated_skeleton
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association
    association :itil_task_additional_data, blueprint: Itil::ItTaskAdditionalDataBlueprint, view: :associate_skeleton
  end

  view :summary do
    include_view :workload_attributes
    field :display_id, name: :id
    field :owner_id, name: :agent_id
    fields :status, :due_date, :notify_before, :title, :description, :created_at, :updated_at, :closed_at, :group_id, :deleted, :workspace_id
    field :custom_fields, if: ->(obj, _options) { obj.custom_fields? }
    field :stack_rank, if: ->(obj, _options) { obj.render_stack_rank? }
  end

  view :workload_attributes do
    field :planned_start_date, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    field :planned_end_date, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    field :planned_effort, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
  end

  view :private_api_index do
    include_view :summary
    fields :human_display_id, :owner_id, :taskable_display_id, :taskable_type, :user_id, :task_due_status, :status_ola_timer, :workspace_id
    field :owner_info, name: :agent
    field(:title) { |obj, _options| CGI.unescapeHTML(obj.title) }
    association :group, blueprint: GroupBlueprint, view: :basic
    field :taskable_id, name: :ticket_id, if: -> (_obj, _options) { _obj.taskable_type == 'Helpdesk::Ticket' }
    field :added_to_google_calendar?, name: :add_to_google, if: -> (_obj, options) { options[:gcalendar] }
    # Will use the UserBlueprint once n+1 issue is fixed in contact_field
    # association :owner, blueprint: UserBlueprint, view: :user_info, name: :agent
    excludes :agent_id, :display_id, :notify_before
    field :translated_status_name, name: :status_name
    field :ola_timer_stopped_at, name: :ola_stopped_at
    field :is_editable do |it_task|
      it_task.editable?(User.current.memoised_agent_group_ids)
    end
  end

  view :private_api_show do
    include_view :private_api_index
    fields :notify_before, :description
    association :group, blueprint: GroupBlueprint, view: :basic
    association :owner, blueprint: UserBlueprint, view: :support, name: :agent
    association :taskable, blueprint: -> (taskable) { taskable.blueprint }, view: :skeleton, if: -> (_obj, options) { options[:include_taskable] }
    field :added_to_google_calendar?, name: :add_to_google, if: -> (_obj, options) { options[:gcalendar] }
    field :archived_ticket?, name: :archived, if: ->(obj, _options) { Account.current.ticket_archival? && TicketConstants::TICKET_MODELS.include?(obj.taskable_type) }
  end

  view :journey_api_show do
    include_view :private_api_show
    excludes :status_ola_timer
    field :id, name: :id
    field :display_id
    field :custom_fields, if: ->(obj, _options) { obj.custom_fields? } do |obj, options|
      if options[:view_type] == :not_expanded
        obj.custom_field
      else
        options[:task_custom_fields].blank? ? obj.custom_field_simple_hash : options[:task_custom_fields][obj.id]
      end
    end
    field :additional_data do |obj, _options|
      obj.itil_task_additional_data&.service_items_response_hash(_options[:view_type])
    end
  end

  view :journey_support_api_show do
    include_view :journey_api_show
    field :taskable_id
    field :task_type
    field :taskable_display_id
  end

  view :journey_guest_api_show do
    include_view :journey_support_api_show
    excludes :is_editable
  end

  view :autocomplete do
    fields :human_display_id, :title, :owner_id
    field :display_id, name: :id
  end

  view :gantt do
    fields :id, :display_id, :human_display_id, :title, :status, :status_category, :owner_id, :taskable_id, :taskable_display_id, :taskable_type, :planned_start_date, :planned_end_date, :due_date, :planned_effort, :workspace_id
    field :translated_status_name, name: :status_name
    association :owner, blueprint: UserBlueprint, view: :people_filter, if: -> (_obj, _options) { _obj.owner_id.present? }
    field :is_editable do |it_task, _options|
      it_task.editable?(_options[:group_ids])
    end

    field :effort_per_day, if: ->(_field_name, _change, _options) { _options[:include_attrs]&.include?('effort_per_day') } do |entity, _options|
      _options[:effort_per_day_hash][entity.id]
    end
  end

  view :table_ui_private do
    field :display_id, name: :id
    fields :title, :due_date, :created_at, :planned_start_date, :planned_end_date, :planned_effort, :owner_id, :group_id, :human_display_id, :status, :taskable_type, :taskable_display_id, :workspace_id
    field :translated_status_name, name: :status_name
    field :owner_info, if: ->(_obj, options) { options[:include]&.include?(:assigned_to) }, name: :agent
    field :taskable_human_display_id, if: ->(_obj, options) { options[:include]&.include?(:parent_id) }
    association :group, blueprint: GroupBlueprint, view: :basic, if: ->(_obj, options) { options[:include]&.include?(:assigned_to) }
    field :is_editable do |it_task, _options|
      it_task.editable?(User.current.memoised_agent_group_ids)
    end
  end

  view :central_task_state_fields do
    field :ola_timer_stopped, if: ->(_obj, _options) { Itil::ItTask.search_migration_enabled? } do |obj, _options|
      obj.task_state&.ola_timer_stopped
    end
    field :ola_timer_stopped_at do |obj|
      obj.task_state&.ola_timer_stopped_at&.utc
    end
  end

  view :time_tracking_workable_association do
    fields :human_display_id, :title, :id
  end

  view :workflow_evaluator_view do
    fields :id, :display_id, :human_display_id, :status, :due_date, :notify_before, :workspace_id, :title, :description, :stack_rank, :planned_effort
    field :taskable_type do |it_task, _options|
      it_task.taskable_type.demodulize.downcase
    end
    association :owner, blueprint: UserBlueprint, view: :workflow_evaluator_user_basic_view, default: nil, name: :agent
    association :group, blueprint: GroupBlueprint, view: :workflow_evaluator_view, default: nil
    field :planned_start_date, datetime_format: ->(planned_start_date) { planned_start_date&.utc }
    field :planned_end_date, datetime_format: ->(planned_end_date) { planned_end_date&.utc }
    field :start_date, datetime_format: ->(start_date) { start_date&.utc }
    transform TaskEvaluatorTransformer
  end
end
