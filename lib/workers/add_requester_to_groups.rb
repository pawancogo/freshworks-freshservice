class Workers::AddRequesterToGroups < BaseWorker
	
	sidekiq_options queue: :requester_group

	def perform(args)
		args.symbolize_keys!
		@account = Account.current
		send(args[:source], args)
	end

	def remove_requester(requester, req_gp_mappings)
		req_gp_mappings.each do |rgm|
			newrelic_begin_rescue {
				rgm.destroy unless rgm.requester_group&.matches(requester)
			} unless rgm.requester_group.present? && (rgm.requester_group.manual_addition || rgm.requester_group.filter_data[:filters].blank?)
		end
	end

	def add_requester(requester, req_gp_mappings)
		return if requester.blocked?
		acc_req_gps = @account.requester_groups.where("id NOT IN (?) AND manual_addition = ?", req_gp_mappings.map(&:group_id).presence || [-1], 0)
		acc_req_gps.find_each do |rg|
			newrelic_begin_rescue {
				rg.requester_group_mappings.create(requester_id: requester.id) if rg.matches(requester) && rg.requester_group_mappings.find_by(requester_id: requester.id).nil?
			}
		end
	end

	def remove_and_add_requester(requester, req_gp_mappings)
		remove_requester(requester, req_gp_mappings)
		add_requester(requester, req_gp_mappings)
	end

	def department_destroy(args)
		user_ids = args[:user_ids]
		requesters = @account.users.where(:helpdesk_agent => false).where(["id IN (?) and blocked = ?", 
			user_ids.presence || [-1], false]).includes([:requester_group_mappings, :requester_groups]) 
		requesters.each { |requester|
			req_gp_mappings = requester.requester_group_mappings
			req_gp_mappings.each do |rgm|
				newrelic_begin_rescue {
					rgm.destroy unless rgm.requester_group.matches(requester)
				} unless rgm.requester_group.manual_addition
			end							
		}
	end

	def requester_group_update(args)
		requester_group = @account.requester_groups.find_by(id: args[:id])
		return if requester_group.nil?
		group_requesters = []
		requester_group.requesters.find_in_batches(batch_size: 300) { |requesters|
			group_requesters += requesters.map(&:id)
			requesters.each { |requester|
				newrelic_begin_rescue {
					unless requester_group.matches(requester)
						rgm = requester_group.requester_group_mappings.find_by(requester_id: requester.id)
						rgm.destroy if rgm
					end
				}
			}
		} if args[:action].to_sym.eql?(:remove_and_add)

		workspace = @account.workspaces_from_cache_by_display_ids[requester_group.workspace_id].make_current
		runtime_scope = workspace.global? ? :account : nil
		contacts = Contacts::FetchService.new(workspace_id: requester_group.workspace_id).call
		contacts_groups = WorkspaceStrategies::Scoper::Base.new(mod: :requester_groups, workspace: workspace, runtime_scope: runtime_scope, include_global: false).call
		excluded_ids = group_requesters.presence || [-1]

		contacts.where.not(id: excluded_ids).where(blocked: false).find_in_batches(batch_size: 300) do |requesters|
			# Due to race condition, it is possible that the requester group may be deleted, but we are still creating a requester_group_mappings entry using already loaded object inside the worker.
			# This results in stale entries being created in the DB and causing issues. So added the check to ensure that the requester group object is present in DB.
			break unless contacts_groups.exists?(id: requester_group.id)
			requesters.each { |requester|
				newrelic_begin_rescue {
					requester_group.requester_group_mappings.create(requester_id: requester.id) if requester_group.matches(requester)
				}
			}
		end
	end

	def itil_user_update(args)
		requester = @account.all_contacts.find_by(id: args[:id])
		return if requester.nil?
		#action can be add, remove or both
		send("#{args[:action]}_requester", requester, requester.requester_group_mappings.includes(:requester_group))
	end
end