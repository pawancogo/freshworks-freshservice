class Import::Users::Agent < Import::Users::Base
  include Import::Users::AgentUtil
  include AgentsHelper
  include Freshid::V2::HelperMethods
  include Agents::EsmAgentGroupsAndRolesSanitize
  include Users::Helper

  def initialize(parameters={})
    super parameters
    if !Account.current.old_sandbox?
      @custom_fields = Current.original_user ? Account.current.contact_form.custom_contact_fields : User.current.editable_custom_contact_fields
    else
      @custom_fields = current_account.contact_form.custom_contact_fields
    end
    @agent_import_params = parameters[:agents].deep_symbolize_keys!
    @freshid_passed_keys = (@agent_import_params[:fields].keys & (current_account.freshid_org_v2_enabled? ? User::FRESHID_USER_ATTRIBUTES_V2 : Agent::AGENT_FRESHID_FIELDS))
    @import_allowed_fields = agent_import_allowed_fields
    @import_allowed_fields.each{ |imp_fld| @field_label[imp_fld[:name]] = imp_fld[:label] }
    @field_label[:unknown] = I18n.t('agent_import.errors.unknown')
    @converted = 0
    @full_time_agents_count = current_account.full_time_agents.count 
    @agent_limit = current_account.subscription.agent_limit
    @gamification_feature = current_account.has_features?([:gamification, :gamification_enable])
    @agent_assignability_feature = current_account.features_included?(:agent_assignability)
    # The order in the pluck has to be name and id as we are converting the result to a hash in which key should be name
    depts = Itil::Department.get_departments(current_account, WorkspaceStrategies::Helpers::Agent.fetch('client_by_strategy'))
    @departments = depts.each_with_object({}) { |dep, dep_hash| dep_hash[dep[1].strip.downcase] = dep[0] } if parameters[:agents][:fields][:department]
    @account_roles = Hash[current_account.roles.pluck(:name, :id)].transform_keys! { |role_name| role_name.strip.downcase }
    locations = WorkspaceStrategies::Scoper::Base.new(mod: :cmdb_locations, workspace: Account.current.workspaces.find_by(display_id: Client::MSP_CLIENT_DISPLAY_ID)).call
    @locations = Hash[locations.pluck(:name, :id)].transform_keys! { |loc_name| loc_name.strip.downcase } if parameters[:agents][:fields][:location_id]
    @scoreboard_levels = Hash[current_account.scoreboard_levels.pluck(:name, :id)].transform_keys! { |level_name| level_name.strip.downcase } if parameters[:agents][:fields][:level] && @gamification_feature
    @approval_required_groups = current_account.groups.select(&:approval_required?).map(&:id)
    @groups_mapping = Hash[current_account.groups_from_cache.map { |group| [group.name, group.id] }].transform_keys! { |group_name| group_name.strip.downcase }
    @workspace_mapping = Hash[current_account.workspaces.pluck(:name, :display_id)].transform_keys! { |workspace_name| workspace_name.strip.downcase }
    @business_agent_addon = current_account.business_agent_type_addon?
    @copilot_roles = current_account.freddy_copilot_addon? ? current_account.roles.where(role_type: Role::ROLE_TYPES[:data]).map { |role| role.name.strip.downcase if role.co_pilot_abilities? }.compact : []
  end

  def default_validations
    @params_hash[@type.to_sym][:first_name] = @params_hash[@type.to_sym].delete(:name) if @params_hash[@type.to_sym][:name].present?
    item_param = @params_hash[:"#{@type}"]
    deleted_key = item_param.key?(:deleted)
    load_item item_param
    # 'false' or 'False' was giving false but, 'True' is also giving false. 'true' is giving true again. So, downcase is forced on value
    item_param[:occasional] = item_param[:occasional].to_s.strip.downcase
    item_param[:api_key_enabled] = item_param[:api_key_enabled].to_s.strip.downcase if item_param[:api_key_enabled].present?
    if deleted_key
      item_param[:deleted] = item_param[:deleted].blank? ? 'true' : (item_param[:deleted].to_s.strip.downcase)
      set_failed_item(:deleted, 'agent_import.errors.boolean_check', { true_val: 'TRUE', false_val: 'FALSE' }) and return unless CommonConstants::CHECK_BOX_VAL.include?(item_param.dig(:deleted))
      @params_hash[:"#{@type}"][:deleted] = !item_param[:deleted]&.to_bool
    end
    set_failed_item(:email, 'flash.agents.edit.not_allowed') and return if is_agent? && @item.privilege?(:manage_account) && !@current_user.privilege?(:manage_account)
    set_failed_item(:deleted, 'flash.import.errors.create_error', { true_val: 'TRUE' }) and return if deleted_key && @item.nil? && @params_hash[:"#{@type}"][:deleted].eql?(true)
    (agent_import_mandatory_fields - [:occasional, :roles]).each do |req_field|
      set_failed_item(req_field, 'activerecord.errors.messages.empty') if item_param[req_field].blank?
    end

    [:member_of, :observer_of, :roles, :department, :workspaces].each do |member|
      item_param.delete(member) if item_param[member].present?
    end if @item.try(:deleted?) || @params_hash[:"#{@type}"][:deleted].eql?(true)

    # roles will be transformed to role_ids here
    final_update_roles = sanitize_role_name item_param[:roles] if item_param[:roles].present?
    @params_hash[:"#{@type}"][:member_of] = find_group_id(item_param, :member_of) if item_param[:member_of].present?
    @params_hash[:"#{@type}"][:observer_of] = find_group_id(item_param, :observer_of) if item_param[:observer_of].present?
    @params_hash[:"#{@type}"][:workspace_ids] = find_workspace_id(item_param) if item_param[:workspaces].present?
    @workspace_ids = @params_hash[:"#{@type}"][:workspace_ids]
    @observer_of = @params_hash[:"#{@type}"][:observer_of]
    @member_of = (@params_hash[:"#{@type}"].key?(:member_of) ? @params_hash[:"#{@type}"][:member_of] : @params_hash[:"#{@type}"][:group_ids])
    dept_count = 0
    if item_param.has_key?(:department)
      if item_param[:department].present?
        provided_dept_ids = []
        department_names = item_param[:department].to_s.strip.split(',')
        if WorkspaceStrategies::Helpers::Agent.fetch('field_validation_for_client_required')
          department = current_account.departments.find_by(name: department_names.first)
          if department_names.length == Client::NUMBER_OF_DEPARTMENT_ALLOWED_FOR_USERS
            set_failed_item(:department, "flash.import.errors.department_not_exist") unless Account.current.msp_client.department_ids.include?( department&.id )
          else
            set_failed_item(:department, "flash.import.errors.department_limit_exceeded", { param: Client::NUMBER_OF_DEPARTMENT_ALLOWED_FOR_USERS })
          end
        else
          department_names.each do |dept|
            resultant_dept_id = @departments[html_amp_sanitize(dept.strip.downcase)]
            if resultant_dept_id.nil?
              resultant_dept = current_account.departments.new(name: dept.strip)
              resultant_dept.import = true
              set_failed_item(:department, "flash.import.errors.department") unless resultant_dept.save
              resultant_dept_id = resultant_dept.id
              @departments[resultant_dept.name.downcase] = resultant_dept_id if resultant_dept_id
            end
            provided_dept_ids.push(resultant_dept_id)
          end
        end
        dept_count = provided_dept_ids.size
        item_param[:department_users_attributes] = { department_id: provided_dept_ids.join(',') }
      else
        item_param[:department_users_attributes] = { department_id: "" }
      end
    end

    if item_param[:department_head].present?
      if dept_count > 0 || @item&.department&.count.to_i > 0
        evaluate_check_box(:department_head, item_param[:department_head])
      else
        dep_or_company = current_account.features_included?(:msp_plugin) ? 'company' : 'department'
        set_failed_item(:department_head, "flash.import.errors.agent_#{dep_or_company}_cannot_be_specified")
      end
    end

    @custom_fields.each do |cf_field|
      key = cf_field.name.to_sym
      val = item_param[key]
      if cf_field.required_for_admin
        field_value_exists =  val.present? || (@item && @item.flexifield.attributes[cf_field.column_name])
        set_failed_item(key, "activerecord.errors.messages.empty") unless field_value_exists
      end
      unless val.nil?
        case cf_field.field_type
          when :custom_checkbox
            evaluate_check_box(key, val)
          when :custom_number
            set_failed_item(key, "flash.import.errors.not_valid" ) if (Integer(val) rescue nil).nil?
          when :custom_date
            set_failed_item(key, "flash.import.errors.date_format") unless date_valid_iso?(val)
          when :custom_url
            set_failed_item(key, "user.errors.custom_url") unless val =~ URI::regexp
        when :custom_dropdown
            val = item_param[key] = val.gsub(/[&<>]/, CGI::Util::TABLE_FOR_ESCAPE_HTML__)
            set_failed_item(key, "user.errors.custom_dropdown") if cf_field.choices_value.exclude? val
        end
      end
    end

    unless item_param[:email].present? && item_param[:email] =~ AccountConstants::EMAIL_VALIDATOR
      set_failed_item(:email, 'activerecord.errors.messages.email_invalid')
    else
      if item_param[:email].present? && WorkspaceStrategies::Helpers::Agent.fetch('field_validation_for_client_required')
        client = WorkspaceStrategies::Helpers::Agent.fetch('email_domain_validation', item_param[:email])
        set_failed_item(:email, 'agent_import.errors.client_email_domain', { param: item_param[:email].split('@').last }) if client.blank?
      end
      if Account.current&.login_with_alias? && item_param[:email].present?
        response = Freshid::V2::Models::User.find_by_alias(item_param[:email])
        set_failed_item(:email, 'agent_import.errors.alias_passed_instead_email') if response && response.email != item_param[:email]
      end
    end
    set_failed_item(:occasional, 'agent_import.errors.occasional') unless CommonConstants::CHECK_BOX_VAL.include?(item_param[:occasional])

    if item_param.has_key?(:reporting_manager)
      # A user cannot have himself as his reporting manager
      item_param[:reporting_manager] = item_param[:reporting_manager].to_s.strip
      self_reporting = (@item.present? ? item_param[:reporting_manager].in?(@item.emails) : (item_param[:email].present? && item_param[:email] == item_param[:reporting_manager]))
      unless self_reporting
        item_param[:reporting_manager_id] = find_reporting_manager_id(item_param[:reporting_manager])
      else
        set_failed_item(:reporting_manager, 'agent_import.errors.self_reporting')
      end
    end

    # domain_name = item_param[:custom_field][:domain].to_s.strip
    # domain = current_account.domains.find_or_create_by_name(domain_name) if domain_name.present?
    # login_name = item_param[:custom_field][:login_name].to_s.strip unless item_param[:custom_field][:login_name].to_s.strip.blank?
    # item_param[:ad_user_attributes] = {:domain_id => domain.id, :login_name => login_name} if (domain && login_name)

    evaluate_dropdown_params(:location_id, @locations, :location_id, item_param) if item_param[:location_id].present?
    evaluate_dropdown_params(:level, @scoreboard_levels, :scoreboard_level_id, item_param) if @gamification_feature && item_param[:level].present?

    # agent can't change license type for himself
    if item_param.key?(:license_type) && @current_user.id.eql?(@item.try(:id))
      set_failed_item(:license_type, 'agent_import.errors.own_license_type_update') unless item_param[:license_type].eql?(@item.agent.wrapped_license_type)
    end
    # A Business Agent can't be Occasional
    if item_param.key?(:license_type) || item_param.key?(:occasional)
      final_license_type = item_param[:license_type] || @item&.agent&.wrapped_license_type
      final_occasional = item_param[:occasional].present? ? item_param[:occasional] : (@item.try(:id).present? ? @item.agent.occasional : false )
      set_failed_item(:license_type, 'agent_import.errors.invalid_occasional_value_for_business_operation') if final_license_type == Agent::LICENSE_TYPE_MAPPING[:business_agent] && final_occasional.eql?("true")
    end

    set_failed_item(:language, 'user.errors.custom_dropdown') if item_param[:language].present? && LANGUAGES.exclude?(item_param[:language])
    set_failed_item(:time_zone,'user.errors.custom_dropdown') if item_param[:time_zone].present? && TIMEZONES.exclude?(item_param[:time_zone])
    set_failed_item(:time_format, 'agent_requesters_import.errors.time_format.non_existant') if item_param[:time_format].present? && TIMEFORMATS.exclude?(item_param[:time_format])
    set_failed_item(:license_type, 'agent_import.errors.invalid_license_type') if item_param[:license_type].present? && LICENSE_TYPES.exclude?(item_param[:license_type])
    set_failed_item(:api_key_enabled, 'agent_import.errors.boolean_check', { true_val: 'TRUE', false_val: 'FALSE' }) if item_param[:api_key_enabled].present? && CommonConstants::CHECK_BOX_VAL.exclude?(item_param[:api_key_enabled])
    set_failed_item(:api_key_enabled, 'agent_import.errors.api_key_enablement_error_msg') if item_param[:api_key_enabled].present? && @item.present? && @item.deactivated_agent?
    #FS-4534 Do not allow update of some agent fields that are handled by freshid
    if @item.try(:freshid_enabled_agent?)
      @freshid_passed_keys.each { |field| set_failed_item(field, 'agent_import.errors.freshid_field') if (item_param[field] != @item.send(field)) }
    end

    if current_account.freshid_org_v2_enabled?
      validatable_user_fields = User::FRESHID_USER_ATTRIBUTES_V2 - [:email, :time_zone, :language]
      validatable_user_fields.each do |field|
        if field == :phone || field == :mobile
          set_failed_item(field, 'activerecord.errors.messages.too_long', User::FRESHID_V2_PHONE_MAX_LENGTH) if item_param[field].present? && item_param[field].length > User::FRESHID_V2_PHONE_MAX_LENGTH
        else
          set_failed_item(field, 'activerecord.errors.messages.too_long', User::FRESHID_V2_FIELD_MAX_LENGTH) if item_param[field].present? && item_param[field].length > User::FRESHID_V2_FIELD_MAX_LENGTH
        end
      end
    end

    # item_param[User.extn] = item_param[:custom_field][:extn].to_s.strip unless item_param[:custom_field][:extn].nil?
    # item_param[:custom_field].except!(:domain, :login_name, :extn)

    set_failed_item(:occasional, 'agent_import.errors.limit_reached') if new_it_agent?(@item, item_param) && @agent_limit && (@full_time_agents_count >= @agent_limit)
    validate_business_agent_license if new_business_team_addon_agent?(@item, item_param)
    item_param.extract!(:roles, :level, :reporting_manager)
    @roles = final_update_roles
  end

  def convert_user_or_add_agent
    # split user_params and agent_params
    deleted_value = @params_hash.dig(:"#{@type}").slice(:deleted)
    user_params = @params_hash[:"#{@type}"].slice(:first_name, :last_name, :email, :job_title, :phone, :mobile, :time_zone, :time_format, :language, :location_id, :department_head, :department_users_attributes, :reporting_manager_id, :address, :user_roles_attributes, :description, :vip_user, :api_key_enabled)
    user_params = user_params.merge(deleted_value) if deleted_value.to_s.present? && @item.present? && !@item.deleted.eql?(deleted_value[:deleted])

    updateable_custom_fields = current_user.custom_field_aliases.map(&:to_sym).each_with_object({}) do |field, hash|
      hash[field] = @params_hash[@type.to_sym][field] if @params_hash[@type.to_sym].key?(field)
    end
    user_params.merge!({custom_field: updateable_custom_fields})
    agent_params = @params_hash[:"#{@type}"].slice(:scoreboard_level_id, :member_of, :observer_of, :occasional, :agent_groups_privilege, :license_type)
    agent_params.delete(:scoreboard_level_id) unless @gamification_feature
    agent_params.extract!(:member_of, :observer_of)
    agent_params[:license_type] = Agent::LICENSE_TYPE_REVERSE_MAPPING[agent_params[:license_type]].to_s if agent_params.key?(:license_type)

    #create new user and make him agent unless exists
    begin
      delete_flag = true
      existing_agent = (@item.present? && @item.helpdesk_agent) # if this is false he/she is either a new user or existing requester
      new_user = @item.blank? # using new_user when existing_agent is false.
      agent_params.delete(:agent_groups_privilege)
      @workspace_ids = @params_hash[:"#{@type}"][:workspace_ids]
      @observer_of = @params_hash[:"#{@type}"][:observer_of]
      @member_of = (@params_hash[:"#{@type}"].key?(:member_of) ? @params_hash[:"#{@type}"][:member_of] : @params_hash[:"#{@type}"][:group_ids])
      if existing_agent
        old_agent_record = @item.agent
        raise ActiveRecord::Rollback unless esm_data_validation_and_updation(@params_hash[:"#{@type}"], true, false)
        old_agent_occasional = old_agent_record.occasional.to_s
        old_agent_license = old_agent_record.license_type
        set_validatable_custom_fields
        delete_flag = (user_params[:deleted] ? @item.deactivate_agent! : @item.reactivate_agent!) if user_params.key?(:deleted) && @item.present?
        user_service_obj = UserUpdateService.new({ user_params: user_params, user_id: @item.id })
        user_update_status = user_service_obj.call
        if delete_flag && user_update_status && old_agent_record.user.reload && old_agent_record.update(agent_params)
          @updated += 1
          # We are sure that agent_params[:occasional] at this place would be only either 'true'/'false'
          # and the only possible values for old_agent_occasional is also 'true'/'false'
          # If both are equal we don't have to update @full_time_agents_count
          update_full_time_agents_count(old_agent_license, old_agent_occasional, agent_params[:license_type], agent_params[:occasional])
        end
      else
        ActiveRecord::Base.transaction do
          @item = current_account.users.new if new_user
          set_validatable_custom_fields
          user_params[:helpdesk_agent] = true
          user_service_obj = nil
          if new_user
            user_params.merge!(WorkspaceStrategies::Helpers::Agent.fetch('workspace_user_attributes'))
            user_service_obj = UserCreateService.new({ user_params: user_params, agent_params: agent_params })
            @item = user_service_obj.call
            result = @item
          else
            @item.user_emails = [@item.primary_email]
            @item.freshid = true
            delete_flag = (user_params[:deleted] ? @item.deactivate_agent! : @item.reactivate_agent!) if user_params.key?(:deleted) && @item.agent?
            user_service_obj = UserUpdateService.new({ user_params: user_params, agent_params: agent_params, user_id: @item.id })
            @item = user_service_obj.call
            result = @item
          end
          if result && (user_service_obj&.user.agent || create_new_agent(agent_params)) && delete_flag
            raise ActiveRecord::Rollback if !esm_data_validation_and_updation(@params_hash[:"#{@type}"], true, false)
            @full_time_agents_count += 1 if agent_params[:occasional].eql?('false')
            new_user ? @created += 1 : @converted += 1
          else
            set_failed_item(:unknown, 'agent_import.errors.unknown_agent_failed')
          end
        end
      end
    rescue => e
      Rails.logger.info "Agent Import Error - #{e&.message} - #{e&.backtrace&.join("\n\t")}"
      set_failed_item(:unknown, 'agent_import.errors.unknown') if @failed_items.blank?
    end
  end

  private

  def create_new_agent(agent_params)
    new_agent = current_account.agents.new(agent_params)
    new_agent.user_id = @item.id
    new_agent.save
  end

  def update_full_time_agents_count(old_license, old_occasional, new_license, new_occasional)
    was_full_time = full_time_agent?(old_license, old_occasional)
    now_full_time = full_time_agent?(new_license, new_occasional)

    @full_time_agents_count += 1 if !was_full_time && now_full_time
    @full_time_agents_count -= 1 if was_full_time && !now_full_time
  end

  def full_time_agent?(license, occasional)
    license.to_s == 'it_agent' && occasional.to_s != 'true'
  end

  def sanitize_role_name(role_param)
    if valid_json?(role_param)
      update_user_roles = JSON.parse role_param
      final_update_roles = []
      role_workspace_combinations = Set.new if Account.current.msp_account_with_client_acl?
      role_scope_combinations = {} if Account.current.msp_account_with_client_acl?
      update_user_roles.each do |role|
        set_failed_item(:roles, 'agent_import.errors.roles.role_empty') and return nil if role["role_name"].blank?
        role_id = @account_roles[role["role_name"].downcase.strip]
        set_failed_item(:roles, 'agent_import.errors.roles.role_not_present', role["role_name"]) and return nil if role_id.blank?
        workspace_id = @workspace_mapping[role["workspace_name"]&.downcase&.strip]
        set_failed_item(:roles, 'agent_import.errors.roles.workspace_not_present', role["workspace_name"]) and return nil if role.key?("workspace_name") && workspace_id.blank?
        set_failed_item(:roles, 'agent_import.errors.roles.assignment_scope_empty') and return nil if role["assignment_scope"].blank?
        set_failed_item(:roles, 'agent_import.errors.roles.assignment_scope_incorrect', role["assignment_scope"] ) and return nil if User::SCOPE_MAPPING_BY_TOKEN[role["assignment_scope"]].blank?
        set_failed_item(:roles, 'agent_import.errors.roles.copilot_limit_breached') if Account.current.available_co_pilot_count.zero? && @copilot_roles.include?(role["role_name"].downcase.strip)
        if role["groups"].present?
          set_failed_item(:roles, 'agent_import.errors.roles.unauthorized') and return nil unless current_account.advanced_access_control_enabled?
          set_failed_item(:roles, 'agent_import.errors.roles.extra_param') and return nil unless role['assignment_scope'].eql?('specified_groups')
          non_exist_group = nil
          group_ids = role["groups"].split(',').map { |group_name| (non_exist_group = group_name) && @groups_mapping[group_name.strip.downcase] || break }
          set_failed_item(:roles, 'agent_import.errors.roles.group_not_present', non_exist_group) and return nil if group_ids.nil?
        end

        if Account.current.msp_account_with_client_acl?
          role_workspace_key = [role["role_name"].downcase.strip, workspace_id].join('_')
          set_failed_item(:roles, 'agent_import.errors.roles.duplicate_role_workspace_different_scope', { role_name: role['role_name'] }) and return nil unless role_workspace_combinations.add?(role_workspace_key)
          set_failed_item(:roles, 'agent_import.errors.roles.duplicate_role_different_scope') and return nil unless role_scope_combinations[role['role_name']].blank? || role_scope_combinations[role['role_name']].eql?(role["assignment_scope"])
          role_scope_combinations[role['role_name']] = role["assignment_scope"]
        end

        role_hash = { role_name: role["role_name"], role_id: role_id, scope: User::SCOPE_MAPPING_BY_TOKEN[role["assignment_scope"]], assignment_scope: role["assignment_scope"], group_id: group_ids, workspace_id: workspace_id}
        role_hash.merge!(groups: group_ids) if group_ids.present?
        final_update_roles.append(role_hash)
      end
      final_update_roles
    else
      set_failed_item(:roles, 'agent_import.errors.roles.not_json')
      return nil
    end
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def validate_role_param(role_param)
    roles_set = Set.new
    role_param.each do |role|
      role_id = @account_roles[role[:role_name].downcase.strip]
      set_failed_item(:roles, 'agent_import.errors.roles.not_unique', role[:role_name]) and return nil if !roles_set.add?(role_id)
    end
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def validate_group_leader(item_param)
    return unless current_account.secret_groups_enabled?
    return unless @solo_leader_groups.key?(@item.id)
    return if !item_param.key?(:member_of) && !item_param.key?(:observer_of)
    current_member_of, current_observer_of = get_current_member_observer(item_param)
    current_member_of = current_member_of || @member_groups
    current_observer_of = current_observer_of || @observer_groups
    all_current_groups = current_member_of + current_observer_of
    sole_leader_groups = @solo_leader_groups[@item.id]
    removed_member_groups, removed_observer_groups = (@member_groups - all_current_groups), (@observer_groups - all_current_groups)
    removed_solo_member_groups, removed_solo_observer_groups = (removed_member_groups & sole_leader_groups), (removed_observer_groups & sole_leader_groups)
    set_failed_item(:member_of, 'agent_import.errors.only_group_leader_present', {list: @group_name_id_map.values_at(*removed_solo_member_groups).join(', ')}) if removed_solo_member_groups.present?
    set_failed_item(:observer_of, 'agent_import.errors.only_group_leader_present', {list: @group_name_id_map.values_at(*removed_solo_observer_groups).join(', ')}) if removed_solo_observer_groups.present?
  end

  def find_reporting_manager_id email
    return nil if email.blank?
    set_failed_item(:reporting_manager, 'activerecord.errors.messages.invalid') and return unless email =~ AccountConstants::EMAIL_VALIDATOR
    reporting_manager = current_account.user_emails.user_for_email(email)
    if reporting_manager
      if WorkspaceStrategies::Helpers::Agent.fetch('field_validation_for_client_required')
        set_failed_item(:reporting_manager, 'agent_import.errors.invalid_reporting_manager') and return if reporting_manager.client&.display_id != Client::MSP_CLIENT_DISPLAY_ID
      end
      return nil if reporting_manager.deleted? or reporting_manager.blocked?
      return reporting_manager.id
    else #create new user with this email and return id
      reporting_manager_params = { email: email }
      if WorkspaceStrategies::Helpers::Agent.fetch('field_validation_for_client_required')
        client = find_client_based_on_email_domain(email)
        if client.blank?
          set_failed_item(:email, 'agent_import.errors.client_email_domain', { param: email.split('@').last })
        else
          reporting_manager_params[:workspace_users_attributes] = { workspace_id: Client::MSP_CLIENT_DISPLAY_ID.to_s }
        end
      end
      reporting_manager = UserCreateService.new({ user_params: reporting_manager_params }).call
      return nil unless reporting_manager
      reporting_manager.id
    end
  end

  def find_group_id(agent_params, type)
    temp_arr = []
    agent_params[type].to_s.split(',').each do |group|
      group_name = group.to_s.strip
      if group_name.present?
        resultant_member_grp_id = @groups_mapping[group_name.strip.downcase]
        set_failed_item(:"#{type}", "agent_import.errors.#{type}.group_not_present", {group: group_name}) and return nil if resultant_member_grp_id.blank?
        temp_arr.push(resultant_member_grp_id)
      end
    end
    temp_arr
  end

  def find_workspace_id(agent_params)
    temp_arr = []
    agent_params[:workspaces].to_s.split(',').each do |workspace|
      workspace_name = workspace.to_s.strip
      if workspace_name.present?
        resultant_workspace = current_account.workspaces.visible_include_global.find_by(name: workspace_name)
        set_failed_item(:workspaces, 'agent_import.errors.roles.workspace_not_present', {param: workspace_name}) and return nil if resultant_workspace.blank?
        set_failed_item(:workspaces, 'agent_import.errors.roles.leader_access',
                        { param: workspace_name, email: @current_user.email }) and return nil if resultant_workspace.restricted? and !@current_user.privilege?(:manage_agents, nil, options: { workspace_id: resultant_workspace.display_id })
        temp_arr.push(resultant_workspace.display_id)
      end
    end
    temp_arr
  end

  def get_current_member_observer(item_param)
    current_member_of, current_observer_of = nil, nil
    if item_param.key?(:member_of)
      current_member_of = item_param[:member_of].present? ? Array.wrap(item_param[:member_of]) : []
    end
    if item_param.key?(:observer_of)
      current_observer_of = item_param[:observer_of].present? ? Array.wrap(item_param[:observer_of]) : []
    end
    [current_member_of, current_observer_of]
  end

  def build_agent_group_mappings(new_member_of, new_observer_of, agent, group_privilege)
    agent_group_hash = []
    all_new_groups = (new_member_of + new_observer_of).uniq
    all_current_groups = @item.agent.nil? ? {} : @item.agent.member_observer_groups.index_by(&:group_id)
    all_new_groups.each do |new_group_id|
      agent_group = all_current_groups[new_group_id]
      next if agent_group.nil? && @approval_required_groups.include?(new_group_id)
      agent_group_hash << {
        id: agent_group&.id,
        group_id: new_group_id,
        leader: agent_group&.leader || false,
        observer: current_observer_status(new_member_of, new_observer_of, new_group_id, agent_group),
        privileges: group_privilege.key?(new_group_id) ? group_privilege[new_group_id] : '0'
      }
    end
    removed_groups = all_current_groups.keys - all_new_groups
    removed_groups.each do |removed_group|
      agent_group_hash << { id: all_current_groups[removed_group].id, _destroy: true }
    end
    agent.agent_groups_attributes = agent_group_hash
  end

  def current_observer_status(new_member_of, new_observer_of, group_id, agent_group)
    return false if @params[:agents][:fields].key?(:member_of) && new_member_of.include?(group_id)
    return true if @params[:agents][:fields].key?(:observer_of) && new_observer_of.include?(group_id)
    agent_group&.observer || false
  end

  def set_approval_mapping_hash(ag_group_params, agent)
    @approval_accessor, cancelled_approvals = {}, []
    return unless current_account.secret_groups_enabled?
    current_members, current_observers = ag_group_params[:member_of].to_a, ag_group_params[:observer_of].to_a
    all_current_groups = current_members + current_observers
    all_existing_groups = @member_groups + @observer_groups
    pending_approvals = current_account.approval_module_mappings.agent_actions.requested.where(actionable_data: @item.id)
    pending_approval_ids = pending_approvals.map(&:actionable_id)
    pending_grant_leaders = pending_approvals.select(&:grant_leader?).map(&:actionable_id)
    if @params[:agents][:fields].key?(:member_of)
      pending_members = pending_approvals.select(&:member_added?).map(&:actionable_id)
      new_member_addition = (@approval_required_groups & current_members) - all_existing_groups - pending_approval_ids
      @approval_accessor.merge!({ member_addition: new_member_addition }) if new_member_addition.present?
      cancelled_approvals += (pending_members - current_members)
      cancelled_approvals += (pending_grant_leaders & (@member_groups - all_current_groups))
    end
    if @params[:agents][:fields].key?(:observer_of)
      pending_observers = pending_approvals.select(&:observer_added?).map(&:actionable_id)
      new_observer_addition = (@approval_required_groups & current_observers) - all_existing_groups - pending_approval_ids
      @approval_accessor.merge!({ observer_addition: new_observer_addition }) if new_observer_addition.present?
      cancelled_approvals += (pending_observers - current_observers)
      cancelled_approvals += (pending_grant_leaders & (@observer_groups - all_current_groups))
    end
    @approval_accessor.merge!({ cancellation: cancelled_approvals }) if cancelled_approvals.present?
    agent.approval_mapping_hash = @approval_accessor
  end

  def set_validatable_custom_fields
    @item.validatable_custom_fields = { :fields => @custom_fields, :error_label => :label }
  end

  def set_failed_item(field_name, error_val, additional_info = "")
    if additional_info.is_a?(Hash) && additional_info.key?(:department)
      final_error_val = I18n.t(error_val, **additional_info)
    elsif field_name.in?([:email, :unknown, :occasional, :roles])
      final_error_val = CustomTranslate.by_strategy(
        error_val,
        **(additional_info.is_a?(Hash) ? additional_info : { param: additional_info })
      )
    elsif field_name.in?([:first_name, :last_name, :mobile, :job_title, :phone]) && additional_info.present?
      final_error_val = "#{@field_label[field_name]} " + I18n.t(error_val, count: additional_info)
    elsif additional_info.is_a?(Hash)
      final_error_val = I18n.t(error_val, **additional_info)
    else
      final_error_val = "#{@field_label[field_name]} " + "#{I18n.t(error_val)}"
    end
    @failed_items[field_name] = final_error_val
  end

  def evaluate_dropdown_params(import_param, referral_hash, db_column, item_param)
    item_param[db_column] = referral_hash[item_param[import_param].to_s.strip.downcase]
    set_failed_item(import_param, 'user.errors.custom_dropdown') if item_param[db_column].nil?
  end

  def load_item item_param
    @item = item_param[:email].blank? ? nil : current_account.user_emails.user_for_email(item_param[:email])
  end

  def is_agent?
    @item.try(:helpdesk_agent)
  end

  def validate_business_agent_license
    set_failed_item(:license_type, 'agent_import.errors.business_agent_limit_reached') if ApiUserHelper.business_agent_limit_reached?
  end

  def new_business_team_addon_agent?(user, item_param)
    return false unless @business_agent_addon
    is_param_business_agent = item_param[:license_type] == Agent::LICENSE_TYPE_MAPPING[:business_agent]
    return is_param_business_agent unless is_agent?
    return user.it_agent? && is_param_business_agent
  end

  def new_it_agent?(user, item_param)
    return false unless item_param[:occasional].eql?('false')
    return false if item_param[:license_type] == Agent::LICENSE_TYPE_MAPPING[:business_agent]
    converted_to_it_agent = user&.business_agent? && item_param[:license_type] == Agent::LICENSE_TYPE_MAPPING[:it_agent]
    (!is_agent? || (user&.agent.present? && user.agent.occasional) || converted_to_it_agent)
  end
end
