module Import::Csv::AgentGroup
	def start_agent_group_import csv_row     
		model_field.symbolize_keys!
		@csv_row = csv_row

		
		agent = convert_requester_or_create_agent
		unless (agent and agent.id) 
			FsLogger.import("Agent group import failed for user #{find_value(model_field,:email)}")
		    return
		end
		#proceed only if such an agent exists
		if value_present?(model_field,:group_name)
				#if there is no group, this will act as an agent import tool.
				group = find_or_create_group 
				create_agent_group_mapping agent,group if group
		end
	end

	def convert_requester_or_create_agent

    # find by email or name
    return unless value_present?(model_field, :email) # return if no email is present
    user = @current_account.user_emails.user_for_email(find_value(model_field, :email))
    return if user and user.deleted
    # create new user and make him agent unless exists
    unless user
      user_params = create_user_params
      user = create_user user_params if user_params[:name]
    else
      user_params = create_user_params
      user_params.delete(:user_roles_attributes)
      if user.agent? || @current_account.freshid_org_v2_enabled?
        # user.split_freshid_attributes(user_params)
      else
        user_params[:freshid] = true
      end
      user = UserUpdateService.new({ user_params: user_params.deep_stringify_keys, user_id: user.id }).call
    end
    return if user.id.nil?
    (@agent_limit and (@full_time_agents_count >= @agent_limit)) ? occasional = true : occasional = false
    unless user.agent
      Agent.create(user_id: user.id, account_id: @current_account.id, occasional: occasional)
      @full_time_agents_count += 1 unless occasional
      BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash, "completed_agents")
    end
    user
  end

	def create_user_params
    
        userparams = Hash[model_field.map {|k,v| [k, find_value(model_field,k)]}]
        
        userparams[:user_roles_attributes] = [{ role_id: @current_account.roles.agent_role.id,
                                                scope: User::SCOPE_MAPPING_BY_TOKEN_SYM[:entire_helpdesk], group_id: nil }]

        userparams[:helpdesk_agent] = true

        userparams

	end

	def create_user user_params
		user = UserCreateService.new({user_params: user_params}).call
		user
	end

	def find_or_create_group
		
		#finding by name, else creating
		group = @current_account.groups.where('name=? ',find_value(model_field,:group_name)).first 
		unless group
			#creating group if it doesnt exist
			group = @current_account.groups.create(:name => find_value(model_field,:group_name))
		end
		group
	end

	def create_agent_group_mapping agent,group
		agent_group_exist =  @current_account.agent_groups.where('user_id =? AND group_id = ?',agent.id,group.id).first
    	@current_account.agent_groups.create(user_id: agent.id, group_id: group.id, workspace_id: @workspace_id) unless agent_group_exist

	end

	def value_present? type,field
		# if the value present in the column is empty, this returns false
		@csv_row[type[field]].blank? ? (return false) : (return true)
	end

	def find_value type,field
		(value_present? type,field) ? (return @csv_row[type[field]].strip) : (return nil)
	end


end
