# frozen_string_literal: true
class UserBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :name, :email, :language, :time_zone, :active, :job_title, :phone, :mobile,
           :user_role, :import_id, :address, :deleted, :deleted_at, :whitelisted, :helpdesk_agent,
           :location_id, :time_format, :vip_user
    field :api_key_enabled
  end

  view :association do
    include_view :associated_skeleton
    fields :description, :location_name, :reporting_manager, :department_names, :emails
    field :department_head, name: :can_see_all_tickets_from_associated_departments
    field :custom_field_hash_v2, name: :custom_fields
  end

	view :skeleton do
  		fields :last_login_at, :last_request_at, :current_login_at, :last_login_ip, :current_login_ip,
           :login_count, :failed_login_count, :blocked, :blocked_at, :reporting_manager_id
		field :forgotten?, name: :forgotten
    end

  view :central_skeleton do
    include_view :skeleton
    fields :description, :domain_name, :emails, :phone_stripped, :mobile_stripped,  :department_ids, :requester_group_ids, :agent_group_ids, :first_name, :last_name, :external_id
    field :requester_access
    field :work_schedule_id, if: ->(_obj, _options) { Account.current.route_iq_enabled? }
    field :agent_license_type, if: ->(_obj, _options) { Account.current.route_iq_enabled? }
    field(:location_name) { |user| user.get_location_name }
    field(:belongs_to_workspace_ids) { |user| user.workspace_users.pluck(:workspace_id) }
    field(:belongs_to_workspace_names) { |user| user.member_workspaces.pluck(:name) }
    field(:belongs_to_workspace_statuses) { |user| user.member_workspaces.pluck(:state) }
    field(:portal_ids) { |user| portal_list = user.portals.ids; Rails.logger.info("User #{user.id} has portal ids: #{portal_list}"); portal_list }
    field(:ticket_workspace_head_ids, name: :can_see_all_tickets_from_associated_workspace_ids, account_mode: :msp)
  end

	view :summary do
    fields :id, :name, :email
	end

  view :sharer_fields do
    include_view :summary
    field :avatar_url
    field :email_subscription do |user, options|
      options[:cc_emails].include?(user.email)
    end
  end

  view :user_list do
    include_view :summary
    field :avatar_url
  end

  view :pir_sharer_fields do
    include_view :summary
    field :avatar_url
    field :agent do |user|
      user.agent?
    end
    field :created_at do |user, options|
      options[:created_at_map]&.[](user.id)
    end
  end

  view :summary_with_suffix_name do
    fields :id, :email
    field :name do |user|
      user.deactivated_name_without_suffix_name
    end
  end

  view :basic do
    fields :id, :name
  end

  view :basic_with_suffix_name do
    fields :id
    field :name do |user|
      user.deactivated_name
    end
  end

  view :central_associations do
    association :agent, blueprint: AgentBlueprint, view: :associated_skeleton
    association :user_emails, blueprint: UserEmailBlueprint, view: :associated_skeleton
    field :agent_access_hash, name: :agent_access
    field :reporting_manager_hash, name: :reporting_manager
    field :location_hash, name: :location
    field :journey_request_hash, name: :journey_request, if: -> (user, _options) { user.user_role.eql?(User::USER_TYPE_CODE[:guest_user]) }
	end
  view :central_heavy_fields do
    fields :email, :first_name, :last_name, :phone, :mobile, :job_title, :time_zone, :language, :workspace_ids, :department_names, :department_head, :change_department_head
    field :custom_field_hash_v2, name: :custom_fields
    field(:abilities) { |user| user.abilities }
    field( :bundle_id ) { Account.current.freshid_bundle_id }
    field(:fr_account_id) { Account.current.fr_app.nil? ? nil : Account.current.fr_app.configs[:inputs][:fr_account_id] }
    field(:analytics_opt_in) { |user| !user.analytics_disabled?.to_s.to_bool }
    field(:freshid_user_id) { |user| user.freshid_uuid }
    field :theme_preference
  end
  view :support do
    fields :id, :name, :active
    field(:avatar_url) { |user| user.avatar_url_with_expiry(:thumb, nil, 300) }
  end

  view :support_profile do
    field(:avatar_url) { |user| user.avatar_url_with_expiry(:thumb, nil, 300) }
    field(:avatar_id) { |user| user.avatar.try(:id) }
    association :delegation, blueprint: Itil::DelegationBlueprint, view: :support
  end

  view :support_freshid do
    include_view :support_profile
    transform UserFieldTransformer
  end

  view :support_business_rules do
    fields :department_ids, :reporting_manager_id
    field(:group_ids) { |user| user.agent? ? user.group_ids : user.requester_group_ids }
    field :requester_group_ids
    field :workspace_ids
    field(:role_ids) { |user| user.active_role_ids }
    transform BusinessRulesTransformer
  end

  view :support_placeholders do
    fields :first_name, :last_name, :email, :address, :location_name, :job_title,
           :mobile, :reporting_manager, :time_zone, :description, :phone
    field( :language) { |user, _options| Language.by_code(user.language || I18n.default_locale).name }
    field :avatar_url, name: :profile_pic
    field :name, name: :full_name
    field :id, name: :user_id
    field :user_time_format, name: :time_format
    field(:departments) do |user|
      user.departments.as_blueprint(view: :support)
    end
    field :helpdesk_agent?, name: :is_agent
    field :department_head?, name: :is_dept_head
    field :view_department_changes_in_portal?, name: :view_changes_in_portal
    field :occassional_agent_without_daypass?, name: :occassional_agent_without_daypass
    field :member_workspace_ids, name: :workspace_ids, account_mode: :msp
    field :custom_field, name: :custom_fields
    field(:is_assumed_user) { |_user, options|  !!options[:is_assumed_user] }
    field(:department) { |user, _options| user.departments.first&.name }
  end

  # view :user_info do
  #   include_view :summary
  #   excludes :email
  # end

  # Will use this after n+1 is fixed in summary view
  # view :app_widget_data do
  #   fields :id, :name, :email
  # end
  view :api_v2 do
    include_view :user_attribute
    fields :first_name, :last_name, :external_id
    field :work_schedule_id, if: ->(_user, _options) { Account.current.work_schedule_enabled? } do |user|
      user.work_schedule_id
    end
    field :email, name: :primary_email
    field :phone, name: :work_phone_number
    field :mobile, name: :mobile_phone_number
    field(:secondary_emails) { |user| user.user_emails.reject(&:primary_role).map(&:email) }
    field(:department_ids) { |user| user.department_users.map(&:department_id) }
    field(:department_names) { |user| user.get_department_names }
    field :department_head, name: :can_see_all_tickets_from_associated_departments
    field :change_department_head, name: :can_see_all_changes_from_associated_departments, account_mode: :itsm
    field :vip_user
    fields :reporting_manager_id, :address, :time_zone, :time_format, :language, :location_id
    field :description, name: :background_information
    field(:custom_fields) { |user| user.viewable_custom_field_with_values.each_with_object({}) { |(k, v), obj| obj[k[3..-1]] = v.kind_of?(String) ? CGI.unescapeHTML(v) : v } }
    field :active, name: :has_logged_in
    field(:is_agent) { |user| user.agent? }
    field(:location_name) { |user| user.get_location_name }
    field(:belongs_to_workspace_ids, account_mode: :msp) { |user| user.workspace_users.pluck(:workspace_id) }
    field :ticket_workspace_head_ids, name: :can_see_all_tickets_from_associated_workspace_ids, account_mode: :msp
  end

  view :api_v2_private do
    include_view :api_v2
    fields :name, :reporting_manager, :avatar_url, :blocked
    field(:contact_group_names) { |user| user.requester_groups.pluck(:name) }
    field(:belongs_to_workspace_names, account_mode: :msp) { |user| user.member_workspaces.pluck(:name) }
    field(:total_assigned_tickets, account_mode: :msp) { |user| user.tickets.count }
    field :ticket_workspace_head, name: :can_see_all_tickets_from_associated_workspaces, account_mode: :msp
    field :get_tag_names, name: :tags, account_mode: :msp
    field(:analytics_opt_in, account_mode: :msp) { |user| !user.analytics_disabled? }
    field :spam?, name: :spam
  end

  view :employee_journey_internal do
    include_view :private_ember_mkp_api
    fields :requester_group_ids, :agent_group_ids, :location_name, :secondary_emails, :reporting_manager, :user_role, :department_ids, :workspace_ids
    field :forgotten?, name: :forgotten
    field(:is_admin) { |user| user.privilege?(:admin_tasks) }
    field(:workspace_privileges, if: ->(_user, options) { options[:include_ws_prv] }) { |user| user.jrny_workspace_privileges(false) }
    field(:jny_admin_privileges, if: ->(_user, options) { options[:include_jny_admin_priv] }) { |user| user.jrny_admin_privileges }
    excludes :is_system
  end

  view :channel_internal_basic do
    fields :id, :name, :avatar_url
    field(:email) { |user, options| (options[:get_guest_user_email] && ![nil, User::USER_TYPE_CODE[:system_user]].include?(user.user_role)) ? user.jrny_guest_user_info&.dig(:email) : user.email }
    association :delegation, blueprint: Itil::DelegationBlueprint, view: :support, if: ->(_user, options) { options[:include_delegation] }
  end

  view :journey_guest_user_details do
    fields :id, :phone, :user_role, :jrny_guest_user_info
    field(:name) { |user| user.guest_user_name }
  end

  view :user_attribute do
    fields :id, :job_title, :reporting_manager_id, :location_id, :created_at, :updated_at
    field :active do |obj|
      !obj.deleted
    end
  end

  view :private_show do
    include_view :user_attribute
    fields  :name, :email, :avatar_url, :phone, :mobile
    fields :secondary_emails, :deleted
    field :helpdesk_agent?, name: :agent
    field :department_id do |obj|
      obj.department_users.first&.department_id
    end
    field :deactivated_user?, name: :deactivated
    field(:is_agent) { |user| user.agent? }
    field :active, name: :has_logged_in
    fields :created_at, :updated_at
  end

  view :private_itil_note_show do
    include_view :support
    fields :vip_user, :job_title, :phone, :email, :mobile, :location_id, :deleted
    field :helpdesk_agent?, name: :is_agent
    field :deactivated_user?, name: :deactivated
  end

  view :private_note_show do
    include_view :private_itil_note_show
    association :location, blueprint: Cmdb::LocationBlueprint, view: :parent_location_details, if: -> (user, _options) { user.location_id.present? }
  end

  view :service_bot do
    fields :id, :name, :email
  end

  view :me do
    include_view :summary
    field :agent?, name: :agent
    field :admin do |user|
      user.privilege?(:admin_tasks)
    end
    field :msp_account do |user|
      user.account.msp_enabled?
    end
    field :freshid_user_id, name: :fresh_id
    field :active
    field :virtual_agent do |user|
      user.account.virtual_agent_with_esm?
    end
    field :user_experience do |user|
      user.customer? && !Account.current.features_included?(:virtual_agent) && AccountConstants::BOT_ALLOWED_PLANS_FOR_REQUESTER.include?(Account.current.plan_name)
    end
  end

  view :primary_contact_details do
    include_view :summary
    fields :mobile, :phone
  end

  view :requester_ticket_filter do
    include_view :basic
    field :deleted
  end

  view :autocomplete do
    include_view :requester_ticket_filter
    field :member_workspaces, name: :workspace, if: ->(_field_name, _user, options = {}) { options.fetch(:include_workspace, true) } do |user|
      user.member_workspaces.present? ? WorkspaceBlueprint.render_as_hash(user.member_workspaces.first, view: :autocomplete) : {}
    end
  end

  view :ticket_index do
    include_view :primary_contact_details
    field :deleted
    field :forgot?, name: :forgotten
  end

  view :requester_ticket_index do
    include_view :ticket_index
    fields :job_title, :vip_user, :location_id, :location_name, :helpdesk_agent
    field(:avatar_url) { |obj| obj.avatar_url_with_expiry(:thumb, nil, 300) }
  end

  view :private_ember_mkp_api do
    fields :id, :first_name, :last_name, :name, :job_title, :phone, :mobile, :location_id, :avatar_url, :reporting_manager_id, :vip_user,
           :helpdesk_agent, :description, :department_names, :active, :address, :created_at, :language, :time_zone, :deleted, :updated_at, :external_id, :time_format
    field :custom_field, name: :custom_fields
    field(:email) { |user, options| (options[:get_guest_user_email] && ![nil, User::USER_TYPE_CODE[:system_user]].include?(user.user_role)) ? user.jrny_guest_user_info&.dig(:email) : user.email }
    field :user_role, name: :is_system
    field :forgotten?, name: :forgotten
    field :belongs_to_workspace_ids, account_mode: :msp
    association :location, blueprint: Cmdb::LocationBlueprint, view: :parent_location_details, if: -> (user, _options) { user.location_id.present? }
  end

  view :private_ticket_show do
    include_view :private_ember_mkp_api
    fields :change_department_head, :department_head, :secondary_emails
    field :departments do |user|
      user.departments.as_blueprint(view: :support)
    end
  end

  view :bootstrap_api do
    include_view :private_ember_mkp_api
    fields :medium_avatar, :original_avatar
    field :department_head, name: :can_see_all_tickets_from_associated_departments
    field :change_department_head, name: :can_see_all_changes_from_associated_departments
    field :ticket_workspace_head?, name: :can_see_all_tickets_from_associated_workspaces, account_mode: :msp
  end

  view :my_info do
    fields :id, :first_name, :last_name, :name, :job_title, :phone, :mobile, :description,
           :address, :time_zone, :external_id, :time_format, :email
    field( :language) { |user, _options| Language.by_code(user.language || I18n.default_locale).name }
    field :custom_field, name: :custom_fields
    field :user_role, name: :is_system
    field(:department) { |user, _options| user.department_names.first }
    field(:location_name) { |user, _options| user.location&.name }
    association :location, blueprint: Cmdb::LocationBlueprint, view: :parent_location_details, if: -> (user, _options) { user.location_id.present? }
  end

  view :itil_details_show do
    fields :id, :first_name, :last_name, :name, :job_title, :email, :phone, :mobile, :location_id, :avatar_url, :reporting_manager_id, :vip_user, :helpdesk_agent, :active, :created_at, :updated_at, :deleted
    field :forgotten?, name: :forgotten
    association :location, blueprint: Cmdb::LocationBlueprint, view: :parent_location_details, if: -> (user, _options) { user.location_id.present? }
    association :parent, blueprint: UserBlueprint, view: :basic
  end

  view :agents_private_api do
    fields :deleted, :helpdesk_agent, :created_at, :updated_at
    field :belongs_to_workspace_ids, account_mode: :msp
  end

  view :ember_bootstrap do
    include_view :primary_contact_details
    field(:name) { |obj| CGI.unescapeHTML(obj.name) }
    fields :deleted, :time_zone
    field(:group_ids) do |obj|
      obj.agent_groups.each_with_object([]) do |obj, arr|
        arr << obj.group_id if obj.group.agent_group?
      end
    end
    field(:member_of) do |obj|
      obj.agent_groups.each_with_object([]) do |obj, arr|
        arr << obj.group_id if obj.group.agent_group? && !obj.observer
      end
    end
    field :work_schedule_id, if: ->(_obj, _options) { Account.current.work_schedule_enabled? }
    field :agent_permissible_workspace_ids, name: :workspace_ids
    field :business_agent?, name: :business_agent
  end

  view :requester_ticket_board do
    include_view :requester_ticket_index
    excludes :avatar_url, :location_id
  end

  view :ticket_responder_details do
    fields :id, :name, :email, :job_title, :avatar_url
  end

  view :route_iq_agent_data do
    fields :id, :name, :email, :avatar_url
    association :work_schedule, blueprint: WorkScheduleBlueprint, view: :basic_info, if: ->(_name, _obj, _options) { Account.current.work_schedule_enabled? }
  end

  view :oncall_schedule do
    fields :id, :name, :email, :avatar_url
  end

  view :internal_user_contact_details do
    include_view :primary_contact_details
    field :helpdesk_agent, name: :agent
    field :deleted
  end

  view :ocs_internal do
    include_view :primary_contact_details
    excludes :id
    field :deleted
    field :helpdesk_agent, name: :agent
    field :id, name: :product_user_id
    field(:group_ids) { |obj| obj.group_ids.join(',') }
  end

  view :user_search do
    fields :name, :email
  end

  view :people_filter do
    fields :id, :name, :email, :avatar_url, :time_zone
    association :business_calendar, blueprint: BusinessCalendarBlueprint, view: :workload
  end

  view :config_export do
    fields :first_name, :last_name, :email, :job_title, :time_zone, :language, :vip_user, :address, :time_format, :custom_field, :helpdesk_agent, :deleted, :phone,
           :mobile, :description, :secondary_emails, :tag_names, :department_head, :change_department_head, :external_id, :blocked, :single_access_token
    field :api_key_enabled
    field(:location) { |user| user.location&.api_name }
    field(:work_schedule) { |user| user.work_schedule&.api_name }
    field(:departments) { |user| user.departments.map(&:api_name) }
    field(:reporting_manager) { |user| user.reporting_manager&.api_name }
    field(:parent_id) { |user| user.parent&.api_name }
    association :workload_configs, blueprint: UserLoadConfigBlueprint, view: :module_load_config, if: ->(_obj, _options) { Account.current.route_iq_enabled? }
  end

  view :config_dependencies do
    association :work_schedule, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :location, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :departments, blueprint: InstanceManagement::EntityDependencyBlueprint
    association :reporting_manager, blueprint: InstanceManagement::EntityDependencyBlueprint do |user, _options|
      user.reporting_manager&.im_dependency_root
    end
    transform InstanceManagement::DependencyTransformer
  end

  view :support_v2_mobile do
    fields :id, :name, :email
    field(:group_ids) { |user, options| options[:group_map][user.id] || [] }
    field(:agent) { |user| user.agent? }
  end

  view :approvals_service_view do
    include_view :associated_skeleton
  end

  view :requester_group_member do
    fields :id, :first_name, :last_name, :email
    field :belongs_to_workspace_ids, account_mode: :msp
  end

  view :channel_api_group_member do
    include_view :basic
    field :email
    field :freshid_user_id
    field :time_zone
  end

  view :entity_meta_data do
    fields :id, :email, :phone, :helpdesk_agent
    field(:name) { |user, options| options[:show_deactivated_name] ? user.deactivated_name : user.name }
    field :member_workspaces, name: :belongs_to_workspaces, if: ->(_user, options) { options[:include_workspace_data] } do |user, _options|
      WorkspaceBlueprint.render_as_hash(user.member_workspaces, view: :autocomplete)
    end
    field :contract_privilege, if: ->(_user, options) { options[:include_contract_privilege] } do |user, _options|
      user.privilege?(:view_contracts)
    end
  end

  view :workflow_user_evaluator_view do
    fields :id, :name, :first_name, :last_name, :email, :reporting_manager_id
    field(:reporting_manager_name) { |user| user.reporting_manager&.name }
    field(:custom_fields) { |user| user&.custom_field_hash_v2&.map { |cf| { cf[:name] => cf[:value] } } }
    field :department_ids, name: :dept_ids
    field(:dept_names) { |user| user.get_department_names }
  end

  view :workflow_requester_evaluator_view do
    fields :job_title, :vip_user, :language, :time_zone
    include_view  :workflow_user_evaluator_view
    field :requester_group_ids, name: :wf_requester_groups
  end

  view :workflow_evaluator_id_name_view do
    fields :id, :name
  end

  view :workflow_evaluator_user_basic_view do
    fields :id, :name, :first_name, :last_name, :email
  end
end
