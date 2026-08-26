class AgentBlueprint < ApplicationBlueprint

  view :basic do
    fields :user_id, :name
  end

  view :associated_skeleton do
    fields :email, :occasional, :available
    field(:scoreboard_level) { |agent| agent.agent_level&.read_attribute(:name) }
    field :license_type
  end

  view :basic_email_info do
    field :user_id, name: :id
    fields :first_name, :last_name, :email
  end

  view :basic_info do
    field :id, name: :agent_id
    fields :first_name, :last_name
  end

  view :api_v2 do
    fields :first_name, :last_name, :email, :occasional, :job_title,
           :time_zone, :time_format, :language, :location_id, :reporting_manager_id, :address, :created_at, :external_id
    # Use user's updated_at for consistency with search service filtering
    field(:updated_at) { |agent| agent.user.updated_at }
    field :wrapped_license_type, name: :license_type, if: ->(_field_name, _user, _options) { Account.current.business_agent_type_addon? }
    field(:location_name) { |agent| agent.user.get_location_name }
    field :work_schedule_id, if: ->(_field_name, _user, _options) { Account.current.work_schedule_enabled? }
    field :user_id, name: :id
    # agent_id: for channel APIs and for private API; omit for public api_v2
    field :id, name: :agent_id, if: ->(_field_name, _user, _options) { Current.channel_api? || Current.private_api? }
    field(:department_ids) { |agent| agent.department_users.map(&:department_id) }
    field(:department_names) { |agent| agent.department_names }
    field(:role_ids, if: ->(_field_name, _user, _options) { !Account.current.block_agent_deprecated_attrs? || Current.private_api? }) do |agent|
      base_scope = agent.user.user_roles.where.not(workspace_id: nil)
      base_scope.group_by(&:role_id).keys
    end
    field(:active) { |agent| !agent.deleted? }
    field :signature_html, name: :signature
    field :matching_scopes, name: :scopes, if: ->(_field_name, _user, _options) { !Account.current.block_agent_deprecated_attrs? || Current.private_api? }
    field :phone, name: :work_phone_number
    field :mobile, name: :mobile_phone_number
    field :description, name: :background_information
    field :active, name: :has_logged_in
    field :available, name: :auto_assign_tickets, if: ->(_field_name, _user, _options) { feature?(:round_robin) }
    field :active_since, name: :auto_assign_status_changed_at, if: ->(_field_name, _user, _options) { feature?(:round_robin) }
    field(:can_see_all_tickets_from_associated_departments) { |agent| agent.department_head }
    field :last_login_at, datetime_format: ->(last_login_at) { last_login_at&.utc }
    field :last_request_at, name: :last_active_at, datetime_format: ->(last_request_at) { last_request_at&.utc }
    field(:custom_fields) { |agent| agent.user.viewable_custom_field_with_values.each_with_object({}) { |(k, v), obj| obj[k[3..-1]] = v.kind_of?(String) ? CGI.unescapeHTML(v) : v } }
    field :vip_user
    field :api_key_enabled
    field :build_roles_mapping, name: :roles
    field :workspace_info
    field :workspace_mappings, name: :workspace_ids
    field :scoreboard_level, name: :scoreboard_level_id, if: ->(_field_name, _user, _options) { features?([:gamification, :gamification_enable]) }
    field :points, name: :scoreboard_points, if: ->(_field_name, _user, _options) { features?([:gamification, :gamification_enable]) }
    field :belongs_to_workspace_ids, account_mode: :msp
    association :workload_configs, blueprint: UserLoadConfigBlueprint, view: :module_load_config, if: ->(_field_name, _user, _options) { Account.current.route_iq_enabled? }
    transform AgentMemberObserverTransformer
    transform PendingApprovalTransformer
  end

  view :private_api do
    include_view :api_v2
    field(:avatar) { |agent| agent.user.avatar_url_with_expiry(:original, nil, 7.days.to_i) }
    association :user, blueprint: UserBlueprint, view: :agents_private_api
    field :signature, name: :signature_raw
    field :id, name: :agent_id
    fields :api_name, :created_by, :updated_by
    field(:workspace_ids) { |agent| agent.user.workspace_ids }
    transform AgentMemberObserverTransformer
    field :skill_count, if: ->(_agent, options) {
      Account.current.itsm_irp_agent_skills? && options[:include_skill_count] } do |agent, options|
      options[:skill_count_map][agent.user_id]
    end
  end

  view :central_heavy_fields do
    field(:abilities) { |agent| agent.user.abilities }
    field( :bundle_id ) { Account.current.freshid_bundle_id }
    field(:fr_account_id) { Account.current.fr_app.nil? ? nil : Account.current.fr_app.configs[:inputs][:fr_account_id] }
    field(:business_hour_id) { |agent| agent.user.business_calendar&.id }
    field(:workspace_module_permissions) { |agent| agent.module_permissions_of_workspaces(modules: [:ticket], privilege_type: :edit) }
  end

  view :service_bot do
    field :user_id, name: :id
    fields :name, :email
    field :group_ids
  end

  view :central_associations do
    association :user, blueprint: UserBlueprint, view: :association
    association :workload_configs, blueprint: UserLoadConfigBlueprint, view: :associated_skeleton
  end

  view :config_export do
    fields :signature_html, :occasional, :license_type
    association :user, blueprint: UserBlueprint, view: :config_export
  end

  view :config_dependencies do
    association :user, blueprint: UserBlueprint, view: :config_dependencies
    transform InstanceManagement::DependencyTransformer
  end

  view :availability_fields do
    fields :availability_mode, :available
  end

  view :workflow_agent_evaluator_view do
    fields :id, :user_id, :name, :first_name, :last_name, :email, :reporting_manager_id
    field(:reporting_manager_name) { |user| user.reporting_manager&.name }
    field(:custom_fields) { |agent| agent.user&.custom_field_hash_v2&.map { |cf| { cf[:name] => cf[:value] } } || [] }
    field(:dept_ids) { |agent| agent.department_users.map(&:department_id) }
    field(:dept_names) { |agent| agent.department_names }
  end

  view :workflow_evaluator_id_name_view do
    fields :id, :name
  end

  view :workflow_id_name_view do
    fields :id, :user_id, :name
  end

  view :workflow_evaluator_agent_basic_view do
    fields :id, :user_id, :name, :first_name, :last_name, :email
  end
end
