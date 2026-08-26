module Import::Freshdesk::User

 class Workspaces < Import::FdSax
  element :name
 end

 class UserProp < Import::FdSax   

   element :active
   element :address
   element "customer-id", :as => :customer_id
   element :deleted
   element :description
   element :email
   element "helpdesk-agent", :as => :helpdesk_agent
   element :id,:as => :import_id
   element "job-title", :as => :job_title
   element :language
   element :name
   element :phone
   element :mobile
   element "time-zone" , :as => :time_zone
   element "fb-profile-id", :as => :fb_profile_id
   element "twitter-id", :as => :twitter_id
   elements "workspace", as: :workspaces, class: Workspaces
   elements "department-name", as: :department_names
   elements "company-name", as: :company_names
 end
 
 # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
 def save_user(user_xml, dept_hash, agent_role_id, agent_limit)
  begin
   user_prop = UserProp.parse(user_xml)
  # Setting name if name is empty . Name is set to fb or twitter id if they are present. Else it is set to user id
  unless user_prop.name.present?
    if user_prop.fb_profile_id.present?
      user_prop.name = user_prop.fb_profile_id 
    elsif user_prop.twitter_id.present?
      user_prop.name = user_prop.twitter_id
    else
      user_prop.name = "User ID :#{user_prop.import_id}" 
    end
  end
  user_params = { :user => user_prop.to_hash }  
  user_params[:user].except!(:department_names, :company_names) # Excluding department_names and company_names post User Strong params
  if user_prop.email  
    user = @current_account.all_users.where(['user_emails.email=? or import_id=?',user_prop.email,user_prop.import_id])
      .joins("INNER JOIN user_emails on users.id = user_emails.user_id and users.account_id = user_emails.account_id")
      .readonly(false).first
  else
    user = @current_account.all_users.find_by(import_id: user_prop.import_id)
  end

  if user_prop.helpdesk_agent == "true"
      user_params[:user][:helpdesk_agent] = (user_prop.deleted == 'false')
      user_params[:user][:user_roles_attributes] = [{ role_id: agent_role_id,
                                                      scope: User::SCOPE_MAPPING_BY_TOKEN_SYM[:entire_helpdesk], group_id: nil }]
  end

  unless user
    user = @current_account.users.new
    user.deleted = true unless user_prop.email
    # signup! returns the persisted user object, but doesn't update the original user variable
    # Use the returned user object to ensure user.id is available for department mapping
    user = user.signup!(user_params)
    if user&.id.nil?
      # UserServiceObject already logs errors, but we log here for import visibility
      error_messages = user&.errors&.full_messages&.join(', ') || 'Unknown error'
      FsLogger.import("User creation failed - signup! returned #{user.nil? ? 'nil' : 'user without id'} for #{user_prop.email} (import_id: #{user_prop.import_id}). Errors: #{error_messages}. Check UserServiceObject logs for details.")
    else
      BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), "completed_users")
    end
  else
    # if user already exists
    if @current_account.freshid_org_v2_enabled? || user.agent?
      # FreshID v2 account and FreshID v1 Agent
      # if already Agent, no need to update
      user_params[:user].except!(:helpdesk_agent, :user_roles_attributes) if user.agent?

      # user.split_freshid_attributes(user_params[:user]) # Avoiding this since `freshid_attributes` is causing issues & it's no longer required
      BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), (user.agent? ? "completed_agents" : "completed_users"))
    elsif user_params[:user][:helpdesk_agent].to_s.to_bool
      # FRESHID V1 DEPRECATE - convert to agent
       user.freshid = true
       BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), "completed_users")
     end

     user_params[:user].except!(:deleted, :helpdesk_agent) if user.deleted # if active FD usr activates the del FS usr, it may increase FT agents count. vice-versa need not to be true.
     user.update!(user_params[:user])
  end
  #create department mapping
  # Use company-names if present (MSP accounts), otherwise use department-names (ITSM accounts)
  department_names = user_prop.company_names.presence || user_prop.department_names.presence

  if user_prop.customer_id and dept_hash[user_prop.customer_id] and user.id
  	@current_account.department_users.create(:department_id => dept_hash[user_prop.customer_id] ,:user_id => user.id)
  elsif department_names.present? && user.id
    @current_account.departments.where(name: department_names).find_each do |department|
      @current_account.department_users.create(department_id: department.id, user_id: user.id) unless @current_account.department_users.find_by(department_id: department.id, user_id: user.id)
    end
  end

 #include in agent table if agent
 #if agent number more than current accounts limit, make them ocasioanl agent


  if user_prop.helpdesk_agent == "true" and !user.deleted
    unless user.agent
      (agent_limit and (@full_time_agents_count >= agent_limit)) ? occasional = true : occasional = false
      Agent.create(:user_id => user.id, :account_id => @current_account.id, :occasional => occasional)  
      if params[:workspace_name].blank?
        workspace = Workspaces.new
        workspace.name = @current_context.name
        user_prop.workspaces.push(workspace)
      end
      user_prop.workspaces.each do |ws|
        next if ws.name.eql?(@current_account.global_workspace_from_cache.name)
        workspace = @current_account.workspaces_from_cache_by_name[ws.name]
        next if workspace.blank?
        created_user = @current_account.users.find_by(id: user.id)
        role_hash = {role_id: agent_role_id, scope: User::SCOPE_MAPPING_BY_TOKEN_SYM[:entire_helpdesk], group_id: nil, workspace_id: workspace.display_id}
        RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: created_user}).call
        created_user.workspace_privileges.create(workspace_id: workspace.display_id)
      end
      BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), "completed_agents")
      @full_time_agents_count += 1 unless occasional
    end
  end
  rescue => e
    FsLogger.import("User creation failed with #{e.message} for #{user_prop.import_id}")
  end

  #find user id and return hash - freshdesk id, freshservice id
  [user_prop.import_id, user&.id]

end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

 
 

end

   