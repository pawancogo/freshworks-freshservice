module Mobile::Actions::User

  include Mobile::Constants

  JWT_ALGO = 'HS256'

  PRIVILEGE_METHODS = [:reply_ticket,:edit_ticket_properties,:delete_ticket,:view_time_entries,:edit_time_entries,
                       :forward_ticket,:edit_conversation,:view_contacts,:delete_contact,:manage_tickets,:view_solutions,
                       :view_changes, :create_changes, :edit_changes, :delete_changes,
                       :manage_scenario_automation_rules, :manage_contacts, :merge_or_split_ticket
                      ]

  # default_role is being transformed from default column in serializable_hash method
  CONFIG_JSON_INCLUDE = {
    only: [:id, :language],
    include: { roles: { only: [:id, :name, :default], rename_default_role: true } },
    methods: [ :display_name, :can_delete_ticket, :can_view_contacts, :can_delete_contact, :can_edit_ticket_properties, 
      :can_view_solutions, :can_merge_or_split_tickets,:can_reply_ticket, :manage_scenarios,:can_view_time_entries,
      :can_edit_time_entries, :can_forward_ticket, :can_edit_conversation, :can_manage_tickets,:user_time_zone, :user_time_format,
      :can_manage_contact, :can_view_changes, :can_create_changes, :can_edit_changes, :can_delete_changes, :can_view_tasks,
      :can_view_approvals, :avatar_url, :original_avatar, :medium_avatar, :mobile_user_type, :can_view_ci, :can_manage_ci, :can_delete_ci,
      :can_see_all_tickets_from_associated_departments, :admin_tasks, :agent_scopes, :iris_jwt_token, :manage_ticket_tasks, :user_group_ids,
      :can_generate_resolution_notes, :can_generate_ticket_summary, :can_generate_reply_suggestion, :can_generate_solution_article, :can_generate_field_suggestion,
      :can_generate_similar_incidents, :resolution_notes_enabled, :ticket_summary_enabled, :response_suggester_enabled, :sa_generator_enabled, :manage_change_tasks
    ]
  }

  def to_mob_json_search(opts = {})
    options = { 
      only: [ :id, :name, :email, :mobile, :phone, :job_title, :address, :customer_id, :description, :language, :user_role],      
      methods: [ :avatar_url, :is_agent, :is_customer, :is_client_manager, :user_time_zone, :user_time_format,
      :location_name, :deleted, :department_names, :reporting_manager, :custom_field]
    }.merge(opts)
    as_json(options,true)
  end
  
  def to_mob_json(opts = {})
    options = { 
      methods: [ :original_avatar, :medium_avatar, :avatar_url, :is_agent, 
      					 :is_customer, :recent_tickets, :is_client_manager, :company_names,
                 :can_reply_ticket, :can_edit_ticket_properties, :can_delete_ticket, :user_time_zone,
                 :user_time_format, :can_view_time_entries, :can_edit_time_entries, :location_name,
                 :deleted, :department_names, :reporting_manager, :custom_field ],
      only: [ :id, :name, :email, :mobile, :phone, :job_title, :address,
              :customer_id, :description, :helpdesk_agent, :language, :user_role, :vip_user ]
    }.merge(opts)
    options[:methods] |= [ :agent_signature] if helpdesk_agent?
    as_json(options,true)
  end

  def config_json_include
    config_json = CONFIG_JSON_INCLUDE.deep_dup
    config_json
  end

  def as_config_json(options = {})
    @esm_v2_endpoint = options[:esm_v2_endpoint]
    as_json(config_json_include, true)
  end

  def original_avatar
    avatar_url(:original)
  end

  def medium_avatar
    avatar_url(:medium)
  end

  def avatar_url(profile_size = :thumb)
    avatar_url_with_expiry(profile_size, nil, 7.days.to_i)
  end

  def agent_signature
    Helpdesk::HtmlSanitizer.plain(agent.signature_html.gsub("</p>", "\n").gsub("</div>", "\n").gsub("<br>", "\n").gsub("</br>", "\n")) if agent? && agent.signature_html.present?
  end
  
  PRIVILEGE_METHODS.each do |method|
    define_method("can_#{method}") do
      permission_info(method)
    end
  end

  def permission_info(privilege)
    if @esm_v2_endpoint
      user_workspaces(privilege).map(&:display_id)
    else
      primary_workspace_id = account.workspaces.primary_workspace&.display_id
      privilege?(privilege, nil, options: { workspace_id: primary_workspace_id })
    end
  end

  def manage_scenarios
    can_manage_scenario_automation_rules
  end

  def can_manage_contact
    return [] if User.current.deleted? || User.current.spam? || User.current.blocked?
    can_manage_contacts
  end  

  def can_merge_or_split_tickets
    can_merge_or_split_ticket
  end

  def admin_tasks
    permission_info(:admin_tasks)
  end

  def manage_ticket_tasks
    permission_info(:manage_ticket_tasks)
  end

  def can_generate_resolution_notes
    permission_info(:resolution_notes_generator)
  end

  def can_generate_ticket_summary
    permission_info(:ticket_summary_generator)
  end

  def can_generate_reply_suggestion
    permission_info(:reply_suggester)
  end

  def can_generate_solution_article
    permission_info(:ai_solution_article_generator)
  end

  def can_generate_field_suggestion
    permission_info(:ticket_field_suggester)
  end

  def can_generate_similar_incidents
    permission_info(:similar_incident_suggester)
  end

  def resolution_notes_enabled
    account.ticket_resolution_notes_enabled?
  end

  def ticket_summary_enabled
    account.ticket_summary_enabled?
  end

  def response_suggester_enabled
    account.response_suggester_enabled?
  end

  def sa_generator_enabled
    account.sa_generator_enabled?
  end

  def manage_change_tasks
    permission_info(:manage_change_tasks)
  end

  def can_view_tasks
    is_agent
  end

  def can_view_approvals
    true
  end

  def can_see_all_tickets_from_associated_departments
    department_head?
  end

  def mobile_user_type
    if is_agent
      return MOBILE_USER_TYPE[:Agent]
    else
      return MOBILE_USER_TYPE[:Requester]
    end 
  end

  def user_time_format
    FsTimeFormat.find_time_format
  end

  #JWT Authentication methods
  def mobile_auth_token    
    payload = jwt_payload
    secret  = mobile_jwt_secret
    JWT.encode payload, secret, JWT_ALGO    
  end

  def mobile_auth_token_v2
    payload = jwt_payload
    secret = mobile_jwt_secret_v2
    JWT.encode payload, secret, JWT_ALGO
  end
  
  def mobile_jwt_secret
    generate_hmac_secret(generate_mobile_access_token)
  end

  def mobile_jwt_secret_v2
    generate_hmac_secret(generate_mobile_access_token_v2(mobile_persistent_token))
  end

  def mobile_auth_response
      {
        token: mobile_auth_token_v2,
        email: email,
        is_agent: agent?,
        requester_name: name,
        account_id: Account.current.id,
        user_id: id,
        is_occasional_agent: occasional_agent?,
        is_daypass_consumed: day_pass_not_granted_today
      }
  end

  def day_pass_not_granted_today
      Time.use_zone(TimeZone.find_time_zone) { !day_pass_granted_on }
  end

  def agent_scopes
    if agent?
      if @esm_v2_endpoint
        scopes = {}
        workspace_privileges.each do |workspace_privilege|
          scopes[workspace_privilege.workspace_id] = workspace_privilege.get_scope
        end
      else
        primary_workspace_id = account.workspaces.primary_workspace&.display_id
        return {} unless workspace_privileges.map(&:workspace_id).include?(primary_workspace_id)
        scopes = workspace_privileges.find_by(workspace_id: primary_workspace_id).get_scope
      end
    end
    scopes
  end

  def user_group_ids
    if @esm_v2_endpoint
      agent_group_mappings = groups.select(:workspace_id, :id)
      @user_group_ids = agent_group_mappings.each_with_object({}) { |agent_group_mapping, user_group_id_hash| (user_group_id_hash[agent_group_mapping.workspace_id] ||= []).push(agent_group_mapping.id) }
    else
      primary_workspace_id = account.workspaces.primary_workspace&.display_id
      @user_group_ids ||= groups.where(workspace_id: primary_workspace_id).ids
    end
  end

  private 
    def generate_hmac_secret(tokenstring)
      OpenSSL::HMAC.hexdigest('sha512',MobileConfig['mobile_token_key'],tokenstring.to_s)
    end

    def generate_mobile_access_token
      token_param = self.id.to_s + (self.created_at.to_f * 1000).to_i.to_s + self.crypted_password.to_s
      OpenSSL::HMAC.hexdigest('sha512',MobileConfig['mobile_token_key'],token_param.to_s)
    end

    def generate_mobile_access_token_v2(token_param)
      token_param = token_param.to_s + crypted_password.to_s
      OpenSSL::HMAC.hexdigest('sha512', MobileConfig['mobile_token_key'], token_param)
    end

    def jwt_payload
      payload = Hash.new
      unless self.email.nil?
        # Note :: Mobile app supports email only for now.
        payload.store(:type, :email)
        payload.store(:id,self.email)
      end
      payload
    end
end
