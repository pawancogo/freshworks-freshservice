class Release::ReleaseBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :requester_id, :owner_id, :group_id, :department_id, :subject, :display_id, :human_display_id, :import_id,
      :category, :sub_category, :item_category, :planned_start_date, :planned_end_date, :work_start_date, :work_end_date,
      :deleted, :workspace_id
    field :status_hash, name: :status
    field :priority_hash, name: :priority
    field :release_type_hash, name: :release_type
    field :associated_ci_count do |release|
      release.associated_assets.count
    end
    Itam::Cmdb::Request::ITEM_TYPE.each_key do |item_type|
      field "associated_#{item_type}_count".to_sym,
      if: -> (_field_name, _release, options) { options[:itam_cmdb_request_item_type] == item_type } do |release|
        release.send('associated_itam_ci_count_by_type', item_type)
      end
    end
    field :approval_status_hash, name: :approval_status
    field :associated_change_count do |release|
      release.itil_changes.visible.count
    end
    field :email_config_id
  end

  view :skeleton do
    fields :assigned_at, :completed_at, :onhold_at, :inprogress_at, :incomplete_at
  end

  # To be used for pushing central specific payload
  view :central_skeleton do
    include_view :skeleton
    field :requester_details
    fields :planned_effort, :planned_effort_in_minutes, :watcher_ids
  end

  view :central_heavy_fields do
    fields :description, :description_html, :build_plan_description, :test_plan_description, :subject, :category,
           :sub_category, :item_category, :planned_start_date, :planned_end_date, :work_start_date, :work_end_date,
           :deleted, :priority_name, :assigned_at, :completed_at, :onhold_at, :inprogress_at, :incomplete_at, :watcher_ids,
           :updated_at, :owner_id, :group_id, :department_id, :workspace_id, :email_config_id, :planned_effort, :planned_effort_in_minutes,
           :requester_id, :requester_details
    field :release_type_hash, name: :release_type
    field :status_hash, name: :status
    field :priority_hash, name: :priority
    field :associated_ci_count do |release|
      release.associated_assets.count
    end
    field :associated_change_count do |release|
      release.itil_changes.visible.count
    end
    field :approval_status_hash, name: :approval_status
    include_view :custom_global_values
    field :custom_field_hash_v2, name: :custom_fields
    fields :release_association_fields, :trashed, :planned

    association :build_plan, blueprint: Itil::PlanningBlueprint, view: :associated_skeleton
    association :test_plan, blueprint: Itil::PlanningBlueprint, view: :associated_skeleton
  end

  view :custom_global_values do
    if ->(problem, _options) { problem.additional_data.present? }
      fields :custom_global_dropdowns_tags, :custom_global_dropdowns_values,
             :custom_global_paragraphs, :custom_global_boolean_tags
    end
  end

  view :adjacent_items_private do
    field :display_id
  end

  view :central_associations do
    association :requester, blueprint: UserBlueprint, view: :associated_skeleton
    association :owner, blueprint: UserBlueprint, view: :associated_skeleton
    association :group, blueprint: GroupBlueprint, view: :associated_skeleton
    association :department, blueprint: Itil::DepartmentBlueprint, view: :associated_skeleton
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :associated_skeleton
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association
  end

  view :release_search_count do
    include_view :association_search_fields
    fields :account_id, :subject, :display_id, :created_at, :updated_at, :deleted, :planned_start_date, :planned_end_date, :planned, :trashed
    fields :release_type, :department_id, :workspace_id, :requester_id, :group_id, :priority, :status, :owner_id, :watcher_ids
    fields :department_name, :workspace_name, :requester_name, :group_name, :priority_name, :status_name
    field :rel_type_name, name: :release_type_name
    field :completed_at, name: :completed_date
    field :planned_effort do |obj|
      obj.planned_effort_in_minutes
    end
    field :category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :sub_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :item_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
  end

  view :association_search_fields do
    field :associated_assets do |obj|
      obj.asset_details[:ids]
    end
    field :associated_assets_types do |obj|
      obj.asset_details[:type_ids]
    end
    field :associated_asset_managed_bys do |obj|
      obj.asset_details[:managed_by]
    end
    field :associated_asset_managed_by_groups do |obj|
      obj.asset_details[:managed_by_groups]
    end
  end

  view :public_api_index do
    field :display_id, name: :id
    field :owner_id, name: :agent_id
    field :description_html, name: :description
    field :description, name: :description_text
    association :config_items_from_non_archived_ws, name: :assets, blueprint: Asset::ConfigItemBlueprint, view: :pcr_public_api_show
    fields :group_id, :department_id, :subject, :category, :sub_category, :item_category, :planned_start_date, :planned_end_date,
      :status, :priority, :release_type, :work_start_date, :work_end_date, :created_at, :updated_at, :associated_change_ids, :workspace_id
    field :planned_effort, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
  end

  view :private_api_index do
    include_view :public_api_index
    field :subject do |obj|
      CGI.unescapeHTML(obj.subject)
    end
    fields :human_display_id, :display_id, :requester_id, :priority_name, :workspace_id, :deleted
    field(:status_name) { |obj, options| obj.status_name(true, options[:unescape_html]) }
  end

  view :common_api_show do
    # add those fields which are common to both public_api_show and private_api_show
    field :custom_fields do |obj, options|
      obj.custom_field_hash_api_v2(type_cast_num_to_str: options[:type_cast_num_to_str])
    end
    field :planning_reason, name: :planning_fields
  end

  view :public_api_show do
    include_view :common_api_show
    include_view :public_api_index
    field :workspace_id
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
  end

  view :private_api_show do
    include_view :common_api_show
    include_view :private_api_index

    field :unescaped_status_hash, name: :summary_status
    field :workspace_id
    field(:total_time_spent) { |release, _options| release.time_tracked_hours }
    field(:timer_active_agents) { |release, _options| release.timer_active_agents }
    field :id, name: :release_id

    association :department, blueprint: Itil::DepartmentBlueprint, view: :private_api_show, if: -> (obj, _options) { obj.department }
    association :requester, blueprint: UserBlueprint, view: :itil_details_show, if: -> (obj, options) { obj.requester_id.present? && options[:include]&.include?('requester') }
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api

    field :rel_type_name, name: :release_type_name
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
    field :associated_cis_and_services_ids, if: ->(_obj, _options) { Account.current.itam_powered_from_device42? }
  end

  view :public_api_index_stats do
    include_view :public_api_index
    association :release_state, name: :stats, blueprint: Release::ReleaseStatsBlueprint, view: :associated_skeleton
  end

  view :table_ui_skeleton do
    fields :display_id, :id, :human_display_id, :department_id, :workspace_id
    field :profile_url, name: :hover_url
    field :priority, name: :priority_id
    field(:requester, if: ->(obj, options) { obj.field_selected? options, :requester }) { |obj| obj.requester.deactivated_name }
    field(:vip_user, if: ->(obj, options) { obj.field_selected? options, :requester }) { |obj| obj.requester&.vip_user }
    field :requester_id, if: ->(obj,options){obj.field_selected? options,:requester}
    field :subject, name: :ticket_subject
    field(:status, if: ->(obj, options) { obj.field_selected? options, :status }) { |obj, options| obj.status_name(options[:custom_translate]) }
    field :status, name: :status_id
    field :rel_type_name, if: ->(obj, options){obj.field_selected? options,:release_type}, name: :release_type
    field :release_type,  name: :release_type_id
    field :department_name, if: -> (obj,options){obj.field_selected? options, :department_name}
    field :priority_key, if: ->(obj,options){obj.field_selected? options,:priority}
    field :priority_name, if: ->(obj,options){obj.field_selected? options,:priority}, name: :priority
    field :owner_id, if: ->(obj,options){obj.field_selected? options,:assigned_to}, name: :agent_id
    field(:agent, if: ->(obj, options) { obj.field_selected? options, :assigned_to }) { |obj| obj.owner&.deactivated_name }
    field :group_id, if: ->(obj,options){obj.field_selected? options,:assigned_to}, name: :group_id
    field(:group, if: ->(obj,options){obj.field_selected? options,:assigned_to}){|obj| obj.group&.name}
    field :planned_start_date, if: ->(obj,options){obj.field_selected? options,:planned_start_date}
    field :planned_end_date, if: ->(obj,options){obj.field_selected? options,:planned_end_date}
    field :planned_effort, if: ->(obj, options) { obj.field_selected? options, :planned_effort }
    field :created_at, if: ->(obj,options){obj.field_selected? options,:created_at_date}, name: :created_at_date
    field :updated_at, if: ->(obj, options) { obj.field_selected? options, :updated_at }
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

  view :table_ui_private do
    field :display_id, name: :id
    field :owner_id, name: :agent_id
    fields :display_id, :human_display_id, :requester_id, :group_id, :department_id, :priority, :status, :created_at, :updated_at, :deleted, :release_type, :workspace_id, :planned_start_date, :planned_end_date
    field :rel_type_name, name: :release_type_name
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
    field :is_editable do |release|
      User.current.privilege?(:edit_releases, release)
    end
    field :custom_fields do |obj, options|
      obj.custom_field_hash_api(type_cast_num_to_str: options[:type_cast_num_to_str], unescape_html: options[:unescape_html], apply_translation: options[:custom_translate])
    end
    association :requester_only_fetch_name, name: :requester, blueprint: UserBlueprint, view: :requester_ticket_index, if: -> (_obj, options) { options[:include]&.include?('requester') }
    association :responder_fetch_selected_only, name: :agent, blueprint: UserBlueprint, view: :ticket_index, if: -> (_obj, options) { options[:include]&.include?('agent') }
    association :group, blueprint: GroupBlueprint, view: :basic, if: -> (_obj, options) { options[:include]&.include?('group') }
    association :department, blueprint: Itil::DepartmentBlueprint, view: :basic, if: -> (_obj, options) { options[:include]&.include?('department') }
    association :release_status, blueprint: Itil::StatusBlueprint, view: :associated_skeleton, if: -> (_obj, options) { options[:include]&.include?('release_status') }
    field :planned_effort, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
  end

  view :polymorphic_associated_skeleton_extended do
    include_view :polymorphic_associated_skeleton
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
  end

  view :gantt do
    fields :id, :display_id, :human_display_id, :subject, :status, :priority, :status_category, :planned_start_date, :planned_end_date, :planned_effort, :workspace_id
    field :owner_id, name: :agent_id
    association :owner, blueprint: UserBlueprint, view: :people_filter, name: :agent, if: ->(obj, _options) { obj.owner_id.present? }
    field :is_editable do |release|
      User.current.privilege?(:edit_releases, release)
    end

    field :effort_per_day, if: ->(_field_name, _change, _options) { _options[:include_attrs]&.include?('effort_per_day') } do |entity, _options|
      _options[:effort_per_day_hash][entity.id]
    end
  end

  view :parent_autocomplete do
    include_view :basic
    field :human_display_id, name: :name
  end

  # Used to list the releases to associate with.
  view :association_list do
    field :display_id, name: :id
    fields :human_display_id, :subject, :status, :workspace_id
    field(:status_name) { |obj, options| obj.status_name(true, options[:unescape_html]) }
  end

  view :api_association do
    include_view :association_list
    fields :priority, :priority_name, :requester_id, :created_at, :release_type
    field :rel_type_name, name: :release_type_name
    field :permissions, if: -> (_obj, _options) { User.current.present? } do |obj, _options|
      { can_detach_association: User.current.has_release_permission?(obj) }
    end
  end

  view :app_widget_data do
    include_view :basic
    fields :display_id, :subject
    field :requester_summary, name: :requester
    field :responder_summary, name: :responder
  end

  view :workflow_evaluator_view do
    field :human_display_id, name: :id
    fields :subject, :planned_effort, :status, :status_name, :department_name, :priority, :type, :planned_start_date, :planned_end_date, :created_at
    field :description_html, name: :description
    association :owner, blueprint: UserBlueprint, view: :workflow_evaluator_user_basic_view, default: nil, name: :agent
    association :group, blueprint: GroupBlueprint, view: :workflow_evaluator_view, default: nil
    field :category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :item_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :sub_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :planned_start_date, datetime_format: ->(planned_start_date) { planned_start_date&.utc }
    field :planned_end_date, datetime_format: ->(planned_end_date) { planned_end_date&.utc }
    field :created_at, datetime_format: ->(created_at) { created_at&.utc }
    transform ReleaseEvaluatorTransformer
  end
end
