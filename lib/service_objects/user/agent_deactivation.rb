module ServiceObjects::User

	class AgentDeactivation

		include Rails.application.routes.url_helpers

		attr_reader :account, :user, :agent

		def initialize(args)
			@account = Account.current
			@user = @account.all_users.find(args[:user_id])
			@client_ip = args[:client_ip]
		end

		def execute_deactivation_process
			@agent = user.agent if user
			return unless agent
			nullify_agent_on_all_unresolved_items
			reject_contract_renewal_approvals
			destroy_agent_associated_delegations
			remove_agent_from_freshcaller
			nullify_project_data if account.features_included?(:project)
			if account.has_sandbox?
				Users::ControllerMethods.deactivate_user_in_sandbox(account.sandbox_account_id, user.email)
			end
			remove_from_admin_configs_and_other
			capture_audit_log
			remove_agent_from_oncall
		end

		private

			def capture_audit_log
				Thread.current[:client_ip] = @client_ip
				user.send(:capture_audit_changes_for_privacy,{deactivated: true})
				user.publish_audit_for_privacy(agent,true)
				Thread.current[:client_ip] = nil
			end

			def nullify_agent_on_all_unresolved_items
				agent.tickets.unresolved.find_each(batch_size: 100) do |ticket|
					ticket.update(responder_id: nil)
				end
				# Not added feature check for modules itil & project before removing the data because if feature is removed data will be retained for 30 days.
				["problems","itil_changes","releases"].each do |module_name|
					agent.send(module_name).unresolved.find_each(batch_size: 100) do |item|
						item.update(owner_id: nil)
					end
				end
				agent.itil_tasks.non_completed_tasks.find_each(batch_size: 100) do |task|
					Task::TaskActionService.call(item: task, task_params: {owner_id: nil}, parent_obj: task.taskable, action: :update, skip_validation: true)
				end
			end

			def nullify_project_data
				begin
					params = { model: "Agent".freeze, id: agent.user_id, deactivated: true }
					headers = {account: account, user: User.current, shard: ActiveRecord::Base.current_shard_selection.shard }
					response = ServiceHelpers::ServiceHandler.make_adhoc_call(remove_data_projects_path, "PUT", headers, params )
					Rails.logger.debug "Error:: #{response['errors']}" unless response["errors"].blank?
				rescue => err
					NewRelic::Agent.notice_error(err)
				end
			end

			def reject_contract_renewal_approvals
				renewals = account.renewals.pending.where(approver_id: agent.user_id)
				renewals.each do |renewal|
					renewal.comments = "Approval Deactivated"
					renewal.approval_processed_at = Time.zone.now
					renewal.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:rejected]
					renewal.approver_id = nil
					renewal.save
				end
			end

			def destroy_agent_associated_delegations
				user.delegation.destroy if user.delegation
				delegatee_delegates = user.delegatee_delegates
				delegatee_delegates.destroy_all if delegatee_delegates.present?
			end

			def remove_agent_from_freshcaller
				account.freshcaller_account && account.freshcaller_account.user_credentials.where(user_id: agent.user_id).destroy_all
			end

			def remove_agent_from_oncall
			  return unless user.ocs_in_sync?
				SidekiqWorker.enqueue(Ticket::TicketRespondersDestroyWorker, { object_id: agent.user_id, object_name: agent.name, object_type: :user })
				Ocs::Worker::DeleteUser.enqueue({ product_user_id: agent.user_id } )
			end

			def remove_from_admin_configs_and_other
				ServiceObjects::User::AgentCleanupMethod.new({user_id: agent.user_id}).deactivation_cleanups
			end

	end

end
