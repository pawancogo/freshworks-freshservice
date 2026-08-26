# Ensure that your method is in KAIROS_RECURRING_METHODS for checking Duplicate Scheduling
namespace :kairos_schedules do
	config = {}

	desc 'Loading Kairos Config'
	task :load_config => :environment do
		include Fdadmin::ApiCalls
		begin
			config[:group] = KairosConfig['group']
			config[:url] = KairosConfig['schedule_url']
			config[:header] = {'Content-Type'=>'application/json','service'=>KairosConfig['token'], 'cache-control'=>'no-cache'}
		rescue => e
			puts "Error while loading Kairos Configurations"
			NewRelic::Agent.notice_error(e,{:description => "Error while loading Kairos Configurations"})
		end
	end

	task :destroy_feature_data => :load_config do
		begin
			url_params = {"to_invoke"=>"destroy_feature_data"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			date = Date.today
			date += (6 - date.wday) % 7 # first job to be scheduled on immediate saturday

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['destroy_feature_data']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{date.to_time.utc.iso8601}" , 'recurring'=> { 'cron' => "30 14 * * Sat" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['destroy_feature_data']['webhook_url']}?digest=#{config[:digest]}&to_invoke=destroy_feature_data"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for destroy_feature_data"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for destroy_feature_data"})
		end
	end

	task :multi_account_msp_digest => :load_config do
		begin
			url_params = {"to_invoke"=>"multi_account_msp_digest"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['multi_account_msp_digest']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "0 6 * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['multi_account_msp_digest']['webhook_url']}?digest=#{config[:digest]}&to_invoke=multi_account_msp_digest"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for multi_account_msp_digest"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for multi_account_msp_digest"})
		end
	end

	task :purge_spam_and_deleted_tickets => :load_config do
		begin
			url_params = {"to_invoke"=>"purge_spam_and_deleted_tickets"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['purge_spam_and_deleted_tickets']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "30 * * * 0" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['purge_spam_and_deleted_tickets']['webhook_url']}?digest=#{config[:digest]}&to_invoke=purge_spam_and_deleted_tickets"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for purge_spam_and_deleted_tickets"})
		end
	end

	task :archive_tickets => :load_config do
		begin
			url_params = {"to_invoke"=>"archive_tickets"}
			config[:digest] = generate_md5_digest(url_params)

			next_occuring_date = Date.current.next_occurring(:sunday) # first job to be scheduled on immediate sunday
			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['archive_tickets']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{next_occuring_date.to_time.utc.iso8601}" , 'recurring'=> { 'cron' => "0 0 * * 0" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['archive_tickets']['webhook_url']}?digest=#{config[:digest]}&to_invoke=archive_tickets"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for archive_tickets"})
		end
	end

	task :purge_old_helpdesk_activities => :load_config do
		begin
			url_params = { 'to_invoke' => 'purge_old_helpdesk_activities' }
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload = { 'group' => config[:group], 'job_id' => KairosConfig['jobs']['purge_old_helpdesk_activities']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}", 'recurring'=> { 'cron' => "45 * * * 0" }, 'webhook'=> { url: "#{KairosConfig['jobs']['purge_old_helpdesk_activities']['webhook_url']}?digest=#{config[:digest]}&to_invoke=purge_old_helpdesk_activities" }}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for purge_old_helpdesk_activities"})
		end
	end

	task :webhook_jobs_trigger => :load_config do
		begin
			url_params = { 'to_invoke' => 'webhook_jobs_trigger' }
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload = { 'group' => config[:group], 'job_id' => KairosConfig['jobs']['webhook_jobs_trigger']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}", 'recurring'=> { 'cron' => "*/10 * * * *" }, 'webhook'=> { url: "#{KairosConfig['jobs']['webhook_jobs_trigger']['webhook_url']}?digest=#{config[:digest]}&to_invoke=webhook_jobs_trigger" }}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for webhook_jobs_trigger"})
		end
	end

	task :initiate_explore_plan_sync => :load_config do
		begin
			url_params = { 'to_invoke' => 'initiate_explore_plan_sync' }
			config[:digest] = generate_kairos_md5_digest(url_params)
			payload = { 'group' => config[:group], 'job_id' => KairosConfig['jobs']['initiate_explore_plan_sync']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}", 'recurring'=> { 'cron' => "30 15 * * *" }, 'webhook'=> { url: "#{KairosConfig['jobs']['initiate_explore_plan_sync']['webhook_url']}?digest=#{config[:digest]}&to_invoke=initiate_explore_plan_sync" }}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for initiate_explore_plan_sync"})
		end
	end

	task :purge_deleted_pcr => :load_config do
		begin
			url_params = {"to_invoke"=>"purge_deleted_pcr"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['purge_deleted_pcr']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "30 * * * 0" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['purge_deleted_pcr']['webhook_url']}?digest=#{config[:digest]}&to_invoke=purge_deleted_pcr"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
		rescue => e
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for purge_deleted_pcr"})
		end
  end

	task :clear_central_backup_queue => :load_config do
		begin
			url_params = {"to_invoke"=>"clear_central_backup_queue"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['clear_central_backup_queue']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "*/30 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['clear_central_backup_queue']['webhook_url']}?digest=#{config[:digest]}&to_invoke=clear_central_backup_queue"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for clear_central_backup_queue #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for clear_central_backup_queue"})
		end
	end

	task :archive_data_by_timezone => :load_config do
		begin
			url_params = {"to_invoke"=>"archive_data_by_timezone"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['archive_data_by_timezone']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "5 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['archive_data_by_timezone']['webhook_url']}?digest=#{config[:digest]}&to_invoke=archive_data_by_timezone"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for archive_data_by_timezone #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for archive_data_by_timezone"})
		end
	end

	task :load_archive_data_to_redshift => :load_config do
		begin
			url_params = {"to_invoke"=>"load_archive_data_to_redshift"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['load_archive_data_to_redshift']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "35 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['load_archive_data_to_redshift']['webhook_url']}?digest=#{config[:digest]}&to_invoke=load_archive_data_to_redshift"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for load_archive_data_to_redshift #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for load_archive_data_to_redshift"})
		end
  end

	task :load_regenerated_to_redshift => :load_config do
		begin
			url_params = {"to_invoke"=>"load_regenerated_to_redshift"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['load_regenerated_to_redshift']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "45 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['load_regenerated_to_redshift']['webhook_url']}?digest=#{config[:digest]}&to_invoke=load_regenerated_to_redshift"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for load_regenerated_to_redshift #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for load_regenerated_to_redshift"})
		end
	end

	task :rotate_d42_certificates => :load_config do
		begin
			url_params = {"to_invoke"=>"rotate_d42_certificates"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['rotate_d42_certificates']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "0 0 * * 0" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['rotate_d42_certificates']['webhook_url']}?digest=#{config[:digest]}&to_invoke=rotate_d42_certificates"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for rotate_d42_certificates #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for rotate_d42_certificates"})
		end
	end

	task :run_redshift_table_vaccum => :load_config do
		begin
			url_params = {"to_invoke"=>"run_redshift_table_vaccum"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['run_redshift_table_vaccum']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "30 5 * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['run_redshift_table_vaccum']['webhook_url']}?digest=#{config[:digest]}&to_invoke=run_redshift_table_vaccum"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for run_redshift_table_vaccum #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for run_redshift_table_vaccum"})
		end
	end

	task :asset_expiry_notification => :load_config do
		begin
			#hardware_asset_expiry_notification_by_timezone
			url_params = {"to_invoke"=>"hardware_asset_expiry_notification_by_timezone"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['hardware_asset_expiry_notification_by_timezone']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "0 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['hardware_asset_expiry_notification_by_timezone']['webhook_url']}?digest=#{config[:digest]}&to_invoke=hardware_asset_expiry_notification_by_timezone"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "hardware_asset_expiry_notification #{response}"

			#software_asset_expiry_notification_by_timezone
			url_params = {"to_invoke"=>"software_asset_expiry_notification_by_timezone"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['software_asset_expiry_notification_by_timezone']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "30 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['software_asset_expiry_notification_by_timezone']['webhook_url']}?digest=#{config[:digest]}&to_invoke=software_asset_expiry_notification_by_timezone"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "software_asset_expiry_notification #{response}"
		rescue => e
			puts "Error while scheduling job in kairos for asset_expiry_notification #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for asset_expiry_notification"})
		end
	end

	task :perform_schedule_by_timezone => :load_config do
		begin
			url_params = {"to_invoke"=>"perform_schedule_by_timezone"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['perform_schedule_by_timezone']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "5 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['perform_schedule_by_timezone']['webhook_url']}?digest=#{config[:digest]}&to_invoke=perform_schedule_by_timezone"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for perform_schedule_by_timezone #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for perform_schedule_by_timezone"})
		end
	end

	task :purge_suspended_accounts => :load_config do
		begin
			url_params = {"to_invoke"=>"purge_suspended_accounts"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['purge_suspended_accounts']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "30 12 * * 6" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['purge_suspended_accounts']['webhook_url']}?digest=#{config[:digest]}&to_invoke=purge_suspended_accounts"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for purge_suspended_accounts #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for purge_suspended_accounts"})
		end
	end

	task :plan_mismatch_accounts => :load_config do
		begin
			url_params = {"to_invoke"=>"plan_mismatch_accounts"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['plan_mismatch_accounts']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "00 17 * * Sat" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['plan_mismatch_accounts']['webhook_url']}?digest=#{config[:digest]}&to_invoke=plan_mismatch_accounts"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
			puts "#{to_invoke} job scheduled successfully: #{response}"
		rescue => e
			puts "Error while scheduling job in kairos for plan_mismatch_accounts #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for plan_mismatch_accounts"})
		end
	end

	task :update_contract_status => :load_config do
		begin
			url_params = {"to_invoke"=>"update_contract_status"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['update_contract_status']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "26 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['update_contract_status']['webhook_url']}?digest=#{config[:digest]}&to_invoke=update_contract_status"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for update_contract_status #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for update_contract_status"})
		end
	end

	task :destroy_cmdb_data => :load_config do
		begin
			url_params = {"to_invoke"=>"destroy_cmdb_data"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['destroy_cmdb_data']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "30 2 * * 6" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['destroy_cmdb_data']['webhook_url']}?digest=#{config[:digest]}&to_invoke=destroy_cmdb_data"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for destroy_cmdb_data #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for destroy_cmdb_data"})
		end
	end

	task :fetch_yammer_posts => :load_config do
		begin
			url_params = {"to_invoke"=>"fetch_yammer_posts"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['fetch_yammer_posts']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "1,16,31,36 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['fetch_yammer_posts']['webhook_url']}?digest=#{config[:digest]}&to_invoke=fetch_yammer_posts"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for fetch_yammer_posts #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for fetch_yammer_posts"})
		end
	end

	task :google_contact_sync => :load_config do
		begin
			url_params = {"to_invoke"=>"google_contact_sync"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['google_contact_sync']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "10 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['google_contact_sync']['webhook_url']}?digest=#{config[:digest]}&to_invoke=google_contact_sync"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for google_contact_sync #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for google_contact_sync"})
		end
	end

	task :fetch_chrome_devices => :load_config do
		begin
			url_params = {"to_invoke"=>"fetch_chrome_devices"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['fetch_chrome_devices']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "45 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['fetch_chrome_devices']['webhook_url']}?digest=#{config[:digest]}&to_invoke=fetch_chrome_devices"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for fetch_chrome_devices #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for fetch_chrome_devices"})
		end
	end

	task :find_announcements => :load_config do
		begin
			url_params = {"to_invoke"=>"find_announcements"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['find_announcements']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "30 12 * * 6" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['find_announcements']['webhook_url']}?digest=#{config[:digest]}&to_invoke=find_announcements"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for find_announcements #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for find_announcements"})
		end
	end


	task :supervisor => :load_config do
		begin
			#paid
			url_params = {"to_invoke"=>"paid_account_supervisor"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['paid_account_supervisor']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "34 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['paid_account_supervisor']['webhook_url']}?digest=#{config[:digest]}&to_invoke=paid_account_supervisor"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "Paid Supervisor #{response}"

			#Free
			url_params = {"to_invoke"=>"free_account_supervisor"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['free_account_supervisor']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "24 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['free_account_supervisor']['webhook_url']}?digest=#{config[:digest]}&to_invoke=free_account_supervisor"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "Free Supervisor #{response}"

			#trial
			url_params = {"to_invoke"=>"trial_account_supervisor"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['trial_account_supervisor']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "9 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['trial_account_supervisor']['webhook_url']}?digest=#{config[:digest]}&to_invoke=trial_account_supervisor"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "Trial Supervisor #{response}"
		rescue => e
			puts "Error while scheduling job in kairos for supervisor #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for supervisor"})
		end
	end

	task :sla => :load_config do
		begin
			#paid
			url_params = {"to_invoke"=>"paid_sla"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['paid_sla']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "11,26,41,56 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['paid_sla']['webhook_url']}?digest=#{config[:digest]}&to_invoke=paid_sla"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "Paid sla #{response}"

			#Free
			url_params = {"to_invoke"=>"free_sla"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['free_sla']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "6,21,36,51 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['free_sla']['webhook_url']}?digest=#{config[:digest]}&to_invoke=free_sla"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "Free sla #{response}"

			#trial
			url_params = {"to_invoke"=>"trial_sla"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['trial_sla']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "1,16,31,46 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['trial_sla']['webhook_url']}?digest=#{config[:digest]}&to_invoke=trial_sla"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "Trial sla #{response}"
		rescue => e
			puts "Error while scheduling job in kairos for sla #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for sla"})
		end
	end

	task ola: :load_config do
		begin
			map_of_ola_type_to_cron_setting = { paid_ola: "12,27,42,57 * * * *",
												free_ola: "7,22,37,52 * * * *",
												trial_ola: "2,17,32,47 * * * *" }

			map_of_ola_type_to_cron_setting.each do |ola_type, cron_setting|
				ola_type_string = ola_type.to_s
				url_params = { 'to_invoke' => ola_type_string }
				config[:digest] = generate_kairos_md5_digest(url_params)
				kairos_config = KairosConfig['jobs'][ola_type_string]
				payload = { group: config[:group],
										job_id: kairos_config['job_id'],
										data: {},
										scheduled_time: "#{Time.now.utc.iso8601}",
										recurring: { cron: cron_setting },
										webhook: { url: "#{kairos_config['webhook_url']}?digest=#{config[:digest]}&to_invoke=#{ola_type_string}" } }
				response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
				puts "#{ola_type_string.titlecase} #{response}"
			end
		rescue => e
			puts "Error while scheduling job in kairos for sla #{e.message}"
			NewRelic::Agent.notice_error(e, { :description => "Error while scheduling job in kairos for ola" })
		end
	end

	task :resque => :load_config do
		begin
			unless Rails.env.production?
				puts "Environment should be production"
				next
			end 
			#resque_failed_jobs_watcher
			url_params = {"to_invoke"=>"resque_failed_jobs_watcher"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['resque_failed_jobs_watcher']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "5,35 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['resque_failed_jobs_watcher']['webhook_url']}?digest=#{config[:digest]}&to_invoke=resque_failed_jobs_watcher"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "resque_failed_jobs_watcher #{response}"

			#resque_total_jobs_watcher
			url_params = {"to_invoke"=>"resque_total_jobs_watcher"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['resque_total_jobs_watcher']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "6,21,36,51 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['resque_total_jobs_watcher']['webhook_url']}?digest=#{config[:digest]}&to_invoke=resque_total_jobs_watcher"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "resque_total_jobs_watcher #{response}"

			#monitor_resque
			url_params = {"to_invoke"=>"monitor_resque"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['monitor_resque']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "19,49 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['monitor_resque']['webhook_url']}?digest=#{config[:digest]}&to_invoke=monitor_resque"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "monitor_resque #{response}"

			#clear_resque_jobs
			url_params = {"to_invoke"=>"clear_resque_jobs"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['clear_resque_jobs']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "3,33 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['clear_resque_jobs']['webhook_url']}?digest=#{config[:digest]}&to_invoke=clear_resque_jobs"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "clear_resque_jobs #{response}"
		rescue => e
			puts "Error while scheduling job in kairos for resque #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for resque"})
		end
	end

	task :upcoming_helpdesk_scheduled_tasks => :load_config do
		begin
			url_params = {"to_invoke"=>"upcoming_helpdesk_scheduled_tasks"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['upcoming_helpdesk_scheduled_tasks']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "0 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['upcoming_helpdesk_scheduled_tasks']['webhook_url']}?digest=#{config[:digest]}&to_invoke=upcoming_helpdesk_scheduled_tasks"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "response #{response}"

		rescue => e
			puts "Error while scheduling job in kairos for upcoming_helpdesk_scheduled_tasks #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for upcoming_helpdesk_scheduled_tasks"})
		end
	end

	task :dangling_helpdesk_scheduled_tasks => :load_config do
		begin
			url_params = {"to_invoke"=>"dangling_helpdesk_scheduled_tasks"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['dangling_helpdesk_scheduled_tasks']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "0,30 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['dangling_helpdesk_scheduled_tasks']['webhook_url']}?digest=#{config[:digest]}&to_invoke=dangling_helpdesk_scheduled_tasks"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts "response #{response}"

		rescue => e
			puts "Error while scheduling job in kairos for dangling_helpdesk_scheduled_tasks #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for dangling_helpdesk_scheduled_tasks"})
		end
	end

  task :saas_sqs_poller => :load_config do
    begin
      url_params = {"to_invoke"=>"saas_sqs_poller"}
      config[:digest] = generate_kairos_md5_digest(url_params)

      payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['saas_sqs_poller']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "*/10 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['saas_sqs_poller']['webhook_url']}?digest=#{config[:digest]}&to_invoke=saas_sqs_poller"}}
      response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
      puts response
    rescue => e
      puts "Error while scheduling job in kairos for saas_sqs_poller"
      NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for saas_sqs_poller"})
    end
  end

  task :saas_users_cleanup => :load_config do
    begin
      url_params = {"to_invoke"=>"saas_users_cleanup"}
      config[:digest] = generate_kairos_md5_digest(url_params)

      payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['saas_users_cleanup']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "0 */2 * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['saas_users_cleanup']['webhook_url']}?digest=#{config[:digest]}&to_invoke=saas_users_cleanup"}}
      response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
      puts response
    rescue => e
      puts "Error while scheduling job in kairos for saas_users_cleanup"
      NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for saas_users_cleanup"})
    end
  end

  task managed_assets_count_sync: :load_config do
    begin
      url_params = { 'to_invoke' => 'managed_assets_count_sync' }
      config[:digest] = generate_kairos_md5_digest(url_params)

      payload={ 'group' => config[:group], 'job_id' => KairosConfig['jobs']['managed_assets_count_sync']['job_id'], 'data'=> {}, 'scheduled_time' => "#{Time.now.utc.iso8601}", 'recurring'=> { 'cron' => '0 9 * * */1' }, 'webhook' => { url: "#{KairosConfig['jobs']['managed_assets_count_sync']['webhook_url']}?digest=#{config[:digest]}&to_invoke=managed_assets_count_sync" } }
      response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
    rescue => e
      NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for managed_assets_count_sync"})
    end
  end

	task :cmdb_applications_sync => :load_config do
		begin
			url_params = {"to_invoke"=>"cmdb_applications_sync"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['cmdb_applications_sync']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "*/20 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['cmdb_applications_sync']['webhook_url']}?digest=#{config[:digest]}&to_invoke=cmdb_applications_sync"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for cmdb_applications_sync"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for cmdb_applications_sync"})
		end
	end

  task :clear_saas_addon_trial => :load_config do
    begin
      url_params = {"to_invoke"=>"clear_saas_addon_trial"}
      config[:digest] = generate_kairos_md5_digest(url_params)

      payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['clear_saas_addon_trial']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "0 0 * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['clear_saas_addon_trial']['webhook_url']}?digest=#{config[:digest]}&to_invoke=clear_saas_addon_trial"}}
      response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
      puts response
    rescue => e
      puts "Error while scheduling job in kairos for clear_saas_addon_trial"
      NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for clear_saas_addon_trial"})
    end
  end

  task :update_app_users_and_installations_usage => :load_config do
    begin
      url_params = {"to_invoke"=>"update_app_users_and_installations_usage"}
      config[:digest] = generate_kairos_md5_digest(url_params)
      payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['update_app_users_and_installations_usage']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => KairosConfig['jobs']['update_app_users_and_installations_usage']['recurring_cron'] } ,'webhook'=> {:url => "#{KairosConfig['jobs']['update_app_users_and_installations_usage']['webhook_url']}?digest=#{config[:digest]}&to_invoke=update_app_users_and_installations_usage"}}
      response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
      puts response
    rescue => e
      puts "Error while scheduling job in kairos for update_app_users_and_installations_usage"
    end
  end

	task :check_freshrelease_notifications => :load_config do
		begin
			url_params = {to_invoke: 'check_freshrelease_notifications'}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={
				group: config[:group],
				job_id: KairosConfig['jobs']['check_freshrelease_notifications']['job_id'],
				data: {},
				scheduled_time: "#{Time.now.utc.iso8601}",
				recurring: { cron: "*/5 * * * *" }, # check for notifications every 5 minutes
				webhook: {
					:url => "#{KairosConfig['jobs']['check_freshrelease_notifications']['webhook_url']}?digest=#{config[:digest]}&to_invoke=check_freshrelease_notifications"
				}
			}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for check_freshrelease_notifications #{e.message}"
			NewRelic::Agent.notice_error(e,{description: 'Error while scheduling job in kairos for check_freshrelease_notifications'})
		end
  end

	task :cloud_discovery_sqs_poller => :load_config do
		begin
			url_params = {"to_invoke"=>"cloud_discovery_sqs_poller"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['cloud_discovery_sqs_poller']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "*/15 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['cloud_discovery_sqs_poller']['webhook_url']}?digest=#{config[:digest]}&to_invoke=cloud_discovery_sqs_poller"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for cloud_discovery_sqs_poller"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for cloud_discovery_sqs_poller"})
		end
	end

	task :cloud_sync_sqs_poller => :load_config do
		begin
			url_params = {"to_invoke"=>"cloud_sync_sqs_poller"}
			config[:digest] = generate_kairos_md5_digest(url_params)
			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['cloud_sync_sqs_poller']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "*/15 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['cloud_sync_sqs_poller']['webhook_url']}?digest=#{config[:digest]}&to_invoke=cloud_sync_sqs_poller"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			Rails.logger.info "cloud_sync_sqs_poller has been triggered"
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for cloud_sync_sqs_poller"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for cloud_sync_sqs_poller"})
		end
	end

	task :poll_sqs_dead_set_queue => :load_config do
		begin
			url_params = {"to_invoke"=>"poll_sqs_dead_set_queue"}
			config[:digest] = generate_kairos_md5_digest(url_params)

			payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['poll_sqs_dead_set_queue']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{Time.now.utc.iso8601}" , 'recurring'=> { 'cron' => "*/30 * * * *" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['poll_sqs_dead_set_queue']['webhook_url']}?digest=#{config[:digest]}&to_invoke=poll_sqs_dead_set_queue"}}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			puts "Error while scheduling job in kairos for poll_sqs_dead_set_queue #{e.message}"
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for poll_sqs_dead_set_queue"})
		end
  end

  task :inactive_probe_report => :load_config do
    begin
      url_params = { 'to_invoke' => 'inactive_probe_report' }
      config[:digest] = generate_md5_digest(url_params)
      payload={'group' => config[:group], 'job_id' => KairosConfig['jobs']['inactive_probe_report']['job_id'], 'data' => {}, 'scheduled_time' => "#{Time.now.utc.iso8601}" , 'recurring' => { 'cron' => KairosConfig['jobs']['inactive_probe_report']['recurring_cron'] } ,'webhook' => { url: "#{KairosConfig['jobs']['inactive_probe_report']['webhook_url']}?digest=#{ config[:digest] }&to_invoke=inactive_probe_report" }}
      response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
      puts response
    rescue => e
      puts 'Error while scheduling job in kairos for inactive_probe_report'
      NewRelic::Agent.notice_error(e,{:description => 'Error while scheduling job in kairos for inactive_probe_report'})
    end
  end

	task :msteams_oauth_v2_authorize_notification => :load_config do
		begin
			url_params = { 'to_invoke' => 'msteams_oauth_v2_authorize_notification' }
			config[:digest] = generate_kairos_md5_digest(url_params)
			payload={'group' => config[:group], 'job_id' => KairosConfig['jobs']['msteams_oauth_v2_authorize_notification']['job_id'], 'data' => {}, 'scheduled_time' => "#{Time.now.utc.iso8601}" , 'recurring' => { 'cron' => KairosConfig['jobs']['msteams_oauth_v2_authorize_notification']['recurring_cron'] } ,'webhook' => { url: "#{KairosConfig['jobs']['msteams_oauth_v2_authorize_notification']['webhook_url']}?digest=#{ config[:digest] }&to_invoke=msteams_oauth_v2_authorize_notification" }}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
    rescue => e
			puts 'Error while scheduling job in kairos for msteams_oauth_v2_authorize_notification'
			NewRelic::Agent.notice_error(e,{:description => 'Error while scheduling job in kairos for msteams_oauth_v2_authorize_notification'})
		end
  end

  task purge_asset_candidates: :load_config do
    begin
      url_params = {'to_invoke' => 'purge_asset_candidates'}
      config[:digest] = generate_kairos_md5_digest(url_params)
      payload={'group' => config[:group], 'job_id' => KairosConfig['jobs']['purge_asset_candidates']['job_id'], 'data' => {}, 'scheduled_time' => "#{Time.now.utc.iso8601}" , 'recurring' => { 'cron' => KairosConfig['jobs']['purge_asset_candidates']['recurring_cron'] }, 'webhook' => {url: "#{KairosConfig['jobs']['purge_asset_candidates']['webhook_url']}?digest=#{config[:digest]}&to_invoke=purge_asset_candidates"}}
      response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
      puts response
    rescue => e
      puts 'Error while scheduling job in kairos for purging asset candidates'
      NewRelic::Agent.notice_error(e, { description: 'Error while scheduling job in kairos for purging asset candidates'})
    end
  end
	
	task purge_deleted_workflows: :load_config do
		begin
			date = if Date.today.sunday?
				  (Time.now < Date.today + 9.hours) ? Date.today + 9.hours : Date.today.next_occurring(:sunday) + 9.hours
				else
				  Date.today.next_occurring(:sunday) + 9.hours
				end
			url_params = {"to_invoke"=>"purge_deleted_workflows"}
			config[:digest] = generate_kairos_md5_digest(url_params)
			payload = {
				'group'=> config[:group],
				'job_id'=> KairosConfig['jobs']['purge_deleted_workflows']['job_id'],
				'data'=> {},
				'scheduled_time'=> "#{date.to_time.utc.iso8601}",
				'recurring'=> { 'cron' => KairosConfig['jobs']['purge_deleted_workflows']['recurring_cron'] },
				'webhook'=> { url: "#{KairosConfig['jobs']['purge_deleted_workflows']['webhook_url']}?digest=#{config[:digest]}&to_invoke=purge_deleted_workflows"}
			}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			puts response
		rescue => e
			NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for purge_deleted_workflows"})
		end
	end

  task api_v1_deprecation_admin_notification: :load_config do
	begin
	  cron_type_string = 'api_v1_deprecation_admin_notification'
	  cron_setting = "0 0 * * 3"
	  url_params = { 'to_invoke' => cron_type_string }
	  config[:digest] = generate_kairos_md5_digest(url_params)
	  kairos_config = KairosConfig['jobs'][cron_type_string]
	  payload = { group: config[:group],
				  job_id: kairos_config['job_id'],
				  data: {},
				  scheduled_time: "#{Time.now.utc.iso8601}",
				  recurring: { cron: cron_setting},
				  webhook: { url: "#{kairos_config['webhook_url']}?digest=#{config[:digest]}&to_invoke=#{cron_type_string}" }
				}
	  response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
	  Rails.logger.debug "#{cron_type_string.titlecase} #{response}"

	rescue => e
	  error_string = "Error sending notification to admin about WFA & PC V1 URL usage #{e.message}"
	  Rails.logger.error error_string
	  NewRelic::Agent.notice_error(e, { :description => error_string })
	end
  end
  task api_v1_blocking_notification: :load_config do
	begin
	  cron_type_string = 'api_v1_blocking_notification'
	  cron_setting = "0 * * * *"
	  url_params = { 'to_invoke' => cron_type_string }
	  config[:digest] = generate_kairos_md5_digest(url_params)
	  kairos_config = KairosConfig['jobs'][cron_type_string]
	  payload = { group: config[:group],
				  job_id: kairos_config['job_id'],
				  data: {},
				  scheduled_time: "#{Time.now.utc.iso8601}",
				  recurring: { cron: cron_setting},
				  webhook: { url: "#{kairos_config['webhook_url']}?digest=#{config[:digest]}&to_invoke=#{cron_type_string}" }
				}
	  response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
	  Rails.logger.debug "#{cron_type_string.titlecase} #{response}"
	rescue => e
	  error_string = "Error sending notification to admin about WFA & PC V1 URL usage #{e.message}"
	  Rails.logger.error error_string
	  NewRelic::Agent.notice_error(e, { :description => error_string })
	end
  end

  task schedule_sandbox_timeout: :load_config do
	begin
	  cron_type_string = 'schedule_sandbox_timeout'
	  cron_setting = "0/30 * * * *"
	  url_params = { 'to_invoke' => cron_type_string }
	  config[:digest] = generate_kairos_md5_digest(url_params)
	  kairos_config = KairosConfig['jobs'][cron_type_string]
	  payload = { group: config[:group],
				  job_id: kairos_config['job_id'],
				  data: {},
				  scheduled_time: "#{Time.now.utc.iso8601}",
				  recurring: { cron: cron_setting},
				  webhook: { url: "#{kairos_config['webhook_url']}?digest=#{config[:digest]}&to_invoke=#{cron_type_string}" }
				}
	  response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
	  Rails.logger.debug "#{cron_type_string.titlecase} #{response}"
	rescue => e
	  error_string = "Error while executing schedule_sandbox_timeout #{e.message}"
	  Rails.logger.error error_string
	  NewRelic::Agent.notice_error(e, { :description => error_string })
	end
  end

  task :remove_forget_user_slow_queue => :load_config do
	begin
		url_params = {"to_invoke"=>"remove_forget_user_slow_queue"}
		config[:digest] = generate_kairos_md5_digest(url_params)
		# Schedule today if today is tuesday, else schedule for next tuesday
		date  = Date.today.tuesday? ? Date.today + 8.hours : Date.today.next_occurring(:tuesday) + 8.hours
		payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['remove_forget_user_slow_queue']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{date.to_time.utc.iso8601}" , 'recurring'=> { 'cron' => "00 08 * * Tue" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['remove_forget_user_slow_queue']['webhook_url']}?digest=#{config[:digest]}&to_invoke=remove_forget_user_slow_queue"}}
		response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
		puts response
	rescue => e
		puts "Error while scheduling job in kairos for remove_forget_user_slow_queue #{e.message}"
		NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for remove_forget_user_slow_queue"})
	end
  end

  task :check_forger_user_load => :load_config do
	begin
		url_params = {"to_invoke"=>"check_forger_user_load"}
		config[:digest] = generate_kairos_md5_digest(url_params)
		# Schedule today if today is friday, else schedule for next friday
		date  = Date.today.friday? ? Date.today + 17.hours : Date.today.next_occurring(:friday) + 17.hours
		payload={'group'=> config[:group], 'job_id'=> KairosConfig['jobs']['check_forger_user_load']['job_id'], 'data'=> {}, 'scheduled_time'=> "#{date.to_time.utc.iso8601}" , 'recurring'=> { 'cron' => "00 17 * * Fri" } ,'webhook'=> {:url => "#{KairosConfig['jobs']['check_forger_user_load']['webhook_url']}?digest=#{config[:digest]}&to_invoke=check_forger_user_load"}}
		response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
		puts response
	rescue => e
		puts "Error while scheduling job in kairos for check_forger_user_load #{e.message}"
		NewRelic::Agent.notice_error(e,{:description => "Error while scheduling job in kairos for check_forger_user_load"})
	end
  end

  task :toggle_agent_availability => :load_config do
    schedule_kairos_job(to_invoke: 'toggle_agent_availability', scheduled_time: "#{Time.now.utc.iso8601}", config: config)
  end

    task :dst_schedule_seed_spring => :load_config do
      schedule_kairos_job(to_invoke: 'dst_schedule_seed_spring', scheduled_time: Time.now.utc.iso8601, config: config)
    end

    task :dst_schedule_seed_fall => :load_config do
      schedule_kairos_job(to_invoke: 'dst_schedule_seed_fall', scheduled_time: Time.now.utc.iso8601, config: config)
    end


	task :freddy_copilot_license_usage_email => :load_config do
		begin
			cron_type_string = 'freddy_copilot_license_usage_email'
			url_params = { 'to_invoke' => cron_type_string }
			config[:digest] = generate_kairos_md5_digest(url_params)
			kairos_config = KairosConfig['jobs'][cron_type_string]
			payload = {
				group: config[:group],
				job_id: kairos_config['job_id'],
				data: {},
				scheduled_time: "#{Time.now.utc.iso8601}",
				recurring: { cron: kairos_config['recurring_cron'] },
				webhook: { url: "#{kairos_config['webhook_url']}?digest=#{config[:digest]}&to_invoke=#{cron_type_string}" }
			}
			response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
			Rails.logger.debug "#{cron_type_string.titlecase} #{response}"
		rescue => e
			error_string = "Error while scheduling job in kairos for freddy_copilot_license_usage_email: #{e.message}"
			Rails.logger.error error_string
			NewRelic::Agent.notice_error(e, { description: error_string })
		end
	end

  def schedule_kairos_job(to_invoke:, scheduled_time:, config:)
    begin
      url_params = config[:model] ? { 'to_invoke' => to_invoke, 'model' => config[:model] } : { 'to_invoke' => to_invoke }
      config[:digest] = generate_kairos_md5_digest(url_params)

      kairos_job_config = KairosConfig['jobs'][to_invoke] || {}
      webhook_base = kairos_job_config['webhook_url']

      webhook_url = "#{webhook_base}?digest=#{config[:digest]}&to_invoke=#{to_invoke}"
      webhook_url += "&model=#{config[:model]}" if config[:model]

      payload = {
        'group' => config[:group],
        'job_id' => config[:job_id] || kairos_job_config['job_id'],
        'data' => {},
        'scheduled_time' => scheduled_time,
        'recurring' => { 'cron' => config[:cron] || kairos_job_config['recurring_cron'] },
        'webhook' => { 'url' => webhook_url }
      }
      response = RestClient::Request.execute(method: :post, url: config[:url], headers: config[:header], payload: payload.to_json)
      puts "#{to_invoke} job scheduled successfully: #{response}"
    rescue => e
      error_message = "Error while scheduling job in kairos for #{to_invoke}: #{e.message}"
      puts error_message
      NewRelic::Agent.notice_error(e, { description: error_message })
      raise e
    end
  end

  def calculate_next_cron_time(cron_expression)
		Fugit::Cron.parse(cron_expression).next_time.utc
  end

  # Auto-generated task for purge job: itil_tasks
  # Purge soft-deleted standalone tasks
  task register_purge_itil_tasks: :load_config do
    model_key = 'itil_tasks'
    purge_config = YAML.safe_load_file(Rails.root.join('config', 'purge_records.yml'), aliases: true)
    model_config = purge_config.dig('models', model_key)
  
    unless model_config
      puts "Model '#{model_key}' not found in purge_records.yml"
      next
    end
  
    cron_expression = model_config['cron']
    scheduled_time = calculate_next_cron_time(cron_expression)
  
    config[:cron] = cron_expression
    config[:job_id] = "FS_PURGE_#{model_key.upcase}"
    config[:model] = model_key
  
    schedule_kairos_job(
      to_invoke: 'purge_records',
      scheduled_time: scheduled_time.iso8601,
      config: config
    )
  end


  # Auto-generated task for purge job: solution_articles
  # Purge soft-deleted solution articles
  task register_purge_solution_articles: :load_config do
    model_key = 'solution_articles'
    purge_config = YAML.safe_load_file(Rails.root.join('config', 'purge_records.yml'), aliases: true)
    model_config = purge_config.dig('models', model_key)
  
    unless model_config
      puts "Model '#{model_key}' not found in purge_records.yml"
      next
    end
  
    cron_expression = model_config['cron']
    scheduled_time = calculate_next_cron_time(cron_expression)
  
    config[:cron] = cron_expression
    config[:job_id] = "FS_PURGE_#{model_key.upcase}"
    config[:model] = model_key
  
    schedule_kairos_job(
      to_invoke: 'purge_records',
      scheduled_time: scheduled_time.iso8601,
      config: config
    )
  end


  # Auto-generated task for purge job: solution_folders
  # Purge soft-deleted solution folders
  task register_purge_solution_folders: :load_config do
    model_key = 'solution_folders'
    purge_config = YAML.safe_load_file(Rails.root.join('config', 'purge_records.yml'), aliases: true)
    model_config = purge_config.dig('models', model_key)
  
    unless model_config
      puts "Model '#{model_key}' not found in purge_records.yml"
      next
    end
  
    cron_expression = model_config['cron']
    scheduled_time = calculate_next_cron_time(cron_expression)
  
    config[:cron] = cron_expression
    config[:job_id] = "FS_PURGE_#{model_key.upcase}"
    config[:model] = model_key
  
    schedule_kairos_job(
      to_invoke: 'purge_records',
      scheduled_time: scheduled_time.iso8601,
      config: config
    )
  end


  # Auto-generated task for purge job: solution_categories
  # Purge soft-deleted solution categories
  task register_purge_solution_categories: :load_config do
    model_key = 'solution_categories'
    purge_config = YAML.safe_load_file(Rails.root.join('config', 'purge_records.yml'), aliases: true)
    model_config = purge_config.dig('models', model_key)
  
    unless model_config
      puts "Model '#{model_key}' not found in purge_records.yml"
      next
    end
  
    cron_expression = model_config['cron']
    scheduled_time = calculate_next_cron_time(cron_expression)
  
    config[:cron] = cron_expression
    config[:job_id] = "FS_PURGE_#{model_key.upcase}"
    config[:model] = model_key
  
    schedule_kairos_job(
      to_invoke: 'purge_records',
      scheduled_time: scheduled_time.iso8601,
      config: config
    )
  end

end
