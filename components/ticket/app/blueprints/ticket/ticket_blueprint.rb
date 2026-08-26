class Ticket::TicketBlueprint < ApplicationBlueprint
  # Configure safe collection rendering for this blueprint
  configure do |config|
    config.safe_collection_rendering = false  # Blueprint-specific default: disabled
  end

  prepend ::Blueprinter::SafeCollectionRendering
  extend ::ServiceBot::BlueprintHelpers::Ticket
  extend ::Ticket::BlueprintHelpers::Ticket

  view :skeleton do
    fields :responder_email
    field :sla_policy_hash, name: :sla_policy
    field :get_department_name, name: :department_name
    field :responder_name
    field :group_name
  end

  view :route_agent_suggest do
    fields :group_id, :workspace_id, :business_calendar_id, :status
    field(:workspace_type) { |ticket| ticket.workspace.category_name }
    field :id, name: :task_id
    field :responder_id, name: :agent_id
    field(:sla_in_business_hour) { |ticket| BusinessCalendar.sla_in_business_hours?(ticket) }
    field(:task_type) { |ticket| ticket.class.name }
    field(:deleted) { |ticket| ticket.deleted }
    field(:sla_paused) { |ticket| ticket.status_stop_sla_timer }
    field(:active) { | ticket | ticket.active? }
    field(:created_at) { |ticket| ticket.created_at.utc.iso8601 }
    field(:updated_at) { |ticket| ticket.updated_at.utc.iso8601 }
    field :skill_id, if: ->(_obj, _options) { Account.current.itsm_irp_agent_skills? }
  end

  view :note_count do
    fields :private_note_count, :public_note_count, :agent_reply_count,
           :customer_reply_count
  end

  view :skill_data do
    fields :id, :intent, :entities, :name
  end

  view :skill_fields do
    field :skill_id, if: ->(_obj, _options) { ::Account.current.agent_skills_configured? }
    association :skill, blueprint: self, view: :skill_data, if: ->(_obj, options) { ::Account.current.agent_skills_configured? && (options[:include]&.include?('skill') || options[:sideload_options]&.include?('skill')) } do |obj, options|
      options[:preloaded_skills].present? ? options[:preloaded_skills][obj.skill_id] : ::SkillCore::Services::PublicInterface.load_skill(obj.skill_id)
    end
  end

  view :central_skeleton do
    include_view :note_count
    field :parent_ticket, name: :parent_ticket_id
    field :tkt_fcr_violation, name: :fcr_violation
    fields :resolution_status, :first_response_status
    fields :agent_reassigned_count, :group_reassigned_count,
           :child_tickets_count, :reopened_count, :associated_ci_count, :task_count, :total_cost, :total_qty_requested
    field  :resolution_time_bhrs_cal, name: :resolution_time_bhrs
    fields :first_response_group_id, :first_response_department_id, :first_response_agent_id, :ticket_created_by
    field :approval_status_value, name: :approval_status
    field  :from_email
    field :fd_tkt_id, name: :fd_ticket_id
    fields :major_ticket_id, :acknowledged_by_id, :approval_status_id, :requested_for_id, :status_page_ref_id
    fields :planned_start_date, :planned_end_date, :planned_effort, :planned_effort_in_minutes, :ticket_type_id, :to_emails
  end

  view :central_skeleton_lite do
    fields :display_id, :id, :human_display_id
  end

  view :skillset_data_view do
    fields :display_id, :human_display_id, :subject
  end

  view :central_heavy_fields do
    include_view :central_ticket_state_fields
    include_view :common_fields
    field :custom_field_data
    field :custom_multi_select_dropdown_tags do |ticket| # this contains ids of multilookup, multidrop and lookup fields
      ticket.ticket_doc_ms_fields[:custom_multi_select_dropdown_tags]
    end
    field :custom_multi_select_dropdowns do |ticket| # this contains values of multilookup, multidrop and lookup fields
      ticket.ticket_doc_ms_fields[:custom_multi_select_dropdowns]
    end
    include_view :note_count
    fields :description, :description_html
    field :description_text_truncated do |obj|
      obj.description.length > 10000
    end
    field :description_html_truncated do |obj|
      obj.description_html.length > 10000
    end
    field :get_watchers_info, name: :watchers
    field :get_sharers_info, name: :sharers
    field :get_agent_notifiers, name: :agent_notifiers
    field :get_iris_group_agent_info, name: :group_agent_ids
    field :tags_list, name: :tags
    field :custom_field_hash_v2, name: :custom_fields
    # added these properties to get point in value in BG worker(push_to_central.rb) for reports
    fields :customer_reply_count, :requester_update_count, :private_note_count, :public_note_count, :is_merged_ticket
    field :tkt_fcr_violation, name: :fcr_violation
    fields :ticket_states_agent_responded_at, :ticket_states_requester_responded_at,
           :ticket_states_status_updated_at, :itil_ticket_hierarchy,
           :itil_ticket_change_cause_id, :itil_ticket_change_id, :itil_ticket_problem_id, :itil_ticket_project_id,
           :st_survey_rating, :status_stop_sla_timer, :status_deleted
    field :custom_multi_select_dropdown_fieldids do |obj|
      obj.multi_select_hash[:filled_field_ids]
    end
    field :lookup_field_values_hash
    field :approval_status_value, name: :approval_status
    field :approval_status_name
    include_view :associated_skeleton
    field :resolution_status
    field :task_count
    field :created_by, if: ->(_obj, _options) { Account.current.created_by_field? }
    field :created_by_user_name, if: ->(_obj, _options) { Account.current.created_by_field? }
    field :status do |ticket|
      ticket.status_hash.merge({
        sla_paused: ticket.status_stop_sla_timer,
        awaiting_resolution: ticket.active?
      })
    end
    field :source_hash, name: :source
    field :priority_hash, name: :priority
    field :urgency_hash, name: :urgency
    field :impact_hash, name: :impact
    # properties added to get updated value in BG worker(push_to_central.rb)
    fields :workspace_id, :responder_email, :responder_name, :group_name, :ticket_type, :to_email, :from_email, :requester_name
    field :sla_policy_hash, name: :sla_policy
    field :get_department_name, name: :department_name
    field :parent_ticket, name: :parent_ticket_id
    fields :agent_reassigned_count, :group_reassigned_count,
           :child_tickets_count, :reopened_count, :total_cost, :total_qty_requested
    field :associated_ci_count do |obj|
      obj.associated_assets_count
    end
    field  :resolution_time_bhrs_cal, name: :resolution_time_bhrs
    fields :first_response_group_id, :first_response_department_id, :first_response_agent_id, :ticket_created_by
    field :fd_tkt_id, name: :fd_ticket_id
    fields :major_ticket_id, :acknowledged_by_id, :approval_status_id, :requested_for_id, :status_page_ref_id
    fields :planned_start_date, :planned_end_date, :planned_effort, :planned_effort_in_minutes
    fields :watcher_ids, :ticket_states_closed_at, :ticket_states_resolved_at
    field :association_type do |obj|
      obj.formatted_hierarchy.to_s
    end
    field :ticket_association_fields
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
    field :resolution_notes_data, name: :resolution_notes
    field :sharer_ids do |obj|
      obj.sharer_subscriptions.map(&:user_id)
    end
    field :show_ml_tfs do |obj|
      obj.ml_tfs_attributes.present? && obj.ml_tfs_attributes[:show_predicted]
    end
    field :responder_group_ids do |obj|
      obj.ticket_responders.pluck(:object_id)
    end
    field :resolution_time_taken do |obj|
      obj.ticket_resolution_time_taken? ? obj.resolution_hours_in_words : nil
    end
    field :wf_event_id
    field :skill_id
    field :assignment_policy_id
    field :xla_score, if: ->(_obj, _options) { Account.current.itsm_ticket_xla_policy? }
    field :xla_score_level, if: ->(_obj, _options) { Account.current.itsm_ticket_xla_policy? }
    field :reliability_score, if: ->(_obj, _options) { Account.current.itsm_ticket_xla_policy? }
    field :reliability_score_level, if: ->(_obj, _options) { Account.current.itsm_ticket_xla_policy? }
    field :effort_score, if: ->(_obj, _options) { Account.current.itsm_ticket_xla_policy? }
    field :effort_score_level, if: ->(_obj, _options) { Account.current.itsm_ticket_xla_policy? }
    field :quality_score, if: ->(_obj, _options) { Account.current.itsm_ticket_xla_policy? }
    field :quality_score_level, if: ->(_obj, _options) { Account.current.itsm_ticket_xla_policy? }
  end

  view :central_ticket_state_fields do
    fields :first_response_time, :resolved_at, :closed_at, :assigned_at, :avg_response_time_chrs,
           :avg_response_time_bhrs, :first_resp_time_bhrs, :avg_response_time_bhrs_in_ms, :avg_response_time_chrs_in_ms,
           :acknowledged_at, :promoted_at
    field :sla_timer_stopped_at do |obj|
      obj.ticket_states&.sla_timer_stopped_at&.utc
    end
  end

  view :polymorphic_associated_skeleton do
    field :approval_status_value, name: :approval_status
  end

  view :polymorphic_associated_skeleton_extended do
    include_view :polymorphic_associated_skeleton
    include_view :associated_skeleton_extended
  end

  view :central_associations do
    association :requester, blueprint: UserBlueprint, view: :associated_skeleton
    association :requested_for, blueprint: UserBlueprint, view: :associated_skeleton do |obj|
      obj.requested_for_user if obj.service_request?
    end
    association :problem, blueprint: Problem::ProblemBlueprint, view: :associated_skeleton do |obj|
      obj.list_problems
    end
    association :change, blueprint: Change::ChangeBlueprint, view: :associated_skeleton do |obj|
      obj.list_changes(skip_multiple: true)
    end
    association :associated_changes, blueprint: Change::ChangeBlueprint, view: :associated_skeleton do |obj|
      obj.list_changes
    end
    association :change_cause, blueprint: Change::ChangeBlueprint, view: :associated_skeleton do |obj|
      obj.list_change_causes(skip_multiple: true)
    end
    association :associated_change_causes, blueprint: Change::ChangeBlueprint, view: :associated_skeleton do |obj|
      obj.list_change_causes
    end
    association :assets, blueprint: Asset::ConfigItemBlueprint, view: :associated_skeleton do |ticket|
      ticket.loaner_service_request? ? ticket.requested_catalog_items.first.config_items : ticket.config_items
    end
    association :post_incident_report, blueprint: Ticket::PostIncidentReportBlueprint, view: :central_skeleton
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :associated_skeleton
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association
    association :skill, blueprint: self, view: :skill_data, if: ->(obj, _options) { obj.skill_id.present? } do |obj|
        SkillCore::Services::PublicInterface.load_skill(obj.skill_id)
    end
  end

  view :associated_skeleton do
    include_view :common_fields
    fields :ticket_type, :display_id, :human_display_id, :to_email, :requester_name, :workspace_id, :business_calendar_id
    field :requester_location_name
    field :status_hash, name: :status
    field :source_hash, name: :source
    field :priority_hash, name: :priority
    field :urgency_hash, name: :urgency
    field :impact_hash, name: :impact
    field(:workspace_type) { |ticket| ticket.workspace.category_name }
    field(:sla_in_business_hour) { |ticket| BusinessCalendar.sla_in_business_hours?(ticket) }
    field :requested_for_id, if: ->(_obj, _options) { Account.current.esm_agent_checklist? }
    Itam::Cmdb::Request::ITEM_TYPE.each_key do |item_type|
      field "associated_#{item_type}_count".to_sym,
      if: -> (_field_name, _ticket, options) { options[:itam_cmdb_request_item_type] == item_type } do |ticket|
        ticket.send('associated_itam_ci_count_by_type', item_type)
      end
    end
  end

  view :ticket_search_count do
    include_view :association_search_fields
    fields :created_at, :account_id, :display_id, :deleted, :due_by, :group_id, :updated_at, :subject, :impact, :priority, :requester_id, :responder_id, :source, :spam, :status, :urgency, :frDueBy
    fields :department_id, :ticket_type_id, :status_stop_sla_timer, :status_deleted, :tag_names, :watcher_ids, :tag_ids, :st_survey_rating, :ticket_states_agent_responded_at
    fields :approval_status_id, :approval_status_name, :requested_for_id, :catalog_item_ids, :department_name, :group_name, :created_by_user_name, :priority_name, :urgency_name
    fields :impact_name, :status_name, :source_name, :requester_name, :requester_location_name, :requester_location_id, :requester_department_ids, :requester_requester_group_ids
    fields :planned_start_date, :planned_end_date, :workspace_id, :created_by, :status_page_ref_id, :post_incident_report_display_id, :post_incident_report_state
    field :planned_effort do |obj|
      obj.planned_effort_in_minutes
    end
    field :catalog_category_ids do |obj|
      obj.catalog_items.pluck(:category_id)
    end
    field :ticket_type, name: :ticket_type_name
    field :resolved_at, name: :resolved_date
    field :closed_at, name: :closed_date
    field :requester_vip do |obj|
      obj.requester.vip_user
    end
    field :ticket_category do |obj|
      obj.formatted_hierarchy.to_s
    end
    field :sharer_ids do |obj|
      obj.sharer_subscriptions.map(&:user_id)
    end
    field :show_ml_tfs do |obj|
      obj.ml_tfs_attributes.present? && obj.ml_tfs_attributes[:show_predicted]
    end
    field :responder_group_ids do |obj|
      obj.ticket_responders.pluck(:object_id)
    end
    field :acknowledged_by do |obj|
      obj.acknowledged_by_id
    end
    field :workspace_state do |obj|
      obj.workspace.state
    end
    field :workspace_name do |obj|
      obj.workspace.name
    end
    field :category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :sub_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :item_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
  end

  view :association_search_fields do
    field :associated_assets do |obj|
      obj.asset_details[:ids]
    end
    field :associated_asset_types do |obj|
      obj.asset_details[:type_ids]
    end
    field :associated_asset_managed_bys do |obj|
      obj.asset_details[:managed_by]
    end
    field :associated_asset_managed_by_groups do |obj|
      obj.asset_details[:managed_by_groups]
    end
    field :impacted_services do |obj|
      obj.impacted_services_details[:ids]
    end
    field :impacted_services_types do |obj|
      obj.impacted_services_details[:type_ids]
    end
    field :impacted_services_managed_bys do |obj|
      obj.impacted_services_details[:managed_by]
    end
    field :impacted_services_managed_by_groups do |obj|
      obj.impacted_services_details[:managed_by_groups]
    end
    field :associated_softwares do |obj|
      obj.software_details[:ids]
    end
    field :associated_software_types do |obj|
      obj.software_details[:type_ids]
    end
    field :associated_software_managed_bys do |obj|
      obj.software_details[:managed_by]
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
  end

  view :association_iris_fields do
    include_view :association_search_fields
    fields :requester_location_id, :requester_department_ids, :requester_requester_group_ids, :catalog_item_ids
    field :requester_vip do |obj|
      obj.requester.vip_user
    end
    field :catalog_category_ids do |obj|
      obj.catalog_items.pluck(:category_id)
    end
    field :catalog_items do |obj|
      obj.catalog_items.map do |item|
        {
          id: item.id,
          name: item.name
        }
      end
    end
  end

  view :table_ui_skeleton do
    fields :display_id, :id, :note_url, :hover_url, :workspace_id
    field :subject, name: :ticket_subject
    field :human_display_id
    field(:requester, if: ->(obj, options) { obj.field_selected? options, :requester }) { |obj| obj.requester_only_fetch_name&.deactivated_name }
    field(:vip_user, if: ->(obj, options) { obj.field_selected? options, :requester }) { |obj| obj.requester_only_fetch_name&.vip_user }
    field :requester_id, if: ->(obj,options){obj.field_selected? options,:requester}
    field :status_name, if: ->(obj,options){obj.field_selected? options,:status}, name: :status
    field :status, name: :status_id
    field :priority_key, if: ->(obj,options){obj.field_selected? options,:priority}, name: :priority_key
    field :priority_name, if: ->(obj,options){obj.field_selected? options,:priority}, name: :priority
    field :urgency_name, if: ->(obj,options){obj.field_selected? options,:urgency}, name: :urgency
    field :impact_name, if: ->(obj,options){obj.field_selected? options,:impact}, name: :impact
    field :department_name, if: ->(obj,options){obj.field_selected? options,:department_name}, name: :department_name
    field :source_name, if: ->(obj,options){obj.field_selected? options,:source}, name: :source
    field :responder_id, if: ->(obj,options){obj.field_selected? options,:assigned_to}, name: :agent_id
    field(:agent, if: ->(obj, options) { obj.field_selected? options, :assigned_to }) { |obj| obj.responder&.deactivated_name }
    field :group_id, if: ->(obj,options){obj.field_selected? options,:assigned_to}, name: :group_id
    field(:group, if: ->(obj,options){obj.field_selected? options,:assigned_to}){|obj| obj.group&.name}
    field :due_by, if: ->(obj,options){obj.field_selected? options,:due_date}, name: :due_date
    field :created_at, if: ->(obj,options){obj.field_selected? options,:created_at_date}, name: :created_at_date
    field :updated_at, if: ->(obj, options) { obj.field_selected? options, :updated_at_date }, name: :updated_at_date
    field :ticket_sla_status, if: ->(obj,options){obj.field_selected? options,:sla_status}, name: :sla_status
    field :ticket_subject_style, if: ->(obj,options){obj.field_selected? options,:state}, name: :state
    field :category, if: ->(obj,options){obj.field_selected? options,:category}, name: :category
    field :sub_category, if: ->(obj,options){obj.field_selected? options,:sub_category}, name: :sub_category
    field :item_category, if: ->(obj,options){obj.field_selected? options,:item_category}, name: :item_category
    field :closed_at, if: ->(obj,options){obj.field_selected? options,:closed_at_date}, name: :closed_at_date
    field :subject, if: ->(obj, options) { obj.field_selected? options, :subject }
    field :planned_start_date, if: ->(obj, options) { obj.field_selected? options, :planned_start_date }
    field :planned_end_date, if: ->(obj, options) { obj.field_selected? options, :planned_end_date }
    field :planned_effort, if: ->(obj, options) { obj.field_selected? options, :planned_effort }
    field :edit_privilege, name: :is_editable
    field :created_by_details, if: -> (_obj, _item) { Account.current.created_by_field? }, name: :created_by_details
    field :created_by_name, if: -> (_obj, _item) { Account.current.created_by_field? }, name: :created_by_name
    field :created_by, if: -> (_obj, _item) { Account.current.created_by_field? }, name: :created_by

    # field :tags_list, if: ->(obj,options){obj.field_selected? options,:tags}, name: :tags
    transform CustomFieldTransformer
  end

  view :workload_attributes do
    field :planned_start_date, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    field :planned_end_date, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    field :planned_effort, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
  end

  view :dex_fields do
    field :dex_asset_name, if: ->(_obj, options) { options[:show_dex_fields].present? }
  end

  view :common_fields do
    fields :subject, :group_id, :department_id, :category, :sub_category,
           :item_category, :requester_id, :responder_id, :due_by, :fr_escalated, :deleted, :spam, :email_config_id
    field :fwd_emails do |obj|
      obj.get_cc_emails(:fwd_emails)
    end
    field :reply_cc_emails do |obj|
      obj.get_cc_emails(:reply_cc)
    end
    field :cc_emails do |obj|
      obj.get_cc_emails(:cc_emails)
    end
    field :isescalated, name: :is_escalated
    field :frDueBy, name: :fr_due_by
  end

  view :xla_condition_fields do
    fields :status, :priority, :source, :urgency, :impact, :ticket_type,
           :group_id, :responder_id, :requester_id, :department_id,
           :category, :sub_category, :item_category, :workspace_id,
           :email_config_id, :created_at, :updated_at, :requested_parent_catalog_item,
           :requested_parent_catalog_category

    # Read raw column to avoid Itil::Ticket#approval_status override
    # which calls ticket.service_request? and fails during before_create.
    field :approval_status do |ticket|
      ticket.itil_ticket&.read_attribute(:approval_status)
    end

    field :vip_user do |ticket|
      ticket.requester&.vip_user
    end

    field :location_id do |ticket|
      ticket.requester&.location_id
    end

    field :department_ids do |ticket|
      ticket.requester&.department_ids
    end

    field :requester_group_ids do |ticket|
      ticket.requester&.requester_group_ids
    end
  end

  view :table_ui_public do
    include_view :common_fields
    include_view :skill_fields
    field :display_id, name: :id
    fields :subject, :requester_id, :group_id, :priority, :status, :source, :due_by, :category, :sub_category, :item_category, :created_at, :updated_at, :workspace_id
    field :requested_for, name: :requested_for_id
    field :to_emails
    field :ticket_type, name: :type
    field :description_html, name: :description
    field :description, name: :description_text
    field :custom_fields do |obj, options|
      obj.custom_field_via_cache(local_ws_context: !options[:gl_context], table_view: options[:table_view], selected_columns: options[:selected_columns] || []).each_with_object({}) { |(k, v), hsh| hsh[Ticket::ApiTicketHelper.display_name(k, obj.account_id)] = v }
    end
    field :onboarding_context, if: -> (obj, options) { options[:include]&.include?('onboarding_context') && obj.source.eql?(TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding]) && obj.onboarding_data&.field_data.present?  } do |obj|
      onboarding_context(obj)
    end
    field :offboarding_context, if: -> (obj, options) { options[:include]&.include?('offboarding_context') && obj.source.eql?(TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]) && obj.offboarding_data&.field_data.present?  } do |obj|
      offboarding_context(obj)
    end
    field :tags, if: -> (_obj, options) { options[:include]&.include?('tags') } do |obj|
      obj.tags.map(&:name)
    end
    association :requester_only_fetch_name, name: :requester, blueprint: UserBlueprint, view: :primary_contact_details, if: -> (_obj, options) { options[:include]&.include?('requester') }
    association :requested_for_user, name: :requested_for, blueprint: UserBlueprint, view: :primary_contact_details, if: -> (_obj, options) { options[:include]&.include?('requested_for') }
    association :ticket_states, blueprint: ::Ticket::TicketStatesBlueprint, view: :skeleton, name: :stats, if: -> (_obj, options) { options[:include]&.include?('stats') }
    field :department_name, if: -> (_obj, options) { options[:include]&.include?('department') } do |obj|
      obj.department&.name
    end
    field :created_by, if: -> (_obj, _options) { Account.current.created_by_field? }
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
  end

  view :table_ui_private do
    include_view :table_ui_public
    include_view :workload_attributes
    include_view :status_page_details
    excludes :description, :description_text, :to_emails
    field :requested_for, if: -> (_obj, options) { options[:include]&.include?('itil_ticket') }, name: :requested_for_id
    fields :human_display_id, :display_id, :closed_at, :workspace_id
    field :category, extractor: CustomLocaleExtractor
    field :sub_category, extractor: CustomLocaleExtractor
    field :item_category, extractor: CustomLocaleExtractor
    field :custom_fields do |obj, options|
      obj.custom_field_via_cache(apply_translation: Current.api_translate?, load_ms: options[:include]&.include?('multi_select_values'), table_view: true, unescape_html: true, lookup_value: :value, selected_columns: options[:selected_columns] || []).transform_keys! do |key, _val|
        Ticket::ApiTicketHelper.display_name(key, obj.account_id)
      end
    end
    field :is_editable do |ticket|
      User.current.privilege?(:edit_ticket_properties, ticket)
    end
    field :association_type, if: -> (_obj, options) { options[:include]&.include?('itil_ticket') }
    field :urgency, if: -> (obj, _options) { obj.account.urgency_impact_present? }
    field :impact, if: -> (obj, _options) { obj.account.urgency_impact_present? }
    field :ticket_subject_style, if: ->(_obj, options) { options[:include]&.include?('ticket_status') }, name: :state
    field :approval_status_name, if: ->(obj, options) { obj.service_request? && options[:include]&.include?('itil_ticket') }, name: :approval_status
    field :email_failure?,  name: :email_failure
    association :requester_only_fetch_name, name: :requester, blueprint: UserBlueprint, view: :requester_ticket_index, if: -> (_obj, options) { options[:include]&.include?('requester') }
    association :responder_fetch_selected_only, name: :responder, blueprint: UserBlueprint, view: :ticket_index, if: -> (_obj, options) { options[:include]&.include?('responder') }
    association :group, blueprint: GroupBlueprint, view: :basic, if: -> (_obj, options) { options[:include]&.include?('group') }
    association :department, blueprint: Itil::DepartmentBlueprint, view: :basic, if: -> (_obj, options) { options[:include]&.include?('department') }
    association :ticket_status, blueprint: Ticket::TicketStatusBlueprint, view: :associated_skeleton, if: -> (_obj, options) { options[:include]&.include?('ticket_status') }
    field :created_by_name, if: -> (_obj, _options) { Account.current.created_by_field? }, name: :created_by_name
    association :created_by_details, name: :created_by_details, blueprint: UserBlueprint, view: :requester_ticket_index, if: -> (_obj, _options) { Account.current.created_by_field? }
    field :created_by, if: -> (_obj, _options) { Account.current.created_by_field? }
    field :route_iq_agent_suggestion_not_applied, if: -> (_obj, _options) { Account.current.route_iq_enabled? } do |ticket|
      Ticket::RouteSuggestionUtility.irp_suggestion_not_received?(ticket)
    end
    field :xla, if: ->(_obj, options) { options[:include]&.include?('xla_score') && Account.current.itsm_ticket_xla_policy? } do |ticket|
      ticket.xla_score.present? ? { score: ticket.xla_score, score_level: ::XlaConstants::SCORE_LEVEL_ENUM.key(ticket.xla_score_level) } : nil
    end
  end

  view :archive_table_ui_private do
    include_view :skill_fields
    field :display_id, name: :id
    fields :human_display_id
    fields :subject, :requester_id, :priority, :status, :responder_id, :group_id, :department_id, :source,
           :created_at, :updated_at, :due_by, :category, :sub_category, :item_category, :closed_at, :display_id, :workspace_id
    field :department_name, if: -> (_obj, options) { options[:include]&.include?('department') } do |obj|
      obj.department&.name
    end
    field :ticket_type, name: :type
    field :urgency, if: -> (obj, _options) { obj.account.urgency_impact_present? }
    field :impact, if: -> (obj, _options) { obj.account.urgency_impact_present? }
    field :ticket_subject_style, name: :state
    field :status_details, name: :stats
    field :approval_status_name, if: ->(obj, options) { obj.service_request? && options[:include]&.include?('itil_ticket') }, name: :approval_status
    association :requester_only_fetch_name, name: :requester, blueprint: UserBlueprint, view: :requester_ticket_index, if: -> (_obj, options) { options[:include]&.include?('requester') }
    association :responder_fetch_selected_only, name: :responder, blueprint: UserBlueprint, view: :ticket_index, if: -> (_obj, options) { options[:include]&.include?('responder') }
    association :group, blueprint: GroupBlueprint, view: :basic, if: -> (_obj, options) { options[:include]&.include?('group') }
    association :department, blueprint: Itil::DepartmentBlueprint, view: :basic, if: -> (_obj, options) { options[:include]&.include?('department') }
    field :archived do |ticket|
      ticket.archive_ticket?
    end
  end

  view :board_ui_private do
    field :display_id, name: :id
    fields :subject, :human_display_id, :display_id, :requester_id, :responder_id, :group_id, :priority, :status, :source, :due_by, :deleted, :workspace_id
    field :ticket_subject_style, if: ->(_obj, options) { options[:include]&.include?('ticket_status') }, name: :state
    association :requester_only_fetch_name, name: :requester, blueprint: UserBlueprint, view: :requester_ticket_board, if: -> (_obj, options) { options[:include]&.include?('requester') }
    association :responder_fetch_selected_only, name: :responder, blueprint: UserBlueprint, view: :ticket_index, if: -> (_obj, options) { options[:include]&.include?('responder') }
    association :group, blueprint: GroupBlueprint, view: :basic, if: -> (_obj, options) { options[:include]&.include?('group') }
    association :ticket_states, blueprint: ::Ticket::TicketStatesBlueprint, view: :default_board_view, name: :stats, if: -> (_obj, options) { options[:include]&.include?('stats') }
    field :email_failure?,  name: :email_failure
    field :ticket_type, name: :type
  end

  view :similar_incidents do
    include_view :channel_common_fields
    field :id
    field :status, if: ->(obj, options) { obj.field_selected? options, :status } do |obj|
      {label: Helpdesk::TicketField.customised_labels_for_default_fields[:status], value: obj.status_name}
    end
    field :status, name: :status_id
    field :responder_id, if: ->(obj, options) { obj.field_selected? options, :assigned_to }, name: :agent_id
    field(:agent, if: ->(obj, options) { obj.field_selected? options, :assigned_to }) { |obj| obj.responder&.deactivated_name }
    field :group_id, if: ->(obj, options) { obj.field_selected? options, :assigned_to }, name: :group_id
    field(:group, if: ->(obj, options) { obj.field_selected? options, :assigned_to }) { |obj| obj.group&.name }
    field(:requester, if: ->(obj, options) { obj.field_selected? options, :requester }) { |obj| obj.requester&.deactivated_name }
    field(:requester_avatar, if: ->(obj, options) { obj.field_selected? options, :requester })
    field :created_at, if: ->(obj, options) { obj.field_selected? options, :created_at }
    field :source_name, if: ->(obj, options) { obj.field_selected? options, :source }, name: :source
    field :description_html, if: ->(obj, options) { obj.field_selected? options, :description }, name: :description
    field :description, if: ->(obj, options) { obj.field_selected? options, :description }, name: :description_text
    field :edit_privilege, name: :is_editable
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint,
                              view: :associated_skeleton,
                              if: -> (obj, options) { obj.field_selected? options, :attachment }
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint,
                              view: :public_api,
                              if: -> (obj, options) { obj.field_selected? options, :cloud_files }
    association :notes, view: :public_api_view,
                        if: -> (obj, options) { obj.field_selected? options, :conversations },
                        blueprint: ::Ticket::NoteBlueprint do |ticket, options|
                                   Helpdesk::Ticket.load_conversations(
                                   scoper: ticket.notes.visible.exclude_source('meta'),
                                   offset: 0, limit: options[:limit],
                                   associations: [:note_body, :schema_less_note, :attachments, :cloud_files, user: [:avatar]],
                                   order_clause: "created_at #{options[:order_by]}"
                                  )
                        end
  end

  view :similar_incidents_private_api do
    include_view :channel_common_fields
    field :display_id, name: :id
    field :description_html, name: :description
    field :description, name: :description_text
    field(:group_name) { |ticket, _options| ticket.group&.name }
    fields :group_id, :responder_id, :status, :workspace_id
    field(:responder) { |ticket, _options| ticket.responder&.name }
    field :edit_privilege, name: :is_editable
    association :ticket_states, blueprint: ::Ticket::TicketStatesBlueprint, view: :private_ticket_show, name: :stats
  end

  view  :service_request_view do
    include_view :common_fields
    fields :created_at, :updated_at, :status, :source, :priority, :urgency, :impact, :sla_policy_id, :workspace_id
    field :display_id, name: :id
    field :ticket_type, name: :type
    field :description_html, name: :description
    field :description, name: :description_text
    field :to_email, name: :to_emails
    field :approval_status_value, name: :approval_status
    field :approval_status_name
    field :created_by
    field :custom_fields do |obj|
      acc_id_len = obj.account_id.to_s.length
      obj.custom_field_via_cache.each_with_object({}) { |(k, v), hsh| hsh[k[0..(-acc_id_len - 2)]] = v }
    end
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api
  end

  view :private_service_request_view do
    include_view :service_request_view
    field :human_display_id
    field :requester_summary, name: :requester
    field :status_hash, name: :status
    field :priority_hash, name: :priority
    field :ticket_subject_style, name: :state
  end

  view  :private_api_template_show do
    include_view :service_request_view
    include_view :workload_attributes
    excludes :id, :created_at, :updated_at
    field :department_name
    field :custom_fields do |obj|
      obj.custom_field_mapping(type_cast_num_to_str: true, unescape_ms_field_choice: false)
    end
  end

  view :public_api do
    fields :status, :source, :isescalated, :priority, :urgency, :impact, :custom_fields
    field :sla_policy do |obj|
      obj.sla_policy_hash[:id]
    end
    # these properties are added only for reports, so we are excluding this from public api
    excludes :customer_reply_count, :private_note_count, :public_note_count, :requester_update_count, :fcr_violation
  end

  view :public_show do
    include_view :table_ui_public
    include_view :workload_attributes
    include_view :oncall_details
    include_view :dex_fields
    field(:category) { |obj, _options| CustomFieldTransformer.unescape_html_string_for(obj.category)  }
    field(:sub_category) { |obj, _options| CustomFieldTransformer.unescape_html_string_for(obj.sub_category) }
    field(:item_category) { |obj, _options| CustomFieldTransformer.unescape_html_string_for(obj.item_category) }
    fields :deleted, :sla_policy_id, :impact, :urgency
    field :tag_names, name: :tags, if: -> (_obj, options) { options[:sideload_options]&.include?('tags') }
    association :conversations, view: :ticket_show,
                if: -> (_obj, options) { options[:sideload_options]&.include?('conversations') },
                blueprint: ::Ticket::NoteBlueprint do |ticket, _options|
                  Helpdesk::Ticket.load_conversations(
                      scoper: ticket.notes.visible.exclude_source('meta'),
                      offset: 0, limit: Ticket::ConversationConstants::MAX_INCLUDE,
                      associations: [:note_body, :schema_less_note, :attachments],
                      order_clause: 'created_at'
                  )
    end
    field :custom_fields do |obj, options|
      obj.custom_field_via_cache.each_with_object({}) do |(field_name, value), custom_fields_hash|
        custom_fields_hash[options[:mapping][field_name]] = (value.respond_to?(:utc) ? value.utc : CustomFieldTransformer.unescape_html_string_for(value)) unless options.dig(:mapping, field_name).nil?
      end
    end
    field :bcc_emails do |obj|
      obj.get_cc_emails(:tkt_bcc)
    end
    field :department_name, if: -> (_obj, options) { options[:sideload_options]&.include?('department') } do |obj|
      obj.department&.name
    end
    field :related_tickets, if: -> (_obj, options) { options[:sideload_options]&.include?('related_tickets') } do |obj|
      get_related_tickets(obj)
    end
    field :business_calendar_id, name: :applied_business_hours
    field :created_within_business_hours do |obj|
      created_within_business_hours?(obj)
    end
    field :onboarding_context, if: -> (obj, options) { options[:sideload_options]&.include?('onboarding_context') && obj.source.eql?(TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding]) && obj.onboarding_data&.field_data.present?  } do |obj|
      onboarding_context(obj)
    end
    field :offboarding_context, if: -> (obj, options) { options[:sideload_options]&.include?('offboarding_context') && obj.source.eql?(TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]) && obj.offboarding_data&.field_data.present?  } do |obj|
      offboarding_context(obj)
    end
    field :approval_status_name, if: -> (obj, _options) { TicketConstants.request_ticket_type?(obj.ticket_type) } do |obj|
      obj.approval_status_name
    end
    field :approval_status, if: -> (obj, _options) { TicketConstants.request_ticket_type?(obj.ticket_type) } do |obj|
      obj.approval_status
    end
    field :resolution_notes do |obj|
      obj.resolution_notes&.notes
    end
    field :resolution_notes_html do |obj|
      obj.resolution_notes&.notes_html
    end
    field :archive_ticket?, name: :archived, if: ->(_obj, _options) { Account.current.ticket_archival? }
    association :ticket_states, blueprint: ::Ticket::TicketStatesBlueprint, view: :public_ticket_show, name: :stats, if: -> (_obj, options) { options[:sideload_options]&.include?('stats') }
    association :requester, blueprint: UserBlueprint, view: :primary_contact_details, if: -> (_obj, options) { options[:sideload_options]&.include?('requester') }
    association :requested_for, blueprint: UserBlueprint, view: :primary_contact_details, if: -> (_obj, options) { options[:sideload_options]&.include?('requested_for') } do |obj|
      obj.requested_for_user
    end
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :associated_attachments
    association :problem, blueprint: Problem::ProblemBlueprint, view: :ticket_associated_problem, default: {}, if: -> (_obj, options) { options[:sideload_options]&.include?('problem') } do |obj|
      obj.list_problems
    end
    itam_entities_condition = ->(_obj, options) { Account.current&.itam_powered_from_device42? && options[:sideload_options]&.include?('itam_entities') }
    ::Itam::Constants::QUERY_FIELD_NAME_VS_CI_TYPE_MAPPING.each do |field_name, item_type_key|
      field field_name, if: itam_entities_condition do |obj, _options|
        grouped = obj.instance_variable_get(:@__grouped_cmdb_requests) || obj.instance_variable_set(:@__grouped_cmdb_requests, obj.cmdb_requests.group_by(&:item_type))
        (grouped[Itam::Cmdb::Request::ITEM_TYPE[item_type_key]] || []).map(&:item_id)
      end
    end
    association :assets, blueprint: Asset::ConfigItemBlueprint, view: :ticket_associated_config_items, default: [], if: -> (_obj, options) { !Account.current&.itam_powered_from_device42? && options[:sideload_options]&.include?('assets') } do |ticket, options|
      options[:ticket_id] = ticket.id
      config_items = ticket.loaner_service_request? ? ticket.loaned_assets.exclude_archived_ws : ticket.config_items.exclude_archived_ws
      cmdb_requests = Cmdb::Request.where(requestable_id: ticket.id, item_id: config_items.map(&:id)).index_by(&:item_id)
      options[:cmdb_requests_item] = cmdb_requests
      config_items
    end
    association :impacted_services, blueprint: Asset::ConfigItemBlueprint, view: :ticket_associated_impacted_services, default:[], if: -> (_obj, options) { options[:sideload_options]&.include?('impacted_services') } do |obj|
      obj.config_service_items.exclude_archived_ws
    end
    association :change, blueprint: Change::ChangeBlueprint, view: :ticket_associated_change, default: {}, if: -> (_obj, options) { options[:sideload_options]&.include?('change') } do |obj|
      obj.list_changes(skip_multiple: true)
    end
    association :change_initiated_by_ticket, blueprint: Change::ChangeBlueprint, view: :ticket_associated_change, default: {}, if: -> (_obj, options) { options[:sideload_options]&.include?('change') } do |obj|
      obj.list_changes(skip_multiple: true)
    end
    association :change_initiating_ticket, blueprint: Change::ChangeBlueprint, view: :ticket_associated_change, default: {}, if: -> (_obj, options) { options[:sideload_options]&.include?('change') } do |obj|
      obj.list_change_causes(skip_multiple: true)
    end
    association :changes_initiated_by_ticket, blueprint: Change::ChangeBlueprint, view: :ticket_associated_change, default: [], if: -> (_obj, options) { options[:sideload_options]&.include?('changes') } do |obj|
      obj.list_changes
    end
    association :changes_initiating_ticket, blueprint: Change::ChangeBlueprint, view: :ticket_associated_change, default: [], if: -> (_obj, options) { options[:sideload_options]&.include?('changes') } do |obj|
      obj.list_change_causes
    end
    field :journey_requests, if: -> (_obj, options) { options[:sideload_options]&.include?('journey_requests') } do |obj|
      get_journey_requests(obj)
    end
    field :journey_data, if: -> (_obj, options) { options[:sideload_options]&.include?('journey_data') } do |obj|
      get_journey_data(obj)
    end
  end

  view :public_show_workato do
    include_view :public_show

    field :custom_fields do |obj|
      context = obj.workspace
      mapping = ::Ticket::TicketsValidationHelper.name_mapping(context.ticket_fields_from_cache)
      options = { mapping: mapping }
      obj.custom_field_via_cache.each_with_object({}) do |(field_name, value), custom_fields_hash|
        custom_fields_hash[options[:mapping][field_name]] = (value.respond_to?(:utc) ? value.utc : CustomFieldTransformer.unescape_html_string_for(value)) unless options.dig(:mapping, field_name).nil?
      end
    end
  end

  view :public_api_create_and_update do
    include_view :public_show
    excludes :bcc_emails, :deleted, :impact, :urgency, :sla_policy_id, :created_within_business_hours, :applied_business_hours, :requester, :requested_for, :acknowledged_by_id, :acknowledged_at, :onboarding_context, :offboarding_context
    excludes :stats, :department_name, :change, :conversations, :related_tickets, :approval_status_name, :approval_status, :archived
    # While creating ticket, frDueBy & due_by is set in callbacks
    # To avoid re-loading of ticket object after create try.(:utc) is used.
    field :frDueBy, name: :fr_due_by do |obj, _options|
      obj.frDueBy.try(:utc)
    end
    field(:due_by) { |obj, _options| obj.due_by.try(:utc) }
    field :tag_names, name: :tags
  end

  view :private_api_create_and_update do
    include_view :public_api_create_and_update
    field :custom_fields do |obj, options|
      obj.custom_field_mapping(type_cast_num_to_str: options[:type_cast_num_to_str], unescape_ms_field_choice: false)
    end
    association :cloud_files, view: :private_api, blueprint: Helpdesk::CloudFileBlueprint
  end

  view :approval_public_page do
    field :requester_status_name, name: :status
    field :priority do |obj|
      obj.requester_customizable_default_field_value('priority')
    end
    field :requester do |obj|
      obj.actual_requester&.email
    end
    field :agent do |obj|
      obj.responder&.deactivated_name_without_suffix_name
    end
    field :urgency, if: ->(obj, options) { obj.field_selected? options, :urgency } do |obj|
      obj.requester_customizable_default_field_value('urgency')
    end
    field :impact, if: ->(obj, options) { obj.field_selected? options, :impact } do |obj|
      obj.requester_customizable_default_field_value('impact')
    end
    field :source_name, if: ->(obj, options) { obj.field_selected? options, :source }, name: :source
    field :group, if: ->(obj, options) { obj.field_selected? options, :group } do |obj|
      obj.group&.name
    end
    field :department_name, if: ->(obj, options) { obj.field_selected? options, :department }, name: :department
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

  view :ticket_search_index_api do
    include_view :common_fields
    excludes :department_id, :category, :sub_category, :item_category, :deleted
    fields :priority, :source, :status, :created_at, :updated_at, :to_emails
    field :ticket_type, name: :type
    field :display_id, name: :id
    field :id, name: :ref_id
    field :description_html, name: :description
    field :description, name: :description_text
    field :requester_name, if: -> (_obj, options) { options[:sideload_options]&.include?("requester") }
    transform CustomFieldTransformer
    field :ticket_subject_style, name: :label, if: ->(obj, options) { options[:sideload_options]&.include?("requester") && obj.ticket_subject_style }
  end

  view :support_index do
    fields :subject, :created_at, :human_display_id, :display_id
    field(:responder_id) { Account.current.agent_field_visible? }
    field :agent_name, name: :responder_name, if: -> (_ticket, _options) { Account.current.agent_field_visible? } do |ticket|
      ticket.agent_name(no_agent: 'none')
    end
    field :requester_id, if: ->(_field_name, _ticket, options) { options[:is_dept_head] }
    field :requester_name, if: ->(_field_name, _ticket, options) { options[:is_dept_head] }
    field :requester_status_hash, name: :status
    field :source_hash, name: :source
    field :active?, name: :active
  end

  view :channel_common_fields do
    fields :display_id, :human_display_id, :subject, :workspace_id, :workspace_name
  end

  view :channel_agent_list do
    include_view :channel_common_fields
  end

  view :channel_list do
    include_view :channel_common_fields
    field :status_name, name: :status
    field :created_at, name: :requested_at
    field :icon_url do |obj|
      obj.requested_catalog_items_from_non_archived_ws.find_by(is_parent: true)&.item&.icon_url if obj.service_request?
    end
    field :assigned_to do |obj|
      obj.responder&.name || 'None'
    end
  end

  view :service_bot_agent_show_requested_tickets_view do
    include_view :channel_list
    field :description do |obj|
      obj.description&.truncate(200)
    end
    field(:buttons) do |ticket, _options|
      ServiceBot::Msteams::ButtonsHelper.new(params: { ticket: ticket }).construct_buttons_list([:conversation_reply, :ticket_approval_status])
    end
    field :requested_on  do |ticket|
      date_format = (Date.current.year == ticket.created_at.year) ? '%a, %d %b' : '%a, %d %b, %y'
      "#{DateTime.parse(ticket.created_at.iso8601).strftime(date_format)} #{I18n.t('at')} #{DateTime.parse(ticket.created_at.iso8601).strftime('%H:%M %p')}"
    end
    field(:ticket_link) { |ticket, _options| support_url(ticket) }
  end

  view :channel_notification do
    include_view :channel_common_fields
  end

  view :support do
    field :display_id, name: :id
    fields :human_display_id, :subject, :requester_status_name
  end

  view :support_archived do
    include_view :support
    field :archive_ticket?, name: :archived, if: ->(_obj, _options) { Account.current.ticket_archival? }
  end

  view :support_base do
    fields :status, :created_at, :subject, :category, :sub_category, :item_category,
           :ticket_type, :human_display_id, :requester_name,  :requester_avatar,
           :description_html, :requester_status_name, :responder_title,
           :responder_avatar, :source_name, :status_name, :custom_field_with_label,
           :closed_at, :custom_field, :associated_assets, :is_merged_ticket,
           :status_updated_at, :workspace_id
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :support do |ticket, options|
      options[:include_ri_attachments] ? ticket.attachment_list({ attachments: true, item_attachments: true }) : ticket.attachments
    end
  end

  view :support_show_notes do
    association :notes, view: :support, blueprint: ::Ticket::NoteBlueprint do |ticket, options|
      Helpdesk::Ticket.conversations_before(
        scoper: ticket.public_notes_support_portal,
        offset: options[:offset] || 0, limit: options[:notes_limit],
        associations: [:note_body, :schema_less_note, :attachments, :cloud_files,
                       user: [:avatar]]
      )
    end
  end

  view :support_show do
    include_view :support_base
    field :group_id
    field :agent_name, name: :responder_name, if: -> (_ticket, _options) { Account.current.agent_field_visible? }
    field :cc_emails do |ticket|
      ticket.cc_emails_hash
    end
    field :ticket_sharers do |ticket|
      ticket.ticket_sharers_hash
    end
    fields :requester_id, :responder_id
    field :requester_email do |ticket|
      ticket.requester.email
    end
    field :approval_status_id do |ticket|
      ticket.approval_status.presence || Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested]
    end
    field :shared?, name: :is_shared
    field :public_url do |ticket, options|
      Rails.application.routes.url_helpers.public_ticket_url(ticket.access_token, host: ticket.portal_host(options[:request_host]), protocol: ticket.url_protocol)
    end
    field :is_accessible_without_share do |ticket|
      User.current.present? && User.current.support_ticket_accessible_without_share?(ticket)
    end
    field :public_notes_without_meta_count, name: :notes_count
    include_view :support_show_notes
    association :cloud_files, view: :public_api, blueprint: Helpdesk::CloudFileBlueprint do |ticket, options|
      options[:include_ri_attachments] ? ticket.attachment_list({ cloud_files: true, item_cloud_files: true }) : ticket.cloud_files
    end
    include_view :onboarding
    field :archive_ticket?, name: :archived, if: ->(_obj, _options) { Account.current.ticket_archival? }
    include_view :offboarding
  end

  view :onboarding do
    association :onboarding_data, name: :onboarding, view: :support,
                                  blueprint: OnboardingDataBlueprint,
                                  if: -> (_field_name, ticket, _options) { ticket.onboarding? }
    field :major_ticket?, name: :parent, if: -> (_field_name, ticket, _options) { ticket.onboarding? } do |ticket|
      !ticket.minor_ticket?
    end
    field :child_tickets_count, name: :children_count, if: -> (_field_name, ticket, _options) { ticket.onboarding? && !ticket.minor_ticket? }
  end

  view :offboarding do
    association :offboarding_data, name: :offboarding, view: :support, blueprint: OffboardingDataBlueprint, if: -> (_field_name, ticket, _options) { ticket.offboarding? }
    field :major_ticket?, name: :is_parent, if: -> (_field_name, ticket, _options) { ticket.offboarding? } do |ticket|
      !ticket.minor_ticket?
    end
    field :child_tickets_count, name: :child_tickets_count, if: -> (_field_name, ticket, _options) { ticket.offboarding? && !ticket.minor_ticket? }
  end

  view :support_ticket_close do
    fields :status, :requester_status_name, :status_updated_at
  end

  view :support_create do
      field :display_id, name: :id
      fields :subject, :human_display_id, :workspace_id
  end

  view :support_search do
    field :display_id, name: :id
    field :id, name: :ticket_id
    fields :subject, :created_at, :human_display_id, :requester_status_name, :status, :requester_name, :workspace_id
    field :agent_name, if: -> (_ticket, _options) { Account.current.agent_field_visible? }
    field :ticket_sla_status do |ticket|
      ticket.ticket_sla_status
    end
  end

  view :support_approvals do
    fields :human_display_id, :subject, :source_name
    field :status_name, name: :status, if: -> (_ticket, options) { options[:mobile_request] }
    field :priority_hash, name: :priority, if: -> (_ticket, options) { options[:mobile_request] }
    field :requester, if: -> (ticket, options) { options[:mobile_request] && ticket.requester } do |ticket, _options|
      requester = ticket.requester
      requester.blueprint.render_as_hash(requester, view: :basic)
    end
  end

  view :agent_approvals do
    fields :human_display_id, :subject
    field :status_name, name: :status
    field :priority_hash, name: :priority
    field :requester, if: -> (ticket, options) { options[:mobile_request] && ticket.requester } do |ticket, _options|
      requester = ticket.requester
      requester.blueprint.render_as_hash(requester, view: :basic)
    end
  end

  view :channel_card do
    include_view :channel_common_fields
    fields :due_by, :ticket_type
    field :status do |t|
      User.current.try(:agent?) ? t.status_name : t.requester_status_name
    end
    field :priority_name, name: :priority
    field :description_text_truncated do |t|
      t.description.truncate(ServiceBot::Constants::TRUNCATED_TEXT_SIZE)
    end
    field :show_requested_items do |t|
      t.service_request? && t.requested_catalog_items_from_non_archived_ws.size > 0
    end
    field :icon_url do |t|
      t.requested_catalog_items_from_non_archived_ws.find_by(is_parent: true)&.item&.icon_url if t.service_request?
    end
  end

  view :channel_service_request_card do
    include_view :channel_card
    field :total_cost do |t|
      "#{Account.current&.currency_symbol}#{'%.2f' % (t.service_request_cost)}"
    end
    field :requested_items_count do |t|
      t.requested_catalog_items_from_non_archived_ws.size
    end
    field :requested_items do |t|
      t.requested_catalog_items_from_non_archived_ws.includes(:item)[0..3].each_with_object([]) do |ri, array|
        array << {
            name: ri.item.name,
            quantity: ri.item.is_quantity_visible? ? ri.quantity.to_s : '--',
            price: ri.item.is_cost_visible? ? "#{Account.current&.currency_symbol}#{'%.2f' % ri.requested_item_cost}" : '--'
        }
      end
    end
  end

  # Analytics team needs note count properties in note_payload. So this view is used for ticket association in ::Ticket::NoteBlueprint
  view :associated_skeleton_extended do
    include_view :central_ticket_state_fields
    include_view :central_skeleton
    field :inbound_count
    field :is_merged_ticket
    association :problem, blueprint: Problem::ProblemBlueprint, view: :basic do |obj|
      obj.list_problems
    end
    association :change, blueprint: Change::ChangeBlueprint, view: :basic do |obj|
      obj.list_changes(skip_multiple: true)
    end
    association :associated_changes, blueprint: Change::ChangeBlueprint, view: :basic do |obj|
      obj.list_changes
    end
    association :change_cause, blueprint: Change::ChangeBlueprint, view: :basic do |obj|
      obj.list_change_causes(skip_multiple: true)
    end
    association :associated_change_causes, blueprint: Change::ChangeBlueprint, view: :basic do |obj|
      obj.list_change_causes
    end
    association :requested_for, blueprint: UserBlueprint, view: :basic do |obj|
      obj.requested_for_user if obj.service_request?
    end
    field :custom_field_hash_v2, name: :custom_fields
    fields :group_name, :responder_name, :responder_email
    field :truncated_description do |ticket|
      ticket.description[0..100]
    end
    association :requester, blueprint: UserBlueprint, view: :associated_skeleton
    association :requested_for, blueprint: UserBlueprint, view: :associated_skeleton do |obj|
      obj.requested_for_user if obj.service_request?
    end
    field :custom_field_hash_v2, name: :custom_fields
    fields :description
    field :association_type do |obj|
      obj.formatted_hierarchy.to_s
    end
    field :created_by, if: ->(_obj, _options) { Account.current.created_by_field? }
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
    field :workspace_name do |obj|
      Account.current.workspaces_from_cache_by_display_ids[obj.workspace_id&.to_i]&.name
    end
    field :resolution_notes_data, name: :resolution_notes
