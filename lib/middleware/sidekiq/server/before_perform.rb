# frozen_string_literal: true

module Middleware::Sidekiq::Server
	class BeforePerform
		include Redis::RedisKeys
		include Redis::OthersRedis

        attr_reader :job_tag

		def call(worker, msg, queue)
			params = msg['args'].first
			params.symbolize_keys! if params.is_a?(Hash)
			Thread.current[:message_uuid] = msg['uuid']

			msg['start_time'] = Time.now
			Current::MigrationQueue.enable_discovery_downstream! if SidekiqMigrationQueue.discovery_downstream_worker?(queue)
			Current::MigrationQueue.enable_migration_queue! if SidekiqMigrationQueue.migration_queue?(queue)
			Current::MigrationQueue.enable_adhoc_downstream! if SidekiqMigrationQueue.adhoc_downstream?(queue)
			Current::MigrationQueue.enable_supreme_console_worker! if SidekiqMigrationQueue.supreme_console_worker?(queue)
			Current::MigrationQueue.enable_supreme_console_read_only_worker! if SidekiqMigrationQueue.supreme_console_read_only_worker?(queue)
			set_job_tag(worker, params)
			Current::MigrationQueue.enable_discovery_downstream! if SidekiqMigrationQueue.discovery_sidekiq_worker?(queue)
			# Handling partner migrations
			account_id = msg['account_id'] || params[:account_id] || ::Account.current&.id
			if msg['partner_migration']
				Current::PartnerMigration.enable_partner_migration!
				Thread.current["notifications_#{account_id}"] = ::EmailNotification::DISABLE_NOTIFICATION_BULK_APIS if account_id
			else
				Current::PartnerMigration.disable_partner_migration!
				Thread.current["notifications_#{account_id}"] = nil if account_id
			end
			Rails.logger.tagged(msg['jid']) do
				yield
			end
			msg['response_time'] = (Time.now - msg['start_time']).round(2)
			log_details(msg, params)
			clear_restart_count(worker.jid) if msg['restart_limit'].present? # To-do: Need to remove this once Sidekiq-Pro is updated to version 5.2
		ensure
			clear_thread_local_data
		end

		private
			def log_details(msg, params)
				options = {}
				options[:job_tag] =  job_tag if job_tag
				options[:status] = 200
				Sidekiq::JobLogWriter.log_details(msg: msg, params: params, options: options)
			end

			def set_job_tag(worker, args)
          		@job_tag ||= (worker.respond_to?(:job_tag) && worker.job_tag(args)) || nil
        	end

			def clear_restart_count(jid)
				remove_others_redis_key(Redis::RedisKeys.multi_key(:limit_sidekiq_restart, Account.current&.id, jid))
			end

			def clear_thread_local_data
				Account.reset_current
				Workspace.reset_current
				User.reset_current
				Portal.reset_current
				ActsAsTenant.current_tenant = nil
				
				I18n.locale = I18n.default_locale
				Thread.current[:time_zone] = nil
				Thread.current[:shard_selection] = nil
				Thread.current[:message_uuid] = nil
				Thread.current[:custom_labels] = nil
				Thread.current[:observer_doer_id] = nil
				Thread.current[:observer_type] = nil
				# resetting the email config upon job completion since worker set's it to send email via custom mailbox.
				ActionMailer::Base.unset_email_config
				RequestStore.clear!
			end
	end
end