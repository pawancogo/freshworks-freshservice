class Change::ChangeBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :requester_id, :owner_id, :group_id, :release_id, :department_id, :project_id, :display_id, :human_display_id, 
      :subject, :deleted, :category, :sub_category, :item_category, :planned_start_date, :planned_end_date,
      :import_id, :requester_name, :workspace_id

    field :status_hash, name: :status
    field :priority_hash, name: :priority
    field :impact_hash, name: :impact
    field :risk_hash, name: :risk
    field :change_type_hash, name: :change_type
    field :approval_status do |change, options|
      {
        id: change.approval_status,
        name: Itil::Approval.translate_status_by_key(change.approval_status)
      }
    end
    field :associated_problem_count do |change|
      change.list_problems.visible.count
    end
    field :associated_incident_count do |change|
      change.list_incidents.visible.count
    end
    field :associated_change_caused_count do |change|
          change.list_incidents_caused.visible.count
    end
    field :associated_ci_count do |change|
      change.associated_assets.count
    end
    Itam::Cmdb::Request::ITEM_TYPE.each_key do |item_type|
      field "associated_#{item_type}_count".to_sym,
      if: -> (_field_name, _change, options) { options[:itam_cmdb_request_item_type] == item_type } do |change|
        change.send('associated_itam_ci_count_by_type', item_type)
      end
    end
  end

  view :ticket_associated_change do
    include_view :associated_skeleton
    excludes :associated_problem_count, :associated_incident_count, :associated_change_caused_count, :associated_ci_count, :id,
             :human_display_id, :project_id, :import_id, :requester_name, :workspace_id
    fields :priority, :impact, :status, :risk, :change_type, :approval_status, :cc_email, :email_config_id
    field(:category) { |obj, _options| CustomFieldTransformer.unescape_html_string_for(obj.category) }
    field(:sub_category) { |obj, _options| CustomFieldTransformer.unescape_html_string_for(obj.sub_category) }
    field(:item_category) { |obj, _options| CustomFieldTransformer.unescape_html_string_for(obj.item_category) }
  end

  view :skeleton do
    fields :closed_at, :planning_at, :assigned_at, :approval_at, :pending_release_at, :pending_review_at,
      :resolution_time_by_bhrs, :approval_status_updated_at
  end

  view :adjacent_items_private do
    field :display_id
  end

  view :table_ui_private do
    field :display_id, name: :id
    field :owner_id, name: :agent_id
    fields :display_id, :human_display_id, :requester_id, :risk, :approval_status, :change_window_id, :group_id, :department_id, :impact,
           :priority, :status, :created_at, :updated_at, :deleted, :change_type, :planned_start_date, :planned_end_date, :workspace_id, :description_text
    field :subject do |obj|
      CGI.unescapeHTML(obj.subject)
    end
    field :description_html, name: :description
    field(:category) do |obj, options|
      options[:custom_translate] ? CustomTranslate.unescaped_label(obj.category) : obj.category && CGI.unescapeHTML(obj.category)
    end
    field(:sub_category) do |obj, options|
      options[:custom_translate] ? CustomTranslate.unescaped_label(obj.sub_category) : obj.sub_category && CGI.unescapeHTML(obj.sub_category)
    end
    field(:item_category) do |obj, options|
      options[:custom_translate] ? CustomTranslate.unescaped_label(obj.item_category) : obj.item_category && CGI.unescapeHTML(obj.item_category)
    end
    field :is_editable do |change|
      User.current.privilege?(:edit_changes, change)
    end
    field :custom_fields do |obj, options|
      obj.custom_field_hash_api(type_cast_num_to_str: options[:type_cast_num_to_str], unescape_html: options[:unescape_html], apply_translation: options[:custom_translate], selected_columns: options[:selected_columns] || [])
    end
    association :requester_only_fetch_name, name: :requester, blueprint: UserBlueprint, view: :requester_ticket_index, if: -> (_obj, options) { options[:include]&.include?('requester') }
    association :responder_fetch_selected_only, name: :agent, blueprint: UserBlueprint, view: :ticket_index, if: -> (_obj, options) { options[:include]&.include?('agent') }
    association :group, blueprint: GroupBlueprint, view: :basic, if: -> (_obj, options) { options[:include]&.include?('group') }
    association :department, blueprint: Itil::DepartmentBlueprint, view: :basic, if: -> (_obj, options) { options[:include]&.include?('department') }
    association :change_status, blueprint: Itil::StatusBlueprint, view: :associated_skeleton, if: -> (_obj, options) { options[:include]&.include?('change_status') }
    association :change_window, blueprint: Change::ChangeWindowBlueprint, view: :change_private_api, name: :maintenance_window, if: -> (_obj, options) { options[:include]&.include?('change_window') }
    field :planned_effort, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    field :due_by, if: -> (_field_name, change, _options) { change.sla_service.sla_enabled_for_self? }
  end

  view :initiating_change_preview do
    include_view  :table_ui_private
    field(:priority_name) { |obj, options| obj.priority_name(options[:unescape_html]) }
    field(:status_name) { |obj, options| obj.status_name(false, options[:unescape_html]) }
    field :associated_problem_count do |change|
      change.list_problems.visible.count
    end
    field :associated_incident_count do |change|
      change.list_incidents.visible.count
    end

    excludes :custom_fields, :responder_fetch_selected_only, :group, :department, :change_status, :change_window
  end

  # To be used for pushing central specific payload
  view :central_skeleton do
    include_view :skeleton
    fields :change_window_id, :requester_details, :project_id, :watcher_ids
    fields :planned_effort, :planned_effort_in_minutes
    fields :due_by, :is_escalated, :business_calendar_id, :sla_policy_id, :sla_timer_stopped_at
    field :sla_status, if: ->(_field_name, change, _options) { change.sla_service.sla_enabled_for_self? }
    field :resolution_time_by_bhrs do |change|
      # to_i in first condition returns 0 if resolution_time_by_bhrs is nil and in second condition returns nil if resolution_time_by_bhrs is nil
      ::Itil::ChangeConstants::RESOLVED_STATUSES.include?(change.status) ? change.resolution_time_by_bhrs.to_i : change.resolution_time_by_bhrs&.to_i
    end
    field :resolution_time_taken, if: ->(_field_name, change, _options) { change.resolution_time_taken?(:change) } do |change|
      change.resolution_hours_in_words
    end
  end

  view :central_heavy_fields do
    fields :description, :description_html, :backout_plan_description, :change_impact_description, :change_plan_description, :change_reason_description
    include_view :custom_global_values
    include_view :multiselect_and_lookup_hash
    field :custom_multi_select_dropdown_with_tags do |change|
      change.multi_select_hash[:ids]
    end
    field :custom_multi_select_and_lookup_dropdowns do |change|
      change.multi_select_hash[:values]
    end
    field :custom_field_hash_v2, name: :custom_fields
    field :custom_planning_field_hash, name: :custom_planning_fields
    field :custom_multi_select_dropdowns_field_ids do |obj|
      obj.multi_select_hash[:filled_field_ids]
    end
    field :lookup_field_values_hash
    include_view :central_skeleton
    association :change_reason, blueprint: Itil::PlanningBlueprint, view: :central_skeleton
    association :change_impact, blueprint: Itil::PlanningBlueprint, view: :central_skeleton
    association :change_plan, blueprint: Itil::PlanningBlueprint, view: :central_skeleton
    association :backout_plan, blueprint: Itil::PlanningBlueprint, view: :central_skeleton
    association :change_review, blueprint: Itil::PlanningBlueprint, view: :central_skeleton
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
    fields :change_association_fields, :planned, :change_window_name, :requester_location_name, :trashed, :wf_event_id
  end

  view :custom_global_values do
    if ->(change, _options) { change.additional_data.present? }
      fields :custom_global_dropdowns_tags, :custom_global_dropdowns_values,
            :custom_global_paragraphs, :custom_global_boolean_tags
    end
  end

  view :multiselect_and_lookup_hash do
    field :custom_multi_select_dropdown_tags do |obj|
      obj.ms_and_lookup_hash[:ms_ids]
    end
    field :custom_multi_select_dropdowns do |obj|
      obj.ms_and_lookup_hash[:ms_values]
    end
    field :custom_lookup_tags do |obj|
      obj.ms_and_lookup_hash[:lookup_ids]
    end
    field :custom_lookup_values do |obj|
      obj.ms_and_lookup_hash[:lookup_values]
    end
  end

  view :central_associations do
    association :requester, blueprint: UserBlueprint, view: :associated_skeleton
    association :owner, blueprint: UserBlueprint, view: :associated_skeleton
    association :group, blueprint: GroupBlueprint, view: :associated_skeleton
    association :department, blueprint: Itil::DepartmentBlueprint, view: :associated_skeleton
    association :release, blueprint: Release::ReleaseBlueprint, view: :associated_skeleton
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :associated_skeleton
    association :change_window, blueprint: Change::ChangeWindowBlueprint, view: :marketplace_serverless_data, name: :maintenance_window
    association :blackout_window, blueprint: Change::ChangeWindowBlueprint, view: :marketplace_serverless_data, name: :blackout_window
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association
  end

  view :change_search_count do
    include_view :association_search_fields
    fields :workspace_id, :account_id, :created_at, :deleted, :department_id, :group_id, :owner_id, :requester_id, :status, :approval_status, :impact, :risk
    fields :priority, :change_type, :planned_start_date, :planned_end_date, :planned, :watcher_ids, :requester_name, :group_name, :priority_name, :impact_name, :status_name
    fields :change_type_name, :approval_status_name, :department_name, :updated_at, :subject, :workspace_name, :display_id, :change_window_id, :change_window_name
    fields :due_by, :requester_location_name, :trashed
    field :risk_type, name: :risk_name
    field :closed_at, name: :closed_date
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
    field :services do |obj|
      obj.services_details[:ids]
    end
    field :services_types do |obj|
      obj.services_details[:type_ids]
    end
    field :services_managed_bys do |obj|
      obj.services_details[:managed_by]
    end
    field :services_managed_by_groups do |obj|
      obj.services_details[:managed_by_groups]
    end
    field :associated_itam_ci_managed_by_groups do |obj|
      obj.config_item_details[:itam_managed_by_groups]
    end
    field :associated_itam_ci_managed_bys do |obj|
      obj.config_item_details[:itam_managed_bys]
    end
    field :associated_itam_asset_types do |obj|
      obj.config_item_details[:itam_assets_types]
    end
    field :associated_itam_device_types do |obj|
      obj.config_item_details[:itam_devices_types]
    end
    field :associated_itam_device_physicalsubtypes do |obj|
      obj.config_item_details[:itam_device_physicalsubtypes]
    end
    field :associated_itam_device_virtualsubtypes do |obj|
      obj.config_item_details[:itam_device_virtualsubtypes]
    end
    field :associated_itam_resource_types do |obj|
      obj.config_item_details[:itam_resources_types]
    end
    field :associated_itam_assets do |obj|
      obj.config_item_details[:itam_assets]
    end
    field :associated_itam_devices do |obj|
      obj.config_item_details[:itam_devices]
    end
    field :associated_itam_resources do |obj|
      obj.config_item_details[:itam_resources]
    end
    field :impacted_itam_services_managed_by_groups do |obj|
      obj.config_item_details[:itam_services_managed_by_groups]
    end
    field :impacted_itam_services_managed_bys do |obj|
      obj.config_item_details[:itam_services_managed_bys]
    end
    field :impacted_itam_business_services_types do |obj|
      obj.config_item_details[:itam_business_services_types]
    end
    field :impacted_itam_business_services do |obj|
      obj.config_item_details[:itam_business_services]
    end
    fields :requester_requester_group_ids, :requester_location_id
    field :requester_dept_ids do |obj|
      obj.requester_department_ids
    end
    field :requester_vip do |obj|
      obj.requester.vip_user
    end
  end

  view :common_change_fields do
    # this view contains those fields which are common to index, show and change_template_api.
    field :owner_id, name: :agent_id
    fields :group_id, :priority, :impact, :status, :risk, :change_type, :planned_start_date,
           :planned_end_date, :subject, :department_id, :category, :sub_category, :item_category
    field :description_html, name: :description
    field :planned_effort, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    field :custom_fields do |obj, options|
      obj.custom_field_hash_api_v2(type_cast_num_to_str: options[:type_cast_num_to_str], ember_source: options[:ember_source])
    end
  end

  view :public_api_index do
    field :description, name: :description_text
    field :display_id, name: :id
    field :due_by, if: -> (_field_name, change, _options) { change.sla_service.sla_enabled_for_self? }
    fields :requester_id, :approval_status, :change_window_id, :created_at, :updated_at, :workspace_id
    include_view :common_change_fields
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
    association :change_window, blueprint: Change::ChangeWindowBlueprint, view: :change_public_api, name: :maintenance_window
    association :blackout_window, blueprint: Change::ChangeWindowBlueprint, view: :change_public_api, name: :blackout_window
    association :config_items_from_non_archived_ws, name: :assets, blueprint: Asset::ConfigItemBlueprint, view: :pcr_public_api_show
    association :config_service_items_from_non_archived_ws, name: :impacted_services, blueprint: Asset::ConfigItemBlueprint, view: :pcr_public_api_show
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
  end

  view :private_api_index do
    include_view :public_api_index
    excludes :custom_fields
    field :subject do |obj|
      CGI.unescapeHTML(obj.subject)
    end
    fields :human_display_id, :impact_name, :deleted, :display_id, :release_id, :workspace_id
    association :requester, blueprint: UserBlueprint, view: :requester_ticket_board, if: -> (_obj, options) { options[:include]&.include?('requester') }
    field(:status_name) { |obj, options| obj.status_name(false, options[:unescape_html]) }
    field(:priority_name) { |obj, options| obj.priority_name(options[:unescape_html]) }
    association :change_window, blueprint: Change::ChangeWindowBlueprint, view: :private_ember_maintenance_window, name: :maintenance_window, if: -> (change, _options) { change.change_window }
    association :release, blueprint: Release::ReleaseBlueprint, view: :api_association, name: :release, if: -> (obj, _options) { obj.release&.from_non_archived_ws }
  end

  view :common_api_show do
    # add those fields which are common to both public_api_show and private_api_show
    field :custom_fields do |obj, options|
      obj.custom_field_hash_api_v2(type_cast_num_to_str: options[:type_cast_num_to_str])
    end
    field :planning_reason, name: :planning_fields
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
  end

  # Used to list the changes to associate with.
  view :association_list do
    field :display_id, name: :id
    fields :human_display_id, :subject, :status, :workspace_id
    field(:status_name) { |obj, options| obj.status_name(true, options[:unescape_html]) }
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
    include_view :private_mkp_data_api

    excludes :planning_fields, :impacted_services, :assets
    field :id, name: :change_id
    field(:shared_attachment_ids) { nil }
    field :unescaped_status_hash, name: :summary_status
    field(:total_time_spent) { |change, _options| change.time_tracked_hours }
    field(:timer_active_agents) { |change, _options| change.timer_active_agents }
    fields :state_flow_id, :state_traversal
    field :custom_fields do |obj, options|
      obj.custom_field_hash_api_v2(type_cast_num_to_str: options[:type_cast_num_to_str], ember_source: options[:ember_source], unescape_ms_field_choice: false)
    end
    field :cab_meeting_ids do |obj|
      obj.cab_agenda.pluck(:change_window_id)
    end
    field :force_authenticated do |_change, options|
      options[:force_auth]
    end
    field :resolution_time_taken, if: ->(_field_name, obj, _options) { obj.resolution_time_taken?(:change) } do |obj|
      obj.resolution_hours_in_words
    end
    association :department, blueprint: Itil::DepartmentBlueprint, view: :private_api_show, if: -> (change, _options) { change.department }
    association :change_state, name: :stats, blueprint: Change::ApiChangeStatsBlueprint, view: :private_change_show, if: -> (_change, options) { options[:include]&.include?('stats') }
    association :requester, blueprint: UserBlueprint, view: :private_ember_mkp_api, if: -> (change, options) { change.requester_id.present? && options[:include]&.include?('requester') }
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api
    field :associated_cis_and_services_ids, if: ->(_obj, _options) { Account.current.itam_powered_from_device42? }
  end

  view :private_mkp_data_api do
    fields :is_escalated, :business_calendar_id, :sla_policy_id, :trashed, :cc_email, :email_config_id,
      :wf_event_id, :planned, :project_id, :manual_dueby, :import_id, :escalation_level, :approval_type,
      :assoc_release_id, :group_name, :owner_name
    field :associated_assets, name: :assoc_assets
  end

  view :change_template_api do
    include_view :common_change_fields
    field :workspace_id
    field :department_name
    field :custom_fields do |obj, options|
      obj.custom_field_hash_api_v2(type_cast_num_to_str: options[:type_cast_num_to_str], ember_source: options[:ember_source], unescape_ms_field_choice: false)
    end
  end

  view :public_api_index_stats do
    include_view :public_api_show
    association :change_state, name: :stats, blueprint: Change::ApiChangeStatsBlueprint, view: :associated_skeleton
  end

  view :summary do
    fields :human_display_id, :subject, :id, :display_id
    field :created_at do |change|
      change.created_at.strftime(Account.current.date_type(:short_day))
    end
    association :requester, blueprint: UserBlueprint, view: :summary
  end

  view :table_ui_skeleton do
    fields :display_id, :id, :human_display_id, :department_id, :workspace_id
    field :priority, name: :priority_id
    field :profile_url, name: :hover_url
    field(:requester, if: ->(obj, options) { obj.field_selected? options, :requester }) { |obj| obj.requester.deactivated_name }
    field(:vip_user, if: ->(obj, options) { obj.field_selected? options, :requester }) { |obj| obj.requester&.vip_user }
    field :requester_id, if: ->(obj,options){obj.field_selected? options,:requester}
    field :subject, name: :ticket_subject
    field(:status, if: ->(obj, options) { obj.field_selected? options, :status }) { |obj, options| obj.status_name(options[:custom_translate]) }
    field :status, name: :status_id
    field(:change_type, if: ->(obj, options) { obj.field_selected? options, :change_type }) do |obj, options|
      options[:custom_translate] ? CustomTranslate.label(obj.change_type_name) : obj.change_type_name
    end
    field :change_type,  name: :change_type_id
    field :department_name, if: -> (obj,options){obj.field_selected? options, :department_name}
    field :priority_key, if: ->(obj,options){obj.field_selected? options,:priority}
    field :priority_name, if: ->(obj,options){obj.field_selected? options,:priority}, name: :priority
    field :owner_id, if: ->(obj,options){obj.field_selected? options,:assigned_to}, name: :agent_id
    field(:agent, if: ->(obj, options) { obj.field_selected? options, :assigned_to }) { |obj| obj.owner&.deactivated_name }
    field :group_id, if: ->(obj,options){obj.field_selected? options,:assigned_to}, name: :group_id
    field(:group, if: ->(obj,options){obj.field_selected? options,:assigned_to}){|obj| obj.group&.name}
    field :impact_name, if: ->(obj,options){obj.field_selected? options,:impact}, name: :impact
    field :risk_type, if: ->(obj,options){obj.field_selected? options,:risk}, name: :risk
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
    field :approval_status_name, if: ->(obj, options) { obj.field_selected? options, :status_approval }, name: :status_approval
    field :edit_privilege, name: :is_editable
    transform CustomFieldTransformer
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :private_api
  end

  view :approval_public_page do
    fields :planned_start_date, :planned_end_date
    field :planned_effort, if: ->(obj, options)  { obj.field_selected? options, :planned_effort }
    field :requester do |obj|
      obj.actual_requester&.email
    end
    field :status_name, name: :status
    field :priority_name, name: :priority
    field :impact_name, name: :impact
    field :agent do |obj|
      obj.owner&.deactivated_name_without_suffix_name
    end
    field :change_type_name, if: ->(obj, options) { obj.field_selected? options, :change_type }, name: :change_type
    field :risk_type, if: ->(obj, options) { obj.field_selected? options, :risk }, name: :risk
    field :group, if: ->(obj, options) { obj.field_selected? options, :group } do |obj|
      obj.group&.name
    end
    field :department_name, if: -> (obj, options) { obj.field_selected? options, :department }, name: :department
    field :category, if: ->(obj, options) { obj.field_selected? options, :category } do |obj|
      CustomTranslate.label(obj.category)
    end
    field :sub_category, if: ->(obj, options) { obj.field_selected? options, :category } do |obj|
      CustomTranslate.label(obj.sub_category)
    end
    field :item_category, if: ->(obj, options) { obj.field_selected? options, :category } do |obj|
      CustomTranslate.label(obj.item_category)
    end
  end

  view :private_api_calendar_data do
    field :display_id, name: :id
    field :start do |change|
      change.planned_start_date.in_time_zone(User.current.time_zone)
    end
    field :end do |change|
      change.planned_end_date.in_time_zone(User.current.time_zone)
    end
    field :status do |change|
      change.status_name(true)
    end
    field :module_name do
      "itil_changes"
    end
    field :title do |change|
       "#{Account.current.ticket_id_delimiter}#{change.human_display_id.sub!("-"," ")}"
    end
    field :profile_pic do |change|
        change.owner&.avatar_url_with_expiry(:thumb)
    end
    field :owner_name, name: :agent_name
    field :priority, name: :priorityCls
    fields :subject, :change_window_id
  end 

  view :private_api_associated_changes do
    field :display_id, name: :id
    field :title do |change|
      "#{Account.current.ticket_id_delimiter}#{change.human_display_id.sub!("-"," ")}"
    end
    field :subject
  end

  view :support_search do
    field :display_id, name: :id
    fields :subject, :created_at, :status, :status_name, :owner_name
  end

  view :support_approvals do
    fields :human_display_id, :subject
    field :status_name, name: :status, if: -> (_itil_change, options) { options[:mobile_request] }
    field :priority_hash, name: :priority, if: -> (_itil_change, options) { options[:mobile_request] }
    field :requester, if: -> (itil_change, options) { options[:mobile_request] && itil_change.requester } do |itil_change, _options|
      requester = itil_change.requester
      requester.blueprint.render_as_hash(requester, view: :basic)
    end
  end

  view :agent_approvals do
    fields :human_display_id, :subject
    field :status_name, name: :status
    field :priority_hash, name: :priority
    field :requester, if: -> (itil_change, options) { options[:mobile_request] && itil_change.requester } do |itil_change, _options|
      requester = itil_change.requester
      requester.blueprint.render_as_hash(requester, view: :basic)
    end
  end

  view :support do
    fields :active?, :created_at, :display_id, :freshness, :human_display_id,
           :owner_id, :responder_name, :status_name, :subject, :status
  end

  view :polymorphic_associated_skeleton_extended do
    include_view :polymorphic_associated_skeleton
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
  end

  view :service_bot_base do
    field :display_id, name: :id
    fields :subject, :human_display_id
  end

  view :service_bot_approval_list do
    include_view :service_bot_base
    field :status_hash, name: :status
    field :priority_hash, name: :priority, if: ->(_field_name, _change, _options) { Itil::CustomFormField.change_field_visible_to_user?(field_name: 'priority') }
    field :planned_start_date, if: ->(_field_name, _change, _options) { Itil::CustomFormField.change_field_visible_to_user?(field_name: 'planned_start_date') }
    field :planned_end_date, if: ->(_field_name, _change, _options) { Itil::CustomFormField.change_field_visible_to_user?(field_name: 'planned_end_date') }
  end

  # Service Bot Slack Notifications
  view :service_bot_approval_notification do
    fields :display_id, :human_display_id, :requester_name, :subject, :description
    field :status_hash, name: :status
    transform ServiceBot::ChangeApprovalTransformer
  end

  view :service_bot_approval_show do
    include_view :service_bot_base
    field :description, if: ->(_field_name, _change, _options) { !(_change.description.blank?) }
  end

  view :api_association do
    field :display_id, name: :id
    fields :human_display_id, :subject, :status, :priority, :requester_id, :created_at, :updated_at, :workspace_id
    field(:priority_name) { |obj, options| obj.priority_name(options[:unescape_html]) }
    field(:status_name) { |obj, options| obj.status_name(false, options[:unescape_html]) }
    fields :group_id, :owner_id, :impact, :risk, :approval_status, :change_type, :category, :sub_category, :item_category, :planned_start_date, :planned_end_date
    field :permissions, if: -> (_obj, _options) { User.current.present? } do |obj, _options|
      { can_detach_association: User.current.has_change_permission?(obj) }
    end
  end

  view :gantt do
    fields :id, :display_id, :human_display_id, :subject, :status, :priority, :status_category, :planned_start_date, :planned_end_date, :change_type, :planned_effort, :workspace_id
    field :owner_id, name: :agent_id
    association :owner, blueprint: UserBlueprint, view: :people_filter, name: :agent, if: ->(_field_name, _change, _options) { _change.owner_id.present? }
    field :is_editable do |change|
      User.current.privilege?(:edit_changes, change)
    end

    field :effort_per_day, if: ->(_field_name, _change, _options) { _options[:include_attrs]&.include?('effort_per_day') } do |entity, _options|
      _options[:effort_per_day_hash][entity.id]
    end
  end

  view :parent_autocomplete do
    include_view :basic
    field :human_display_id, name: :name
  end

  view :service_association do
    fields :id, :subject, :requester_name, :display_id, :human_display_id, :planned_start_date, :planned_end_date, :workspace_id
    field :change_type, name: :change_type_id
    field :change_type_name, name: :change_type
    field :status, name: :status_id
    field :status_name, name: :status
    field :priority, name: :priority_id
    field :priority_name, name: :priority
  end

  view :app_widget_data do
    include_view :basic
    fields :display_id, :subject
    field :requester_summary, name: :requester
    field :responder_summary, name: :responder
  end

  view :changes_with_alert_suppressed_mws do
    fields :id
    association :change_window, blueprint: Change::ChangeWindowBlueprint, view: :alert_suppressed_maintenance_window, name: :window
  end

  view :approvals_service_view do
    include_view :polymorphic_associated_skeleton
    excludes :requester_id, :requester_name
    field :base_url do |change|
      "#{Account.current.url_protocol}://#{change.portal_host}"
    end
    field :requester, if: -> (itil_change, _options) { itil_change.requester } do |itil_change, _options|
      requester = itil_change.requester
      requester.blueprint.render_as_hash(requester, view: :basic)
    end
  end

  view :workflow_evaluator_view do
    fields :subject, :planned_effort, :priority, :department_name, :impact, :status, :status_name, :risk, :change_type
    field :human_display_id, name: :id
    field :description_html, name: :description
    association :owner, blueprint: UserBlueprint, view: :workflow_evaluator_user_basic_view, default: nil, name: :agent
    association :group, blueprint: GroupBlueprint, view: :workflow_evaluator_view, default: nil
    field :category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :item_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :sub_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :multi_select_values do |change, _options|
      change.multi_select_values&.multi_dropdown_data
    end
    field :lookup_field_values do |change, _options|
      change.additional_data.as_json(root: false)
    end
    field :planned_start_date, datetime_format: ->(planned_start_date) { planned_start_date&.utc }
    field :planned_end_date, datetime_format: ->(planned_end_date) { planned_end_date&.utc }
    field :created_at, datetime_format: ->(created_at) { created_at&.utc }
    field :due_by, datetime_format: ->(due_by) { due_by&.utc }
    transform ChangeEvaluatorTransformer
  end

  view :risk_entity do
    fields :description_text, :priority, :impact, :risk, :change_type, :status,
           :group_id, :department_id, :requester_id, :owner_id,
           :planned_start_date, :planned_end_date, :backout_plan_description,
           :change_impact_description, :change_plan_description, :change_reason_description, :created_at, :updated_at,
           :wf_blackout_window, :approval_status
    field :attachment_present do |obj|
      obj.attachments.present? || obj.cloud_files.present?
    end
    field :subject do |obj|
      CustomFieldTransformer.unescape_html_string_for(obj.subject)
    end
    field :category do |obj|
      CustomFieldTransformer.unescape_html_string_for(obj.category)
    end
    field :sub_category do |obj|
      CustomFieldTransformer.unescape_html_string_for(obj.sub_category)
    end
    field :item_category do |obj|
      CustomFieldTransformer.unescape_html_string_for(obj.item_category)
    end
    field :associated_to_incidents_or_problems do |obj|
      obj.list_incidents.present? || obj.list_problems.present? || obj.list_incidents_caused.present?
    end
    field :associated_incident_count do |obj|
      obj.list_incidents.count
    end
    field :associated_problem_count do |obj|
      obj.list_problems.count
    end
    field :associated_incident_caused_count do |obj|
      obj.list_incidents_caused.count
    end
    field :associated_release_present do |obj|
      obj.release.present?
    end
    field :associated_itil_tasks_count do |obj|
      obj.itil_tasks.count
    end
    field :requester_email do |obj|
      obj.requester&.email
    end
    field :wf_maintenance_window_present do |obj|
      obj.change_window.present?
    end
    field :changes_in_maintenance_window_count do |obj|
      obj.changes_count_in_associated_maintenance_window
    end
    field :maintenance_window_breached do |obj| # define
      obj.maintenance_window_breached?
    end
    field :associated_project_count, if: ->(_obj, _options) { Account.current.fr_app } do |obj|
      obj.associated_project_items_count(:project)
    end
    field :associated_project_tasks_count, if: ->(_obj, _options) { Account.current.fr_app } do |obj|
      obj.associated_project_items_count(:issue)
    end
    field :devops_work_items_count, if: ->(_obj, _options) { Account.current.devops_platform_enabled? }
    field :devops_pull_requests_count, if: ->(_obj, _options) { Account.current.devops_platform_enabled? }
    field :devops_pipeline_runs_count, if: ->(_obj, _options) { Account.current.devops_platform_enabled? }
  end
end