end

  # Slack Integrations - START
  view :service_bot_base do
    fields :display_id, :ticket_type, :human_display_id, :subject
    field(:can_reply) { |_ticket, options| options[:options][:can_reply] }
    field(:can_update) { |_ticket, options| options[:options][:can_update] }
    field(:ticket_link) { |ticket, _options| support_url(ticket) }
    field :requester_name do |ticket|
      ticket.actual_requester&.name
    end
  end

  view :service_bot_ticket do
    field :display_id, name: :id
    fields :subject, :description, :ticket_type, :human_display_id, :created_at, :workspace_id
    field :status do |ticket|
      { id: ticket.status, name: (User.current.agent? ? ticket.status_name : ticket.requester_status_name)}
    end
    field :due_by, if: -> (_ticket, _options) { User.current.agent? }
    field :group, if: ->(_field_name, _ticket, _options) { Helpdesk::TicketField.visible_to_user?(field_name: 'group') } do |ticket|
      {id: ticket.group_id, name: ticket.group_name } if ticket.group_id
    end
    field :priority, if: ->(_field_name, _ticket, _options) { Helpdesk::TicketField.visible_to_user?(field_name: 'priority') } do |ticket|
      { id: ticket.priority, name: ticket.priority_name }
    end
    field :requested_items_count, if: -> (_field_name, ticket, _options) { ticket.service_request? }
    association :requester, blueprint: UserBlueprint, view: :summary
    association :responder, blueprint: UserBlueprint, view: :summary, if: ->(_field_name, _ticket, _options) { Helpdesk::TicketField.visible_to_user?(field_name: 'agent') }
    field(:url) { |ticket, _options| support_url(ticket) }
    field :icon_url do |ticket, _options|
      ticket.requested_catalog_items_from_non_archived_ws.find_by(is_parent: true)&.item&.icon_url if ticket.service_request?
    end
  end

  view :service_bot_ticket_home_page do
    include_view :service_bot_ticket
    field :workspace_name
    field(:buttons) do |ticket, _options|
      ServiceBot::Actions::ButtonsHelper.new(params: { ticket: ticket, is_home_tab: true, page: _options[:options][:page] }).construct_buttons_list([:conversation_reply, :requested_items, :update_properties])
    end
    field :due_by, if: ->(_field_name, ticket, _options) { ticket.due_by.present? } do |ticket|
      date_format = (Date.current.year == ticket.due_by.year) ? '%a, %d %b' : '%a, %d %b, %y'
      "#{DateTime.parse(ticket.due_by.iso8601).strftime(date_format)} #{I18n.t('answer_bot.templates.at')} #{DateTime.parse(ticket.due_by.iso8601).strftime('%H:%M %p')}"
    end
  end

  view :service_bot_ticket_show do
    include_view :service_bot_ticket
    field :custom_field_hash_v2, name: :custom_fields
    association :requested_catalog_items_from_non_archived_ws, name: :requested_items, blueprint: ::Ticket::RequestedItemBlueprint, view: :service_bot, if: -> (_field_name, ticket, _options) { ticket.service_request? }
    field :total_cost, if: ->(_field_name, ticket, _options) {  ticket.has_requested_items_with_visible_cost? } do |ticket|
      "#{Account.current&.currency_symbol}#{'%.2f' % (ticket.service_request_visible_cost)}"
    end
  end

  view :service_bot_approval_show do
    field :display_id, name: :id
    field :subject
    field :description, if: ->(_field_name, _ticket, _options) { !(_ticket.description.blank?) }
  end

  view :service_bot_approval_list do
    field :display_id, name: :id
    fields :subject, :requested_items_count, :human_display_id
    field :status do |ticket|
      { id: ticket.status, name: ticket.status_name }
    end
    field :priority, if: ->(_field_name, _ticket, _options) { Helpdesk::TicketField.visible_to_user?(field_name: 'priority') } do |ticket|
      { id: ticket.priority, name: ticket.priority_name }
    end
    association :requested_catalog_items_from_non_archived_ws, name: :requested_items, blueprint: ::Ticket::RequestedItemBlueprint, view: :service_bot
    field :total_cost, if: ->(_field_name, ticket, _options) {  ticket.has_requested_items_with_visible_cost? } do |ticket|
      "#{Account.current&.currency_symbol}#{'%.2f' % (ticket.service_request_visible_cost)}"
    end
    field :accessible_by_user do
      User.current.privilege?(:reply_ticket)
    end
  end

  view :service_bot_ticket_status_change do
    include_view :service_bot_base
    field(:from_status) { |_ticket, options| get_status(options[:options], :first) }
    field(:to_status) { |_ticket, options| get_status(options[:options], :last) }
  end

  view :service_bot_ticket_confirmation do
    include_view :service_bot_base
    exclude :can_update
    # field :requested_items_count, name: :requested_items, if: ->(_field_name, ticket, _options) { ticket.service_request? }
    field(:icon_url) { |ticket, _options| ticket.requested_catalog_items_from_non_archived_ws.find_by(is_parent: true)&.item&.icon_url }
    field(:status) { |ticket, options| notification_status(ticket, options[:options][:notify_to]) }
    field :priority, if: ->(_field_name, _ticket, _options) { Helpdesk::TicketField.visible_to_user?(field_name: 'priority', user: _options[:options][:notify_to]) } do |ticket|
      ticket.priority_hash
    end
    field :due_by, if: -> (_field_name, _ticket, _options) { _options[:options][:notify_to].agent? }
  end

  view :service_bot_approval_notification do
    fields :display_id, :human_display_id, :requested_items_count, :requester_name, :subject, :description
    field :requester_name, name: :requester_for_name
    field :priority, if: ->(_field_name, _ticket, options) { Helpdesk::TicketField.visible_to_user?(field_name: 'priority', user: options[:options][:notify_to]) } do |ticket|
      ticket.priority_hash
    end
    field(:status) { |ticket, options| notification_status(ticket, options[:options][:notify_to]) }
    field :total_cost, if: ->(_field_name, ticket, _options) {  ticket.has_requested_items_with_visible_cost? } do |ticket|
      ticket.service_request_visible_cost_with_currency
    end
    field(:icon_url) { |ticket, _options| ticket.requested_catalog_items_from_non_archived_ws.find_by(is_parent: true)&.item&.icon_url }
  end
  # Slack Integrations - END

  view :app_widget_data do
    include_view :basic
    fields :display_id, :subject
    field :requester_summary, name: :requester
    field :responder_summary, name: :responder
    # Will remove above fields and use association after n+1 issue is fixed in UserBlueprint
    # association :requester, blueprint: UserBlueprint, view: :app_widget_data
    # association :responder, blueprint: UserBlueprint, view: :app_widget_data
  end

  view :private_api_reply_show do
    field :display_id, name: :id
    association :ticket_states, blueprint: ::Ticket::TicketStatesBlueprint, view: :private_ticket_show, name: :stats
    field :ticket_subject_style, name: :state
  end

  view :ticket_summary_view do
    field :summary, if: ->(_obj, _options) { Account.current.ticket_summary_enabled? }
    field :summary_meta_details, name: :summary_meta, if: ->(_obj, _options) { Account.current.ticket_summary_enabled? }
    fields :summary_lang
  end

  view :private_api_show do
    include_view :workload_attributes
    include_view :skill_fields
    field :tags_list, name: :tags
    field :display_id, name: :id
    fields :human_display_id, :status, :source, :priority, :urgency, :impact, :department_name, :display_id, :from_email, :requester_status_name, :to_email
    field :ticket_type, name: :type
    include_view :common_fields
    field(:public_url) do |ticket, options|
       Rails.application.routes.url_helpers.public_ticket_url(ticket.access_token, host: ticket.portal_host(options[:request_host]), protocol: ticket.url_protocol )
    end
    field(:to_emails) { |ticket, _options| ticket.schema_less_ticket.try(:to_emails) }
    field :ticket_cc, name: :ticket_cc_emails
    field :dropped_cc_emails
    fields :created_at, :updated_at, :sla_policy_id
    field :description_html, name: :description
    field :description, name: :description_text
    field(:is_alerts_attached) do |ticket|
      ticket.alerts_info&.dig(:attached)
    end
    field :edit_privilege, name: :is_editable
    field :shared?, name: :is_shared
    fields :responder_id, :group_id
    field :requested_for, name: :requested_for_id, if: ->(_field_name, ticket, _options) { ticket.service_request? }
    field(:group_name) { |ticket, _options| ticket.group&.name }
    field(:responder_name) { |ticket, _options| ticket.responder&.name }
    field(:total_time_spent) do |ticket, _options|
      ticket.time_tracked_hours unless Account.current.advanced_time_tracking?
    end
    field(:timer_active_agents) do |ticket, _options|
      ticket.timer_active_agents unless Account.current.advanced_time_tracking?
    end
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api do |ticket, options|
      options[:include_ri_attachments] ? ticket.attachment_list({ attachments: true, item_attachments: true }) : ticket.attachments
    end
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api do |ticket, options|
      options[:include_ri_attachments] ? ticket.attachment_list({ cloud_files: true, item_cloud_files: true }) : ticket.cloud_files
    end
    field(:shared_attachment_ids) { nil }
    field :approval_status
    field :created_by_details, name: :created_by_details
    field :created_by_name,  name: :created_by_name
    field :created_by, name: :created_by
    field :loaner_service_request?, name: :is_loaner_service_request
    field :resolution_time_taken, if: ->(_field_name, ticket, _options) { ticket.ticket_resolution_time_taken? } do |ticket|
      ticket.resolution_hours_in_words
    end
    association :ticket_states, blueprint: ::Ticket::TicketStatesBlueprint, view: :private_ticket_show, name: :stats, if: -> (_field_name, _obj, options) { options[:include]&.include?('stats') }
    association :requester, blueprint: UserBlueprint, view: :private_ticket_show, if: -> (_field_name, ticket, options) { ticket.requester_id.present? && options[:include]&.include?('requester') }
    association :responder, blueprint: UserBlueprint, view: :summary, if: -> (_field_name, ticket, options) { ticket.responder_id.present? && options[:include]&.include?('responder') }
    field :custom_fields do |obj, options|
      obj.custom_field_mapping(type_cast_num_to_str: options[:type_cast_num_to_str], unescape_ms_field_choice: false)
    end
    field :fd_tkt_id, name: :fd_ticket_id
    field :phone_call_data, if: ->(_field_name, ticket, options) { options[:include]&.include?('phone') && Account.current.freshcaller_linked? && ticket.phone_call.present? } do |ticket|
      { call_id: ticket.phone_call.remote_integratable_id }.merge(ticket.phone_call.config_data)
    end
    include_view :oncall_details
    include_view :status_page_details
    field :employee_onboarding_data, if: ->(_field_name, ticket, _options) { ticket.source.eql?(TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding]) && ticket.onboarding_data.present? } do |ticket|
      ticket.onboarding_data.field_info({ lookup_usr_resp_with_email: true, transform_entity_attachments: true })
    end
    field :employee_offboarding_data, if: ->(_field_name, ticket, _options) { ticket.source.eql?(TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding]) && ticket.offboarding_data.present? } do |ticket|
      { field_data: ticket.offboarding_data.field_info({ lookup_usr_resp_with_email: true, transform_entity_attachments: true }), asset_data: ticket.offboarding_data.asset_data({ transform_entity_attachments: true }), software_data: ticket.offboarding_data.software_data({ transform_entity_attachments: true }) }
    end
    association :requested_for_user, name: :requested_for, blueprint: UserBlueprint, view: :private_ember_mkp_api, if: ->(_field_name, ticket, _options) { ticket.service_request? && ticket.requested_for }
    association :department, blueprint: Itil::DepartmentBlueprint, view: :private_api_show, if: -> (obj, _options) { obj.department }
    field :tags_list, name: :tags
    field :alert_notification_status, if: ->(_field_name, _ticket, options) { options[:alert_notification_status].present? } do |_ticket, options|
      options[:alert_notification_status]
    end
    association :survey_results, blueprint: SurveyResultBlueprint, view: :ticket_survey_score, if: -> (_field_name, ticket, options) { options[:include]&.include?('feedback') && ticket.recent_survey.present? } do |ticket|
      ticket.recent_survey
    end
    field :force_authenticated do |_ticket, options|
      options[:force_auth]
    end
    field :unescaped_status_hash, name: :summary_status
    field :ticket_subject_style, if: ->(_obj, options) { options[:include]&.include?('ticket_status') }, name: :state
    fields :account_id, :assoc_asset_id, :assoc_change_cause_id, :assoc_change_id, :assoc_problem_id, :department_id_value, :impact_name, :import_id, :workspace_id
    field :assoc_changes_ids
    field :assoc_change_causes_ids
    field :archive_ticket?, name: :archived
    field :formatted_hierarchy, name: :hierarchy
    field :email_failure?,  name: :email_failure
    field :requested_items?,  name: :has_requested_items
    field :email_notification_failure?,  name: :email_notification_failure
    field :summary, if: ->(_obj, _options) { Account.current.ticket_summary_enabled? }
    field :summary_meta_details, name: :summary_meta, if: ->(_obj, _options) { Account.current.ticket_summary_enabled? }
    field :post_incident_report_id, if: ->(ticket, _options) { ticket.major_incident? } do |ticket|
      ticket.post_incident_report&.display_id
    end
    field :resolution_notes_details, name: :resolution_notes
    field :tasks_dependency_type, default: Itil::ItTaskDependency::DEPENDENCY_TYPES[:no_dependency]
    fields :ticket_lang, :summary_lang, :resolution_lang
    field :ticket_lang_change
    field :ticket_user_preferences do |_ticket, options|
      options[:ticket_user_preferences] || { reply_translation_toggle_disabled: false }
    end
    field :csat_response_count, if: -> (_ticket, options) { Account.current.csat_survey_serv? && options[:include]&.include?('feedback') } do |ticket|
      WorkspaceStrategies::Helpers::Ticket.fetch(:survey_results, ticket).recently_rated_by_users.count
    end
    include_view :auto_start_timer_key
    field :associated_cis_and_services_ids, if: ->(_obj, _options) { Account.current.itam_powered_from_device42? }
    field :xla_policy_id, if: ->(obj, _options) { Account.current.itsm_ticket_xla_policy? && obj.xla_policy_id.present? }
    field :source_portal_name, if: ->(_obj, _options) { ::Account.current.multiple_portals_itsm_enabled? }
  end

  view :private_properties_show do
    include_view :oncall_details
    include_view :status_page_details
    field :display_id, name: :id
    fields :subject, :requester_id, :responder_id, :created_at, :updated_at, :human_display_id, :from_email, :email_config_id
    fields :status, :source, :priority, :urgency, :impact, :department_id, :group_id, :category, :sub_category, :item_category, :due_by, :workspace_id
    # hack - when ticket_type is changed hierarchy value is update in worker or after_commit callback so sending the new value 0 to avoid
    # 400 validations errors when making call to parent or child tickets api.
    # we send the hierarchy value directly since we retain child tickets even on ticket type change.
    field :hierarchy do |obj, options|
      obj.hierarchy
    end
    field :frDueBy, name: :fr_due_by
    field :requested_for, name: :requested_for_id, if: ->(_field_name, ticket, _options) { ticket.service_request? }
    field :ticket_type, name: :type
    field :description_html, name: :description
    field :description, name: :description_text
    field :planned_start_date, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    field :planned_end_date, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    field :planned_effort, if: ->(_obj, _options) { Account.current.workload_management_enabled? }
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api
    field(:shared_attachment_ids) { nil }
    field :custom_fields do |obj, options|
      obj.custom_field_mapping(type_cast_num_to_str: options[:type_cast_num_to_str], unescape_ms_field_choice: false)
    end
    field :tags_list, name: :tags
    field :unescaped_status_hash, name: :summary_status
    association :requester, blueprint: UserBlueprint, view: :private_ember_mkp_api, if: -> (_field_name, ticket, _options) { ticket.requester_id.present? }
    association :requested_for_user, name: :requested_for, blueprint: UserBlueprint, view: :private_ember_mkp_api, if: ->(_field_name, ticket, _options) { ticket.service_request? && ticket.requested_for }
    # association :department, blueprint: Itil::DepartmentBlueprint, view: :support, if: -> (obj, _options) { obj.department_id }
    association :department, blueprint: Itil::DepartmentBlueprint, view: :private_api_show, if: -> (obj, _options) { obj.department }
    association :ticket_states, blueprint: ::Ticket::TicketStatesBlueprint, view: :private_ticket_show, name: :stats
    field :resolution_time_taken do |ticket|
      ticket.ticket_resolution_time_taken? ? ticket.resolution_hours_in_words : nil
    end
    field :ticket_subject_style, name: :state
    field :summary, if: ->(_obj, _options) { Account.current.ticket_summary_enabled? }
    field :summary_meta_details, name: :summary_meta, if: ->(_obj, _options) { Account.current.ticket_summary_enabled? }
    field :resolution_notes_details, name: :resolution_notes
    include_view :auto_start_timer_key
  end

  view :association_info do
    fields :id, :display_id, :requester_id, :owner_id, :group_id, :department_id, :subject, :priority, :impact
    fields :deleted, :created_at, :updated_at, :email_config_id, :category, :sub_category, :item_category
    field :status_hash, name: :status
  end

  view :associated_change do
    include_view :association_info
    fields :release_id, :risk, :change_type, :approval_status, :cc_email, :planned_start_date, :planned_end_date
  end

  view :associated_problem do
    include_view :association_info
    fields :change_id, :due_by, :known_error
  end

  view :api_association do
    field :display_id, name: :id
    fields :human_display_id, :subject, :status, :workspace_id
    field(:status_name) { |ticket, _options| CGI.unescapeHTML(ticket.status_name) }
  end

  view :requester_timeline do
    fields :id, :display_id, :human_display_id, :subject, :deleted, :updated_at
    field :ticket_type, name: :type
    field :unescaped_status_hash, name: :status
    association :requester, blueprint: UserBlueprint, view: :basic
    association :responder, blueprint: UserBlueprint, view: :basic, default: nil
  end

  view :associated_tickets do
    include_view :api_association
    fields :ticket_type, :requester_id, :priority, :due_by, :created_at, :priority_name
    field :permissions, if: -> (_obj, _options) { User.current.present? } do |obj, _options|
      { can_detach_association: User.current.has_ticket_permission?(obj) }
    end
  end

  view :archived_associated_tickets do
    include_view :api_association
    fields :ticket_type, :requester_id, :priority, :due_by, :created_at, :priority_name
    field :archive_ticket?, name: :archived
  end

  view :mapped_tickets_view do
    fields :human_display_id, :display_id, :subject, :responder_id, :due_by, :workspace_id
    field :unescaped_status_hash, name: :status
  end

  view :related_tickets_view do
    field :display_id, name: :id
    fields :human_display_id, :subject, :due_by, :created_at, :deleted, :spam
    field :requester_summary, name: :requester
    field :unescaped_status_hash, name: :status
    field :priority_hash, name: :priority
    field :ticket_subject_style, name: :state
    field :archive_ticket?, name: :archived
    association :predecessor_ticket, blueprint: ::Ticket::TicketBlueprint, view: :mapped_tickets_view, default: nil do |ticket|
      ticket.archive_ticket? ? Helpdesk::Archived::Ticket.get_sudo_archived_object(ticket).predecessor_archived_ticket : ticket.predecessor_ticket
    end
    fields :cc_email, :fr_escalated, :frDueBy, :isescalated, :group_id, :item_category, :owner_id, :responder_id, :source, :sub_category, :ticket_type, :updated_at, :status_stop_sla_timer, :workspace_id
  end

  view :recent_tickets do
    fields :responder_id, :source, :created_at, :subject, :due_by, :human_display_id, :deleted, :status
    field(:status_name) { |ticket, _options| CGI.unescapeHTML(ticket.status_name) }
    field :active?, name: :is_active
    field :display_id, name: :id
    field :description, name: :description_text
    field :requester_summary, name: :requester
    field(:group_name) { |ticket, _options| ticket.group&.name }
    field :agent_name, name: :responder_name
    field :priority_hash, name: :priority
    field :ticket_subject_style, name: :state
    association :ticket_states, blueprint: ::Ticket::TicketStatesBlueprint, view: :default_board_view, name: :stats
  end
  # Slack Integrations - END

  # Freshdesk Integration

  view :fd_ticket_show do
    field :display_id, name: :id
    field :status_name, name: :status
    field :requester_name, name: :requester
    field(:group) { |ticket, _options| ticket.group&.name }
    field(:agent) { |ticket, _options| ticket.responder&.name }
    field :priority_name, name: :priority
    field :source_name, name: :source
    field :urgency_name, name: :urgency
    field :impact_name, name: :impact
    field :department_name, name: :department
    field :fd_tkt_id, name: :fd_ticket_id
    field(:requester_email) { |ticket, _options| ticket.requester.email }
    fields :due_by, :created_at, :updated_at, :ticket_type, :subject, :description, :description_html, :category, :sub_category, :item_category, :requester_id
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    transform FieldTransformer
  end

  view :fd_integration_req_items do
    field :items do |t|
      t.requested_catalog_items_from_non_archived_ws.includes(:item).each_with_object([]) do |ri, array|
        array << {
            name: ri.item.name,
            price: ri.item.is_cost_visible? ? "#{Account.current&.currency_symbol}#{'%.2f' % ri.requested_item_cost}" : nil,
            description: ri.item.description,
            icon_url: ri.item.icon_url,
            stage_name: ri.stage_name,
            quantity: ri.quantity
        }
      end
    end
  end

  view :fd_ticket_info do
    fields :id
    field :subject, if: ->(_field_name, ticket, _options) { ticket.dig('meta', 'field_info').detect { |field| field['name'] == 'subject' }&.dig('displayed_to_customers') }
    field(:agent) { |ticket| ticket.dig('responder', 'name') || '-' }
    field(:agent_key, if: ->(ticket, _options) { ticket.dig('meta', 'field_info').detect { |field| field['name'] == 'responder_id' }&.dig('displayed_to_customers') }) { |ticket| ticket.dig('meta', 'field_info').detect { |x| x['name'] == 'responder_id' }['label'] }
    field(:status) { |ticket| ticket.dig('resolved_properties', 'status_name') }
    field(:status_key, if: ->(ticket, _options) { ticket.dig('meta', 'field_info').detect { |field| field['name'] == 'status' }&.dig('displayed_to_customers') }) { |ticket| ticket.dig('meta', 'field_info').detect { |x| x['name'] == 'status' }['label'] }
    field(:due_by) { |_ticket, options| options[:due_by] }
    field(:due_by_key) { I18n.t('js_translations.fs-fd.due') }
  end

  view :ember_fd_ticket_info do
    fields 'id', 'subject', 'description', 'requester', 'meta', 'resolved_properties', 'attachments', 'due_by', 'created_at'
    field(:agent) { |ticket| ticket.dig('responder', 'name') || '-' }
    field(:ticket) { |_ticket, options| options[:id] }
    field(:conv_visibility) { |_ticket, options| options[:conv_visibility] }
  end

  view :ticket_filter_view do
    include_view :workload_attributes
    include_view :common_fields
    fields :priority, :source, :status, :created_at, :updated_at, :workspace_id
    field :requested_for, name: :requested_for_id
    field(:to_emails) { |ticket, _options| ticket.schema_less_ticket.try(:to_emails) }
    field :display_id, name: :id
    field :status_name
    field :ticket_type, name: :type
    field(:description) { |ticket, _options| ticket.ticket_body&.description_html }
    field(:description_text) { |ticket, _options| ticket.ticket_body&.description }
    field :created_by, if: ->(_obj, _options) { Account.current.created_by_field? }
    transform CustomFieldTransformer
  end

  view :oncall_details do
    field :acknowledged_by_id, if: ->(_field_name, ticket, _options) { ticket.oncall_ticket? }
    field :acknowledged_at, if: ->(_field_name, ticket, _options) { ticket.oncall_ticket? }
  end

  view :status_page_details do
    field :status_page_ref_id, if: ->(_field_name, ticket, _options) { ticket.status_page_ticket? }
  end

  view :service_bot_oncall_ticket do
    include_view :service_bot_ticket_confirmation
    field(:private_note_privilege) { |_ticket, options| options.dig(:options, :private_note_privilege) }
    field(:description) { |t| t.description.truncate(ServiceBot::Constants::TRUNCATED_TEXT_SIZE) }
    field :group, if: ->(_field_name, _ticket, _options) { Helpdesk::TicketField.visible_to_user?(field_name: 'group') } do |ticket|
      { id: ticket.group_id, name: ticket.group_name } if ticket.group_id
    end
    association :acknowledged_by, blueprint: UserBlueprint, view: :basic
  end

  view :knowledge_cue_ticket do
    field :display_id, name: :ticket_display_id
    fields :subject, :created_at, :human_display_id
    field :group_name, if: ->(_field_name, _ticket, options) { options[:associations].present? && options[:associations].include?(:group) }
    field :status_name, if: ->(_field_name, _ticket, options) { options[:associations].present? && options[:associations].include?(:ticket_status) }
    field :responder_name, if: ->(_field_name, _ticket, options) { options[:associations].present? && options[:associations].include?(:responder) } do |ticket|
      ticket.responder_fetch_selected_only&.name || 'No Agent'
    end
    association :responder, name: :responder, blueprint: UserBlueprint, view: :ticket_responder_details
  end

  view :gantt do
    fields :id, :display_id, :human_display_id, :subject, :status, :priority, :responder_id, :planned_start_date, :planned_end_date, :due_by, :status_category, :planned_effort, :workspace_id
    field :ticket_type, name: :type
    association :responder, blueprint: UserBlueprint, view: :people_filter, if: ->(_field_name, _ticket, _options) { Helpdesk::TicketField.visible_to_user?(field_name: 'agent') && _ticket.responder_id.present? }
    field :is_editable do |ticket|
      User.current.privilege?(:edit_ticket_properties, ticket)
    end

    view :ticket_requested_items do
      field :requested_items do |ticket|
        ticket.requested_catalog_items_from_non_archived_ws.each_with_object([]) do |requested_item, output|
          output << {
            name: requested_item.item.name,
            quantity: requested_item.item.is_quantity_visible? ? requested_item.quantity.to_s : '--',
            price: requested_item.item.is_cost_visible? ? "#{Account.current.currency_symbol}#{'%.2f' % requested_item.requested_item_cost}" : '--',
          }
        end
      end
    end

    field :effort_per_day, if: ->(_field_name, _change, _options) { _options[:include_attrs]&.include?('effort_per_day') } do |entity, _options|
      _options[:effort_per_day_hash][entity.id]
    end
  end

  view :service_bot_update_properties_view do
    include_view :channel_common_fields
    field :description do |obj|
      obj.description&.truncate(200)
    end
  end

  view :common_ticket_collaboration_fields do
    field :ticket_attachments, name: :attachments  do |ticket|
      ticket.attachments.map do |attachment|
        {
          name: attachment.content_file_name,
          link: attachment.expiring_url(:original, 7.days.to_i)
        }
      end
    end
    field(:public_url) do |ticket, options|
      Rails.application.routes.url_helpers.public_ticket_url(ticket.access_token, host: ticket.portal_host(options[:request_host]), protocol: ticket.url_protocol )
    end
  end

  view :service_bot_collab_ticket do
    include_view :service_bot_ticket
    include_view :common_ticket_collaboration_fields
    field :description do |obj|
      obj.description.truncate(ServiceBot::Constants::SLACK_MAX_TEXT_SIZE)
    end
  end

  view :service_bot_collab_ticket_agent_show do
    include_view :service_bot_collab_ticket
    association :requested_catalog_item, blueprint: ::Ticket::RequestedItemBlueprint, view: :contextual_collab_agent_view do |obj|
      obj.requested_catalog_items.first
    end
    field :default_fields do |ticket|
      Ticket::ServiceObjects::TicketCollaboration.new(ticket).default_fields_collaboration(true).map { |field| Itil::Approval::ApprovableCustomFieldHelper.new(field: field).call }.compact
    end
  end

  view :service_bot_collab_ticket_requester_show do
    include_view :service_bot_collab_ticket
    association :requested_catalog_item, blueprint: ::Ticket::RequestedItemBlueprint, view: :contextual_collab_requester_view do |obj|
      obj.requested_catalog_items.first
    end
    field :total_cost do |ticket|
      "#{Account.current&.currency_symbol} #{'%.2f' % (ticket.has_requested_items_with_visible_cost? ? ticket.service_request_cost : 0)}"
    end
    field :default_fields do |ticket|
      Ticket::ServiceObjects::TicketCollaboration.new(ticket).default_fields_collaboration(false).map { |field| Itil::Approval::ApprovableCustomFieldHelper.new(field: field).call }.compact
    end
  end

  view :incident_collab_ticket do
    include_view :common_ticket_collaboration_fields
    fields :human_display_id, :subject
  end

  view :incident_collab_ticket_requester_show do
    include_view :incident_collab_ticket
    field :view_all_fields do |ticket|
      Ticket::ServiceObjects::TicketCollaboration.new(ticket).view_all_fields_collaboration.map do |field|
        next if field[:type] == 'multi_select_dropdown' && field[:value].empty?
        Itil::Approval::ApprovableCustomFieldHelper.new(field: field).call
       end.compact
      end
  end

  view :incident_collab_ticket_agent_show do
    include_view :incident_collab_ticket
    field :workspace_name
    field :custom_fields do |ticket|
      ticket.custom_field_hash_v2.map do |field|
        next if field[:type] == 'multi_select_dropdown' && field[:value].empty?
        Itil::Approval::ApprovableCustomFieldHelper.new(field: field).call
       end.compact
    end
    field :default_fields do |ticket|
      Ticket::ServiceObjects::TicketCollaboration.new(ticket).default_fields_collaboration(true).map { |field| Itil::Approval::ApprovableCustomFieldHelper.new(field: field).call }.compact
    end
  end

  view :parent_autocomplete do
    include_view :basic
    field :human_display_id, name: :name
  end

  view :ams_basic do
    field :display_id, name: :id
    fields :human_display_id
  end

  view :ams_search do
    include_view :ams_basic
    field :id, name: :ref_id
    fields :subject, :created_at, :due_by, :requester_name
  end

  view :service_association do
    fields :id, :display_id, :human_display_id, :priority, :status, :subject,
           :workspace_id, :requester_name, :created_at, :updated_at, :status_name, :priority_name
    field :archive_ticket?, name: :archived, if: ->(_obj, _options) { Account.current.ticket_archival? }
  end

  view :onboarding_ticket_fields do
    fields :id, :display_id, :human_display_id
    field :total_child_tickets do |obj, options|
      options[:active_child_tickets][obj.id] || 0
    end
    field :closed_child_tickets do |obj, options|
      options[:closed_child_tickets][obj.id] || 0
    end
  end

  view :offboarding_ticket_fields do
    fields :id, :display_id, :human_display_id
    field :total_child_tickets do |obj, options|
      options[:active_child_tickets][obj.id] || 0
    end
    field :closed_child_tickets do |obj, options|
      options[:closed_child_tickets][obj.id] || 0
    end
  end

  view :suggested_similar_ticket_details do
    field :display_id, name: :id
    field :human_display_id
  end

  view :resolved_similar_ticket do
    fields :id, :display_id
  end

  view :similar_ticket_details_view do
    include_view :related_tickets_view
    field :display_id
    field :related_tickets_count
    field :problems_count
    field :hierarchy
  end

  view :channel_api do
    fields :id, :display_id, :human_display_id, :subject, :status, :source, :group_id, :workspace_id, :owner_id, :responder_id, :due_by
    association :requester, blueprint: UserBlueprint, view: :service_bot
    association :requested_for, blueprint: UserBlueprint, view: :service_bot do |obj|
      obj.requested_for_user if obj.service_request?
    end
  end

  view :approvals_service_view do
    include_view :polymorphic_associated_skeleton
    excludes :requester_id, :requester_name
    field :base_url do |ticket|
      "#{Account.current.url_protocol}://#{ticket.portal_host}"
    end
    field :requester, if: -> (ticket, _options) { ticket.requester } do |ticket, _options|
      requester = ticket.requester
      requester.blueprint.render_as_hash(requester, view: :basic)
    end
  end

  view :time_tracking_service_view do
    fields :display_id, :human_display_id, :subject, :deleted, :spam
  end

  view :related_ticket_info do
    field :id do |obj|
      obj.display_id
    end
    fields :subject
    field :status do |obj|
      obj.status_name
    end
    field :priority do |obj|
      ::TicketConstants::PRIORITY_NAMES_BY_KEY[obj.priority]
    end
    field :agent do |obj|
      obj.responder&.email
    end
    field :requester do |obj|
      obj.requester_info
    end
  end

  view :va_portal_ticket_card do
    fields :id
    fields :display_id
    fields :human_display_id
    field :subject, name: :title
    field :requester_status_name, name: :status
    field :created_at, name: :created_on
    field :status, name: :status_id
    field :agent_name, name: :assigned_to
    field :ticket_type, name: :type
  end

  view :auto_start_timer_key do
    field :first_time_visit?, name: :auto_start_timer, if: ->(_obj, _options) { Account.current.advanced_time_tracking? }
  end

  view :workflow_evaluator_view do
    fields :source, :ticket_type, :subject, :priority, :urgency, :impact, :status, :status_name, :department_name, :planned_effort
    field :human_display_id, name: :id
    field :display_id, name: :id_numeric
    field :description_html, name: :description
    field :category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :item_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    field :sub_category, if: ->(_obj, _options) { Account.current.features_included?(:default_category) }
    association :responder, blueprint: UserBlueprint, view: :workflow_evaluator_user_basic_view, default: nil, name: :agent
    association :requester, blueprint: UserBlueprint, view: :workflow_evaluator_user_basic_view, default: nil
    association :group, blueprint: GroupBlueprint, view: :workflow_evaluator_view, default: nil
    field :multi_select_values do |ticket, _options|
      ticket.multi_select_values&.multi_dropdown_data
    end
    field :lookup_field_values do |ticket, _options|
      ticket.additional_data.as_json(root: false)
    end
    field :planned_start_date, datetime_format: ->(planned_start_date) { planned_start_date&.utc }
    field :planned_end_date, datetime_format: ->(planned_end_date) { planned_end_date&.utc }
    field :created_at, datetime_format: ->(created_at) { created_at&.utc }
    transform TicketEvaluatorTransformer
  end
end
