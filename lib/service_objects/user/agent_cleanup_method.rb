module ServiceObjects::User

	class AgentCleanupMethod

		attr_reader :account, :args

		USER_ASSOCIATED_MODELS = [:scheduled_tasks, :report_filters]
		BATCH_SIZE = 100

		def initialize(args)
			@account = Account.current
			@args = args
		end

		def deactivation_cleanups
			return unless args[:user_id]
			remove_from_group_escalation
			remove_from_department_head_or_prime_user
			if user
				remove_from_email_notification
				remove_canned_responses
				remove_scenario_automation
			end
			execute_common_methods
			destroy_achieved_quests
			destroy_support_scores
			destroy_filter_views
		end

		#other associations are destroyed via agent callbacks
		def destroy_cleanups
			return unless args[:user_id]
			reject_contract_renewal_approvals
			execute_common_methods
			destroy_filter_views
			delete_user_from_support_scores
		end

		def execute_common_methods
			delete_user_associated
			delete_user_from_leaderboard
			remove_from_sol_folder_approval_setting
			nullify_from_scenario_actions
			remove_from_sla_policies
			destroy_personalised_columns_view
			remove_from_form_templates
			clear_read_announcement_redis_key
			remove_from_scheduled_tickets
			remove_from_admin_notification
			account.handle_agent_dashboards(args[:user_id])
		end

		private

			def user
				return @user if defined?(@user)
				@user ||= account.all_users.find_by(id: args[:user_id])
			end

			def delete_user_associated
				USER_ASSOCIATED_MODELS.each do |model|
					account.send(model).where(user_id: args[:user_id]).destroy_all
				end
			end

			def delete_user_from_support_scores
				account.support_scores.where(user_id: args[:user_id]).in_batches(of: BATCH_SIZE) { |batch_records| batch_records.destroy_all }
			end

			def delete_user_from_leaderboard
				(0..3).each do |months_counter|
					delete_month = months_counter.month.ago(Time.now.in_time_zone(account.time_zone)).month
					[:mvp, :love, :sharpshooter, :speed].each do |category|
						key = Redis::RedisKeys::GAMIFICATION_AGENTS_LEADERBOARD % { account_id: account.id, category: category, month: delete_month }
						BaseRedis.delete_member_sorted_set_redis(key,args[:user_id])
					end
				end
			end

			def remove_from_group_escalation
				Group.update_all_in_batches({escalate_to: nil, assign_time: nil}, {account_id: account.id, escalate_to: args[:user_id]}, { exec_method_name: { push_to_central_v2: nil }})
				MemcacheKeys.delete_from_cache(MemcacheKeys.key(:account_groups, account.id))
				# Remove workspace group cache
				user.workspaces.each { |workspace| workspace.clear_workspace_groups_from_cache }
			end

			def remove_from_department_head_or_prime_user
				user_id = args[:user_id]
				itil_departs = account.departments.where("head_id = ? or prime_user_id = ?",user_id,user_id)
				itil_departs.each do |depart|
					depart.head_id = nil if depart.head_id == user_id
					depart.prime_user_id = nil if depart.prime_user_id == user_id
					depart.save
				end
			end

			def remove_canned_responses
				account.canned_responses.only_me(user).destroy_all 
			end

			def remove_from_admin_notification
				return unless user
				acc_config = account.account_configuration
				if user.email && acc_config.contact_info[:notification_emails]&.include?(user.email)
					acc_config.contact_info[:notification_emails].delete(user.email)
					acc_config.save
				end
			end

			def remove_from_email_notification
				user.email_notification_agents.destroy_all
			end

			def remove_from_scheduled_tickets
				scheduled_tickets = account.schedules.includes(:period, :handler, :user)
				user_id = args[:user_id].to_s
				scheduled_tickets.each do |ticket|
					if ticket.handler_data.dig(:helpdesk_ticket,:responder_id).eql?(user_id)
						ticket.handler_data[:helpdesk_ticket][:responder_id] = ""
						ticket.save
					end
				end
			end

			def remove_scenario_automation
				account.scn_automations.only_me(user).destroy_all
			end

			def remove_from_sol_folder_approval_setting
				return unless account.features_included?(:solution_approvals)
				folders = account.folders.where("solution_folders.additional_data like '%approval_settings%'")
				folders.each do |folder|
					if folder.additional_data && folder.approval_settings[:approver_ids].present?
						approver_ids = folder.approval_settings[:approver_ids]
						if approver_ids.include?(args[:user_id])
							if approver_ids.size == 1
								folder.additional_data.delete(:approval_settings)
							else
								approver_ids.delete(args[:user_id])
							end
							folder.save
						end
					end
				end
			end

			def destroy_personalised_columns_view
				account.personalised_columns_views.where(user_id: args[:user_id]).destroy_all
			end

			def destroy_filter_views
				return unless user
				all_filter = Wf::Filter.where(account_id: account.id).only_me(user)
				if all_filter.present?
					# setting deactivated user as current user because of destroy_all will trigger the call back that delete the cache for current user
					execute_with_current user do 
						all_filter.destroy_all
					end
				end
			end

			def reject_contract_renewal_approvals
				renewals = account.renewals.pending.where(approver_id: args[:user_id])
				renewals.each do |renewal|
					renewal.comments = "Approval Deleted"
					renewal.approval_processed_at = Time.zone.now
					renewal.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected]
					renewal.approver_id = nil
					renewal.save
				end
			end

			def remove_from_form_templates
				ticket_templates = account.ticket_templates
				user_id = args[:user_id].to_s
				ticket_templates.each do |template|
					template_data = template.template_data
					if template_data[:responder_id].eql?(user_id)
						template_data[:responder_id] = ""
						template.save
					end
				end
				change_templates = account.change_templates
				change_templates.each do |template|
					template_data = template.template_data
					if template_data[:owner_id].eql?(user_id)
						template_data[:owner_id] = ""
						template.save
					end
				end
			end

			def destroy_achieved_quests
				return unless user
				user.achieved_quests.delete_all
			end

			def destroy_support_scores
				return unless user
				user.support_scores.select(:id).find_in_batches(batch_size: BATCH_SIZE) { |batch| SupportScore.where(id: batch.map(&:id)).delete_all }
				agent = user.agent
				agent.remove_agent_score
				agent.update_columns(scoreboard_level_id: nil) if agent.scoreboard_level_id.present?
			end

			def clear_read_announcement_redis_key
				key = Redis::RedisKeys.multi_key(:read_announcement_ids, account.id, args[:user_id])
				BaseRedis.remove_key(key)
			end

			def nullify_from_scenario_actions
				all_scn = account.scn_automations
				user_id = args[:user_id].to_s
				all_scn.each do |item|
					flag = false
					item.action_data.each do |hh|
						if hh[:name].eql?("add_watcher") && hh[:value]&.include?(user_id)
							hh[:value] = "" if hh[:value].is_a?(String)
							hh[:value].delete(user_id) if hh[:value].is_a?(Array)
							flag=true
						end
						if hh[:name].eql?("responder_id") && hh[:value]&.include?(user_id)
							hh[:value] = nil
							flag=true
						end
						if hh[:name].eql?("send_email_to_agent") && hh[:email_to].eql?(user_id)
							hh[:email_to] = nil
							flag=true
						end
					end
					item.save if flag
				end
			end

			def remove_from_sla_policies
				all_sla = account.sla_policies.all_policies
				user_id = args[:user_id]
				all_sla.each do |sla|
					flag = false
					["response","resolution"].each do |type|
						content = sla.escalations[type]
						if content.present? && content.is_a?(Hash)
							content.keys.each do |key|
								ids_arr = content[key][:agents_id]
								if ids_arr.include?(user_id)
									ids_arr.delete(user_id)
									flag = true
								end
						  end
					  end
				  end
				  sla.save if flag
			  end
			end

			def execute_with_current(user, &block)
				old = User.current
				user.make_current
				block.call()
 				ensure
					old.make_current
			end

	end
end
