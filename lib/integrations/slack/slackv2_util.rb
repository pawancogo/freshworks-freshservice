module Integrations::Slack
	class Slackv2Util
		def remove_slack(installed_app)
			remote_integ_map = get_remote_mapping(installed_app)
			unless remote_integ_map.nil?
				remote_integ_map.destroy
				remove_sidekiq_job installed_app, remote_integ_map
			end
		end

		def add_slack(installed_app)
			remote_integ_map = get_remote_mapping(installed_app)
			if remote_integ_map
				installed_app.errors.add(:base, I18n.t('integrations.slack_v2.message.account_already_linked'))
				raise "slack team has already been linked with another freshservice account.".freeze 
			end
	  		remote_integ_map = Integrations::SlackRemoteUser.new
	  		remote_integ_map.account_id = installed_app.account_id
	  		remote_integ_map.remote_id = installed_app.configs_team_id
	  		remote_integ_map.save
		end

		def send_notification(installed_app)
			remote_integ_map = get_remote_mapping(installed_app)
			if !installed_app.configs_allow_slash_command && installed_app.configs_send_notification
				remove_sidekiq_job(installed_app, remote_integ_map)
			end
			if installed_app.configs_allow_slash_command && installed_app.configs_send_notification
				Itil::Notifier.send_with_sidekiq(:integration_activation, {app: "slack".freeze, subject: "Connect Freshservice to Slack".freeze, team_id: remote_integ_map.remote_id})
				unless get_slack_reminder_job(remote_integ_map)
				  args = {method: "enque_job".freeze, id: installed_app.id , scheduled_time:24.hours.from_now.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: installed_app.account_id , team_id: remote_integ_map.remote_id, to_invoke: 'slack_reminder'} }
                  SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
				end
			end
		end

		private 
			def get_remote_mapping installed_app
				Integrations::SlackRemoteUser.where(remote_id: installed_app.configs_team_id).first
			end

			def remove_sidekiq_job installed_app, remote_integ_map
				job = get_slack_reminder_job(remote_integ_map)
				if job
				  job.delete
				else
				  args = {method: "deque_job".freeze, id: installed_app.id, partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: installed_app.account_id, team_id: remote_integ_map.remote_id, to_invoke: 'slack_reminder'}}
                  SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
				end
			end

			def get_slack_reminder_job(remote_integ_map)
				Sidekiq::ScheduledSet.new.find{|job| job.item['class'] == "Integrations::SlackReminderWorker".freeze && job.item['args'].first['team_id'] == remote_integ_map.remote_id }
			end
	end
end
