class Import::Servicenow::Start

	include Import::Servicenow::CommonFunctions
	include Import::Constants

	attr_reader :snow_object,:params

	def initialize(parameters={})
		url = parameters[:url]
		user_name = parameters[:user_name]
		password = parameters[:password]
		@requester_roles = []
		parameters[:requester_roles].split(",").each{|role| @requester_roles << role.strip }
		@snow_object = Import::Servicenow::RestClientWrapper.new({:user_name=>user_name,:password =>password,:domain_url => url})
		@params = parameters         
	end

	def perform
		begin	
			@current_account = Account.current
			@current_user = AdminUser.find(params[:admin_user_id])
			disable_notification(@current_account.id)    	    
			save_groups
			save_users
			save_tickets if import_enabled? "ticket"
			save_changes if import_enabled? "change"
			save_release if import_enabled? "release"
			save_problems if import_enabled? "problem"
			enable_notification(@current_account.id)
			SidekiqWorker.enqueue_at(10.minutes.from_now, Import::ImportStatusWorker, { :account_id => @current_account.id, :current_user_id => params[:admin_user_id], :source => :servicenow })
		rescue => e 
			FsLogger.import("Snow Import Failed for account_id::#{@current_account.id} due to #{e.message}")	
			remove_servicenow_keys(@current_account.id)
			stop_import(@current_account.id,e.message)
		ensure
			enable_notification(@current_account.id)
		end
	end
	
	private
		def create_api_request(count,limit,&block)
			quo = count / limit
			rem = count % limit
			loop_count = rem != 0 ? count = quo + 1 : quo
			for i in 1..loop_count do 
				offset = (i-1)*limit
				yield(offset)	
			end
		end

		def start_group_creation offset,limit
			#puts "saving groups for account_id::#{@current_account.id} from #{offset+1} to #{offset+limit}"
			FsLogger.import("saving groups for account_id::#{@current_account.id} from #{offset+1} to #{offset+limit}")
			(snow_object.groups(offset,limit)).each  do |group_hash|
				group_name = group_hash["name"]
				description = group_hash["descripiton"]
				sys_id = group_hash["sys_id"]
				group = @current_account.groups.where('name = ?',group_name).first
				unless group
					group = @current_account.groups.create(:name => group_name,:description => description) #,:import_id => group_prop.import_id)								   
					BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,'completed_groups')
				end
				#return group id in the form service now id, freshservice id
				@group_hash[sys_id] = group.id
			end

		end 

		def save_groups 
			#puts "Starting Group Creation for account_id::#{@current_account.id}"
			FsLogger.import("Starting Group Creation for account_id::#{@current_account.id}")
			@group_hash = {}
			groups_count = (snow_object.groups_count)["stats"]["count"].to_i
			BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash,'total_groups', groups_count)
			create_api_request(groups_count,SNOW_API_RECORD_FETCH_LIMIT) {|offset| start_group_creation(offset,SNOW_API_RECORD_FETCH_LIMIT)}
			#saving group mapping hash in redis instead of passing it as params in resque.
			BaseRedis::SpamWatcher.save_full_hash_in_key(Redis::RedisKeys.key(:snow_fs_groups_mapping,@current_account.id),@group_hash)
		end

		# below function will find  all the users with roles in servicenow.if role name is approver_user,he will be added as
		#collaborator in freshservice if collaborator feature enabled, else he will added as agent itself.
		def get_agent_list offset,limit
			#puts "Get Agent List --> #{offset+1}-#{offset+limit}"
			FsLogger.import("Getting Agent List for account_id::#{@current_account.id} from #{offset+1} to #{offset+limit}")
			(snow_object.users_with_roles(offset,limit)).each do |hash|
				unless @requester_roles.include? hash["role.name"]	
					@agent_sys_ids.add(hash["user.sys_id"])
				end

			end
		end

		def start_user_creation offset,limit,agent_limit,role_ids
			#puts "Entering User Creation #{offset}-#{offset+limit}"
			FsLogger.import("Saving Users for account_id::#{@current_account.id} from #{offset+1} to #{offset+limit}")
			(snow_object.users(offset,limit)).each do |users_hash|
				user_params = {}
				user_params[:name] = users_hash["name"].present? ? users_hash["name"] : users_hash["user_name"]
				user_params[:email] = users_hash["email"]
				user_params[:external_id] = users_hash["sys_id"]
				user_params[:phone] = users_hash["phone"]
				user_params[:mobile] = users_hash["mobile_phone"]
				user_params[:active] = users_hash["active"]
				user_params[:language] = users_hash["preferred_language"]

				if user_params[:email].blank?
					user_params[:phone] = 1234567890 if user_params[:phone].blank?
				end
				if @agent_sys_ids.include?(users_hash["sys_id"])
					user_params[:helpdesk_agent] = true
					user_params[:user_roles_attributes] = [{ role_id: role_ids, scope: User::SCOPE_MAPPING_BY_TOKEN_SYM[:entire_helpdesk], group_id: nil }]
				end
				occasional = (agent_limit and (@full_time_agents_count >= agent_limit)) ? true : false
				# Service User will create or update the user if user params details is are in proper format,else it will return nil.
				# it also return if the user created is an full time agent.
				user_id,full_time_agent_added = Import::Services::User.new({:user_params => user_params,:occasional => occasional}).create_user
				BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,'completed_users')
				if user_id
					@full_time_agents_count += 1 if full_time_agent_added
					@users_hash[users_hash["sys_id"]] = user_id
					@user_name_hash[users_hash["user_name"]] =  user_id
				else
					FsLogger.import("User Creation Failed for account_id::#{@current_account.id} and params is #{{:name => users_hash["name"],:email => users_hash["email"],:user_name => users_hash["user_name"]}}")	
					@users_not_created << {:name => users_hash["name"],:email => users_hash["email"],:user_name => users_hash["user_name"]}
				end
			end
		end 

		def save_users
			@agent_sys_ids = Set.new
			agent_list_count = (snow_object.users_with_roles_count)["stats"]["count"].to_i
			BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash, 'total_users', agent_list_count)
			create_api_request(agent_list_count, SNOW_API_RECORD_FETCH_LIMIT) { |offset| get_agent_list(offset, SNOW_API_RECORD_FETCH_LIMIT) }
			# puts "Agent List size -->",@agent_sys_ids.size
			FsLogger.import("Total agent list for account_id::#{@current_account.id} -->#{@agent_sys_ids.size}")
			FsLogger.import("Starting User Creation for account_id::#{@current_account.id}")
			# the below hash will maintain mapping between snow user id and fs users id
			@users_hash = {}
			# below hash will also maintain mapping, but with snow user_name and fs users id.*use case -> during notes import
			# service now user id will not be available,only user_name will be available in service now notes file.
			@user_name_hash = {}
			@users_not_created = []
			# sample_user is created just in case if any of the ticket/notes is not having requester_id, then sample user will be requester
			# for those ticket,notes.
			sample_user = @current_account.users.find_by_name "System Migrations"
			unless sample_user
				user_params = { name: "System Migrations", phone: "1234567890" }
				sample_user = UserCreateService.new({user_params: user_params}).call
				return unless sample_user
			end
			@users_hash["system_user"] = sample_user.id
			@user_name_hash["system_user"] = sample_user.id
			@full_time_agents_count = @current_account.full_time_agents.count
			agent_limit = @current_account.subscription.agent_limit
			role_ids = @current_account.roles.agent_role.id
			users_count = (snow_object.users_count)["stats"]["count"].to_i
			create_api_request(users_count, SNOW_API_RECORD_FETCH_LIMIT) { |offset| start_user_creation(offset, SNOW_API_RECORD_FETCH_LIMIT, agent_limit, role_ids) }
			spam_watcher = BaseRedis::SpamWatcher
			spam_watcher.connection.pipelined do
				spam_watcher.save_full_hash_in_key(Redis::RedisKeys.key(:snow_fs_users_mapping, @current_account.id), @users_hash)
				spam_watcher.save_full_hash_in_key(Redis::RedisKeys.key(:snow_fs_users_name_mapping, @current_account.id), @user_name_hash)
			end
			# users not created will be added into the redis hash and then  this list will be sent to the admin user who initiated the import.
		end


		def save_tickets 
			incident_count = get_import_items_count "incidents"
			BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash,'total_tickets', incident_count)
			create_api_request(incident_count,SNOW_API_TICKET_LIMIT) {|offset| SidekiqWorker.enqueue(Import::Servicenow::ServicenowTicketImport,{:domain_url => snow_object.domain_url, :ticket_offset => offset, :ticket_limit => SNOW_API_TICKET_LIMIT, :user_name => snow_object.user_name, :password => snow_object.password}) }
		end

		def save_changes
			change_count = get_import_items_count "changes"
			BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash,'total_changes', change_count)
			create_api_request(change_count,SNOW_API_TICKET_LIMIT) {|offset| SidekiqWorker.enqueue(Import::Servicenow::ServicenowChangeImport,{:domain_url => snow_object.domain_url, :change_offset => offset, :change_limit => SNOW_API_TICKET_LIMIT, :user_name => snow_object.user_name, :password => snow_object.password}) }
		end

		def save_release
			release_count = get_import_items_count "release"
			BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash,'total_releases', release_count)
			create_api_request(release_count,SNOW_API_TICKET_LIMIT) {|offset| SidekiqWorker.enqueue(Import::Servicenow::ServicenowReleaseImport,{:domain_url => snow_object.domain_url, :release_offset => offset, :release_limit => SNOW_API_TICKET_LIMIT, :user_name => snow_object.user_name, :password => snow_object.password}) }
		end

		def save_problems
			problem_count = get_import_items_count "problem"
			BaseRedis::SpamWatcher.add_to_hash(Import::Constants.import_status_hash,'total_problems', problem_count)
			create_api_request(problem_count,SNOW_API_TICKET_LIMIT) {|offset| SidekiqWorker.enqueue(Import::Servicenow::ServicenowProblemImport,{:domain_url => snow_object.domain_url, :problem_offset => offset, :problem_limit => SNOW_API_TICKET_LIMIT, :user_name => snow_object.user_name, :password => snow_object.password}) }
		end

		def get_import_items_count module_name
			@allow_full_import_key ||= BaseRedis::SpamWatcher.key_exists?(Redis::RedisKeys.key(:snow_allow_full_import,@current_account.id))
			if @allow_full_import_key
				@count = (snow_object.send("#{module_name}_count"))["stats"]["count"].to_i
			else
				@count ||= BaseRedis::SpamWatcher.get_key(Redis::RedisKeys.key(:snow_import_item_count,@current_account.id)).to_i
				@count = SAMPLE_SNOW_IMPORT_ITEM_COUNT if @count.zero?   
			end
			@count
		end

		def import_enabled? model_type
			@params[:enabled_imports][model_type] == "1"
		end

end