module Import::Users::AgentUtil
  USER_TYPE = { agent: 'agent' }.freeze
  FIVE_MEGABYTE  = 5000000
  # All feature independent fields are added in AGENT_IMPORT_FIELDS_FOR_ALL
  # All feature based fields are added as seperate constants
  # hash is constructed as field: <I18n key eqvt of label>
  AGENT_IMPORT_FIELDS_REQUIRED = { first_name: 'user.first_name',
                                   last_name: 'user.last_name',
                                   email: 'user.email'}.freeze
  AGENT_IMPORT_LICENSE_TYPE = { license_type: 'agent.license_type' }.freeze
  AGENT_IMPORT_OCCASIONAL_DELETED = { occasional: 'agent.occasional',
                                      deleted: 'user.deleted'}.freeze
  AGENT_IMPORT_FIELDS_FOR_ALL = { roles: 'agent.role_and_scope', job_title: 'user.title', phone: 'user.work_phone',
                                  mobile: 'user.mobile_phone', location_id: 'user.location',
                                  department: 'user.department',
                                  reporting_manager: 'user.reporting_manager', address: 'user.address',
                                  member_of: 'admin.member_of'
                                }.freeze
  AGENT_IMPORT_DEPARTMENT_HEAD = { department_head: 'user.department_head' }.freeze
  AGENT_IMPORT_OBSERVER_OF = { observer_of: 'admin.observer_of' }.freeze
  AGENT_IMPORT_TIME_ZONE = { time_zone: 'account.time_zone' }.freeze
  AGENT_IMPORT_TIME_FORMAT = { time_format: 'account.time_format.label' }.freeze
  AGENT_IMPORT_LANGUAGE = { language: 'account.language' }.freeze
  AGENT_IMPORT_GAMIFICATION = { level: 'level_label' }.freeze
  AGENT_IMPORT_DESCRIPTION = { description: 'user.description' }.freeze
  AGENT_IMPORT_VIP_USER = { vip_user: 'user.vip_user' }.freeze
  AGENT_IMPORT_API_KEY_STATUS = { api_key_enabled: 'export_data.agents.fields.api_key_enabled' }.freeze
  AGENT_IMPORT_WORKSPACES = {workspaces: 'user.workspaces'}

  AGENT_IMPORT_MANDATORY_FIELDS = [:first_name, :email, :occasional, :roles]

  #All of the freshid field attributes except email, as if we pass the email via import it would create a new agent

  def agent_import_allowed_fields
    agent_import_headers = construct_import_name_mapping(AGENT_IMPORT_FIELDS_REQUIRED)
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_LICENSE_TYPE)) if current_account.business_agent_type_addon?
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_OCCASIONAL_DELETED))
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_FIELDS_FOR_ALL))
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_DEPARTMENT_HEAD))
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_OBSERVER_OF)) if current_account.features_included?(:agent_assignability)
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_TIME_ZONE)) if current_account.features_included?(:multi_timezone)
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_TIME_FORMAT))
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_LANGUAGE)) if current_account.features_included?(:multi_language)
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_GAMIFICATION)) if WorkspaceStrategies::Helpers::Agent.fetch('gamification_feature_validation', current_account)
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_DESCRIPTION))
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_VIP_USER))
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_WORKSPACES)) if WorkspaceStrategies::Helpers::Agent.fetch('workspaces_field_required?', current_account)
    agent_import_headers.concat(construct_import_name_mapping(AGENT_IMPORT_API_KEY_STATUS))
    if !Account.current.old_sandbox?
      custom_fields = Current.original_user ? Account.current.contact_form.contact_fields.select { |cf| cf.custom_field? } : User.current.editable_custom_contact_fields
      agent_import_headers.concat(custom_fields.map { |cf_fld| { name: cf_fld.name.to_sym, label: cf_fld.label, required: cf_fld.required_for_admin } })
    else
      agent_import_headers.concat(current_account.contact_form.custom_fields.map { |cf_fld| { name: cf_fld.name.to_sym, label: cf_fld.label, required: cf_fld.required_for_admin } })
    end
    agent_import_headers
  end

  def agent_import_mandatory_fields
    fields = AGENT_IMPORT_MANDATORY_FIELDS
    fields -= [:roles]
    fields << :license_type if Account.current.business_agent_type_addon?
    fields
  end

  private

    def construct_import_name_mapping(fld_hash)
      msp_enabled = Account.current.features_included?(:msp_plugin)
      fld_hash.map do |imp_fld_name, imp_fld_label|
        imp_fld_label_msp_check = ( msp_enabled && (imp_fld_name == :department || imp_fld_name == :department_head)) ? imp_fld_label + "_msp" : imp_fld_label
        { name: imp_fld_name, label: I18n.t(imp_fld_label_msp_check), required: agent_import_mandatory_fields.include?(imp_fld_name)}
      end
    end

    def transform_fields_for_mapping
      agent_import_allowed_fields
    end
end