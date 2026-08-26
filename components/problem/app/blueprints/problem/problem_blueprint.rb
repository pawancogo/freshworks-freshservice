class Problem::ProblemBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :subject, :display_id, :human_display_id, :due_by, :requester_id, :owner_id, :group_id, :deleted,
            :email_config_id, :import_id, :known_error, :department_id, :category, :sub_category, :item_category

    field :status_hash, name: :status
    field :impact_hash, name: :impact
    field :priority_hash, name: :priority
    field :associated_ci_count do |problem|
      problem.associated_assets.count
    end
    Itam::Cmdb::Request::ITEM_TYPE.each_key do |item_type|
      field "associated_#{item_type}_count".to_sym,
      if: -> (_field_name, _problem, options) { options[:itam_cmdb_request_item_type] == item_type } do |problem|
        problem.send('associated_itam_ci_count_by_type', item_type)
      end
    end
    field :change_id do |problem|
      problem.changes_attribute_for_getter
    end
    field :associated_ticket_count do |problem|
      # Archived tickets drop off `list_incidents` because their module-mapping
      # `primary_item_type` flips to `Helpdesk::ArchivedDB::Ticket` post-archival,
      # so we add the archived association count to keep the analytics total accurate.
      problem.list_incidents.visible.count + problem.archived_tickets.count
    end
    field :change_requested_at do |problem|
      problem.problem_state.change_requested_at
    end
    field :assigned_at do |problem|
      problem.problem_state.assigned_at
    end
    field :closed_at
    field :reopened_at do |problem|
      problem.problem_state.reopened_at
    end
    fields :workspace_id
  end

  view :ticket_associated_problem do
    include_view :associated_skeleton
    excludes :associated_ci_count, :associated_ticket_count, :change_requested_at, :assigned_at, :closed_at, :reopened_at, :id,
             :human_display_id, :import_id, :workspace_id
    fields :priority, :status, :impact
    field(:category) { |obj, _options| CustomFieldTransformer.unescape_html_string_for(obj.category) }
    field(:sub_category) { |obj, _options| CustomFieldTransformer.unescape_html_string_for(obj.sub_category) }
    field(:item_category) { |obj, _options| CustomFieldTransformer.unescape_html_string_for(obj.item_category) }
  end

  view :central_skeleton do
    fields :planned_start_date, :planned_end_date, :planned_effort, :planned_effort_in_minutes
    fields :business_calendar_id, :sla_policy_id
    fields :is_escalated, :sla_timer_stopped_at
    field :sla_status, if: -> (_obj, _options) { Account.current.problem_sla_policy_enabled? }
    field :resolution_time_by_bhrs, if: -> (_obj, _options) { Account.current.problem_sla_policy_enabled? } do |problem|
      # to_i in first condition returns 0 if resolution_time_by_bhrs is nil and in second condition returns nil if resolution_time_by_bhrs is nil
      problem.class::RESOLVED_STATUSES.include?(problem.status) ? problem.resolution_time_by_bhrs.to_i : problem.resolution_time_by_bhrs&.to_i
    end
	end

  view :central_heavy_fields do
    include_view :central_skeleton
    field :custom_field_hash_v2, name: :custom_fields
    fields :description, :requester_details, :problem_cause_desc, :problem_impact_desc, :problem_symptom_desc, :watcher_ids
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
    include_view :custom_global_values
  end

  view :custom_global_values do
    if ->(problem, _options) { problem.additional_data.present? }
      fields :custom_global_dropdowns_tags, :custom_global_dropdowns_values,
             :custom_global_paragraphs, :custom_global_boolean_tags
    end
  end

  view :polymorphic_associated_skeleton_extended do
    include_view :polymorphic_associated_skeleton
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
  end

  view :skeleton do
    #field :incidents_count do |problem|
     # problem.itil_tickets.count
    #end
  end

  view :workload_attributes do
    field :planned_start_date, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    field :planned_end_date, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    field :planned_effort, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
  end

  view :central_associations do
    association :requester, blueprint: UserBlueprint, view: :associated_skeleton
    association :owner, blueprint: UserBlueprint, view: :associated_skeleton
    association :group, blueprint: GroupBlueprint, view: :associated_skeleton
    association :department, blueprint: Itil::DepartmentBlueprint, view: :associated_skeleton
    association :change, blueprint: Change::ChangeBlueprint, view: :associated_skeleton do |obj|
      obj.list_changes(skip_multiple: true)
    end
    association :associated_changes, blueprint: Change::ChangeBlueprint, view: :associated_skeleton do |obj|
      obj.list_changes
    end
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :associated_skeleton
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association
  end

  view :public_api_index do
    include_view :workload_attributes
    field :display_id, name: :id
    field :owner_id, name: :agent_id
    field :description_html, name: :description
    field :description, name: :description_text
    association :config_items_from_non_archived_ws, name: :assets, blueprint: Asset::ConfigItemBlueprint, view: :pcr_public_api_show
    fields :requester_id, :subject, :group_id, :priority, :impact, :status, :due_by, :known_error, :department_id, :category, :sub_category,
           :item_category, :created_at, :updated_at, :workspace_id
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
  end

  view :private_api_index do
    field :subject do |obj|
      CGI.unescapeHTML(obj.subject)
    end
    include_view :public_api_index
    fields :human_display_id, :priority_name, :deleted, :impact_name, :workspace_id
    field(:status_name) { |obj, options| obj.status_name(true, options[:unescape_html]) }
    association :requester, blueprint: UserBlueprint, view: :requester_ticket_board, if: -> (_obj, options) { options[:include]&.include?('requester') }
  end

  view :common_api_show do
    # add those fields which are common to both public_api_show and private_api_show
    field :assoc_change_id, name: :associated_change
    field :custom_fields do |obj, options|
      obj.custom_field_hash_api_v2(type_cast_num_to_str: options[:type_cast_num_to_str])
    end
    field :planning_reason, name: :analysis_fields
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
  end

  view :public_api_show do
    include_view :common_api_show
    include_view :public_api_index
    field :workspace_id
    field :assoc_changes_ids, name: :associated_changes
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
  end

  view :private_api_show do
    include_view :common_api_show
    excludes :analysis_fields, :assets, :associated_change

    field :id, name: :problem_id
    include_view :private_api_index
    field(:total_time_spent) { |problem, _options| problem.time_tracked_hours }
    field(:timer_active_agents) { |problem, _options| problem.timer_active_agents }
    field :display_id

    field :unescaped_status_hash, name: :summary_status
    association :department, blueprint: Itil::DepartmentBlueprint, view: :private_api_show, if: -> (problem, _options) { problem.department }
    association :requester, blueprint: UserBlueprint, view: :itil_details_show, if: -> (_field_name, problem, options) { problem.requester_id.present? && options[:include]&.include?('requester') }
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api
    association :problem_state, name: :stats, blueprint: Problem::ProblemStateBlueprint, view: :private_api_show, if: -> (_problem, options) { options[:include]&.include?('stats') }
    field :resolution_time_taken, if: ->(_field_name, problem, _options) { problem.resolution_time_taken?(:problem) } do |problem|
      problem.resolution_hours_in_words
    end
    field :import_id
    field :associated_cis_and_services_ids, if: ->(_obj, _options) { Account.current.itam_powered_from_device42? }
  end

  view :table_ui_skeleton do
    fields :display_id, :id, :human_display_id, :department_id, :workspace_id
    field :profile_url, name: :hover_url
    field :priority, name: :priority_id
    field :subject, name: :ticket_subject
    field(:requester, if: ->(obj, options) { obj.field_selected? options, :requester }) { |obj| obj.requester.deactivated_name }
    field(:vip_user, if: ->(obj, options) { obj.field_selected? options, :requester }) { |obj| obj.requester&.vip_user }
    field :requester_id, if: ->(obj,options){obj.field_selected? options,:requester}
    field(:status, if: ->(obj, options) { obj.field_selected? options, :status }) { |obj, options| obj.status_name(options[:custom_translate]) }
    field :status, name: :status_id
    field :department_name, if: -> (obj,options){obj.field_selected? options, :department_name}
    field :priority_key, if: ->(obj,options){obj.field_selected? options,:priority}
    field :priority_name, if: ->(obj,options){obj.field_selected? options,:priority}, name: :priority
    field :owner_id, if: ->(obj,options){obj.field_selected? options,:assigned_to}, name: :agent_id
    field(:agent, if: ->(obj, options) { obj.field_selected? options, :assigned_to }) { |obj| obj.owner&.deactivated_name }
    field :group_id, if: ->(obj,options){obj.field_selected? options,:assigned_to}, name: :group_id
    field(:group, if: ->(obj,options){obj.field_selected? options,:assigned_to}){|obj| obj.group&.name}
    field :created_at, if: ->(obj,options){obj.field_selected? options,:created_at_date}, name: :created_at_date
    field :updated_at, if: ->(obj, options) { obj.field_selected? options, :updated_at }
    field :due_by, if: ->(obj,options){obj.field_selected? options,:due_date}, name: :due_date
    field :due_by, if: ->(obj, options) { obj.field_selected? options, :due_by }
    field :impact_name, if: ->(obj,options){obj.field_selected? options,:impact}, name: :impact
    field :planned_start_date, if: ->(obj, options) { obj.field_selected? options, :planned_start_date }
    field :planned_end_date, if: ->(obj, options) { obj.field_selected? options, :planned_end_date }
    field :planned_effort, if: ->(obj, options) { obj.field_selected? options, :planned_effort }
    field(:category, if: ->(obj, options) { obj.field_selected? options, :category }) do |obj, options|
      options[:custom_translate] ? CustomTranslate.label(obj.category) : obj.category
    end
    field(:sub_category, if: ->(obj, options) { obj.field_selected? options, :sub_category }) do |obj, options|
      options[:custom_translate] ? CustomTranslate.label(obj.sub_category) : obj.sub_category
    end
    field(:item_category, if: ->(obj, options) { obj.field_selected? options, :item_category }) do |obj, options|
      options[:custom_translate] ? CustomTranslate.label(obj.item_category) : obj.item_category
    end
    field :edit_privilege, name: :is_editable
    transform CustomFieldTransformer
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :private_api
  end

  view :adjacent_items_private do
    field :display_id
  end

  view :table_ui_private do
    include_view :workload_attributes
    field :display_id, name: :id
    field :owner_id, name: :agent_id
    fields :display_id, :human_display_id, :requester_id, :group_id, :department_id, :impact, :priority, :status, :due_by, :created_at, :updated_at, :deleted, :workspace_id
    field :subject do |obj|
      CGI.unescapeHTML(obj.subject)
    end
    field :description_html, name: :description
    field :description, name: :description_text
    field(:category) do |obj, options|
      options[:custom_translate] ? CustomTranslate.unescaped_label(obj.category) : obj.category && CGI.unescapeHTML(obj.category)
    end
    field(:sub_category) do |obj, options|
      options[:custom_translate] ? CustomTranslate.unescaped_label(obj.sub_category) : obj.sub_category && CGI.unescapeHTML(obj.sub_category)
    end
    field(:item_category) do |obj, options|
      options[:custom_translate] ? CustomTranslate.unescaped_label(obj.item_category) : obj.item_category && CGI.unescapeHTML(obj.item_category)
    end
    field :is_editable do |problem|
      User.current.privilege?(:edit_problems, problem)
    end
    field :custom_fields do |obj, options|
      obj.custom_field_hash_api(type_cast_num_to_str: options[:type_cast_num_to_str], unescape_html: options[:unescape_html], apply_translation: options[:custom_translate])
    end
    association :requester_only_fetch_name, name: :requester, blueprint: UserBlueprint, view: :requester_ticket_index, if: -> (_obj, options) { options[:include]&.include?('requester') }
    association :responder_fetch_selected_only, name: :agent, blueprint: UserBlueprint, view: :ticket_index, if: -> (_obj, options) { options[:include]&.include?('agent') }
    association :group, blueprint: GroupBlueprint, view: :basic, if: -> (_obj, options) { options[:include]&.include?('group') }
    association :department, blueprint: Itil::DepartmentBlueprint, view: :basic, if: -> (_obj, options) { options[:include]&.include?('department') }
    association :problem_status, blueprint: Itil::StatusBlueprint, view: :associated_skeleton, if: -> (_obj, options) { options[:include]&.include?('problem_status') }
  end

  # Used to list the problems to associate with.
  view :association_list do
    field :display_id, name: :id
    fields :human_display_id, :subject, :status, :workspace_id
    field(:status_name) { |obj, options| obj.status_name(true, options[:unescape_html]) }
  end

  # Used to list the associated problems.
  view :api_association do
    include_view :association_list
    fields :priority, :priority_name, :requester_id, :due_by, :created_at
    field :permissions, if: -> (_obj, _options) { User.current.present? } do |obj, _options|
      { can_detach_association: User.current.has_problem_permission?(obj) }
    end
  end

  view :gantt do
    fields :id, :display_id, :human_display_id, :subject, :status, :priority, :status_category, :planned_start_date, :planned_end_date, :due_by, :planned_effort, :workspace_id
    field :owner_id, name: :agent_id
    association :owner, blueprint: UserBlueprint, view: :people_filter, name: :agent, if: ->(obj, _options) { obj.owner_id.present? }
    field :is_editable do |problem|
      User.current.privilege?(:edit_problems, problem)
    end

    field :effort_per_day, if: ->(_field_name, _change, _options) { _options[:include_attrs]&.include?('effort_per_day') } do |entity, _options|
      _options[:effort_per_day_hash][entity.id]
    end
  end

  view :app_widget_data do
    include_view :basic
    fields :display_id, :subject
    field :requester_summary, name: :requester
    field :responder_summary, name: :responder
  end

  view :parent_autocomplete do
    include_view :basic
    field :human_display_id, name: :name
  end

  view :workflow_evaluator_view do
    fields :subject, :status, :status_name, :priority, :impact, :department_name, :due_by, :planned_effort
    field :human_display_id, name: :id
    field :description_html, name: :description
    association :owner, blueprint: UserBlueprint, view: :workflow_evaluator_user_basic_view, default: nil, name: :agent
    association :group, blueprint: GroupBlueprint, view: :workflow_evaluator_view, default: nil
    field :category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :item_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :sub_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :planned_start_date, datetime_format: ->(planned_start_date) { planned_start_date&.utc }
    field :planned_end_date, datetime_format: ->(planned_end_date) { planned_end_date&.utc }
    field :created_at, datetime_format: ->(created_at) { created_at&.utc }
    field :due_by, datetime_format: ->(due_by) { due_by&.utc }
    transform ProblemEvaluatorTransformer
  end
end
