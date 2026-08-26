module Project
	module CommonControllerMethods 
		def should_validate_user?
			params[:check_ownership] = 1 unless current_user.privilege?(:manage_all_projects)
		end

		def validate_for_destroy?
			params[:check_ownership] = 1 unless current_user.privilege?(:delete_all_projects)
		end

		def forward_to_service
			@parsed_response ||= JSON.parse forward_request
		end

		def soa_response
			@resp ||= JSON.parse @ms_response
		end

		def user_invalid? user_id
			res = if user_id.present?
				agent = current_account.agents_from_cache.detect{ |u| u.user_id == user_id.to_i}
				true if (agent.nil? || !agent.user.privilege?(:view_projects))
			end
			res
		end

		def load_users arg, load_current_user = false
			members = (arg.is_a?(Array)) ? arg : [arg]
			members << current_user.id if load_current_user # load_current_user done for comment loading alone.
			members = members.compact.uniq
			if members.blank?
				@users = {}
			else
				if load_current_user
					users = current_account.all_users.includes(:avatar).where(id: members)
				else
					users = current_account.all_users.includes(:avatar).non_system_users.where(id: members, helpdesk_agent: true)
				end
				@users = Hash[users.map{|u| [u.id,u]}]
			end
		end

		def no_edit_priv
			non_owner && !current_user.privilege?(:manage_all_projects)
		end

		def non_owner
    		@project["owner_id"] != current_user.id
  		end

  		def retrieve_project project_id #make an adhoc call to retrieve info 
  			# {"id"=>4, "title"=>.., "description"=>.., "status"=>1, "priority"=>2, "owner_id"=>5, "display_id"=>4}
  			ServiceHelpers::ServiceHandler.make_adhoc_call(get_project_project_path(:id => project_id), "GET", {:account => current_account, :user => current_user, :shard => env['SHARD'].shard_name})
  		end
	end
end
