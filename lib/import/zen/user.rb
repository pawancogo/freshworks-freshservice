module Import::Zen::User
  ZENDESK_ROLE_MAP = {
    0 => 'Requester',
    4 => 'SD Agent',
    2 => 'Account Admin'
  }

 class UserProp < Import::FdSax
   element :id , :as => :import_id
   element :name
   element :email
   element :phone
   element :roles  , :as => :user_role
   element "time-zone" , :as => :time_zone
   element "organization-id", :as => :company_id
 end

 def save_user user_xml
   begin
  user_prop = UserProp.parse(user_xml)
  BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,'total_users')
  user_params = { :user => user_prop.to_hash }

  # we deprecated companies model. And we also creating departments alone during zendesk to freshservice import. So below
  # code is not needed
  # unless user_prop.company_id.blank?
  #   company =  @current_account.companies.find_by_import_id(user_prop.company_id)
  #   user_params[:user][:company_id] = company.id if company
  # end

  # Not a customer
  if user_prop.user_role.to_i != 0
    user_params[:user][:helpdesk_agent] = true
    fs_user_role = ZENDESK_ROLE_MAP[user_prop.user_role.to_i]
    fs_user_role = Itil::RolesConstants::IT_AGENT_ROLE_NAME if fs_user_role == 'SD Agent'
    user_params[:user][:user_roles_attributes] = [{ role_id: @current_account.roles.find_by(name: fs_user_role).id,
                                                    scope: User::SCOPE_MAPPING_BY_TOKEN_SYM[:entire_helpdesk], group_id: nil }]
  end
  if user_prop.email
    user = @current_account.all_users.where(['user_emails.email=? or import_id=?',user_prop.email,user_prop.import_id])
      .joins("INNER JOIN user_emails on users.id = user_emails.user_id and users.account_id = user_emails.account_id")
      .readonly(false).first
  else
   user = @current_account.all_users.find_by(import_id: user_prop.import_id)
  end
  unless user
    user_params[:user][:phone] = 1234567890 unless user_params[:user][:email] || user_params[:user][:phone]
    user = UserCreateService.new({user_params: user_params[:user]}).call
    return if user.nil?
    BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,'completed_users')
  else
    user.update_attribute(:import_id , user_prop.import_id )
  end
  if user_params[:user][:helpdesk_agent]
    if user.agent.blank?
      occasional = (@full_time_agents_count >= @agent_limit)
      Agent.create(user_id: user.id, account_id: @current_account.id, occasional: occasional)
      BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, "completed_agents")
      @full_time_agents_count += 1 unless occasional
    end
  end
  rescue => e
    FsLogger.import("User creation failed with #{e.message} for #{user_prop.email}")
  end
 end
end
