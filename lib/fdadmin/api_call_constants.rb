module Fdadmin::ApiCallConstants
	HTTP_METHOD_TO_CLASS_MAPPING = {
  :get => Net::HTTP::Get,
  :post => Net::HTTP::Post,
  :put => Net::HTTP::Put,
  :delete => Net::HTTP::Delete,
  :patch => Net::HTTP::Patch
	}

	HTTP_METHOD_TO_SYMBOL_MAPPING = {
    "get" => :get,
    "post" => :post
  }

	EXCLUDE_DIGEST_PARAMS = { marketplace_v2: %w[digest email uuid domain], marketplace: %w[digest], freshdesk: %w[digest], default: %w[digest] }.freeze

	AUTHORIZATION_HEAD_FAILED_MESSAGE = 'Authorization head failed'.freeze

    KAIROS_RECURRING_METHODS = [:destroy_feature_data, :multi_account_msp_digest,
        :purge_spam_and_deleted_tickets, :purge_old_helpdesk_activities, :webhook_jobs_trigger, :initiate_explore_plan_sync,
        :purge_deleted_pcr, :clear_central_backup_queue, :archive_data_by_timezone, :load_archive_data_to_redshift,
        :load_regenerated_to_redshift, :run_redshift_table_vaccum, :asset_expiry_notification, :perform_schedule_by_timezone,
        :purge_suspended_accounts, :update_contract_status, :destroy_cmdb_data, :fetch_yammer_posts, :google_contact_sync,
        :fetch_chrome_devices, :find_announcements, :upcoming_helpdesk_scheduled_tasks, :dangling_helpdesk_scheduled_tasks,
        :saas_sqs_poller, :cmdb_applications_sync, :clear_saas_addon_trial, :update_app_users_and_installations_usage, :saas_users_cleanup,
        :check_freshrelease_notifications, :cloud_discovery_sqs_poller, :poll_sqs_dead_set_queue, :msteams_oauth_v2_authorize_notification, :api_v1_deprecation_admin_notification, :api_v1_blocking_notification, :remove_forget_user_slow_queue,
        :cloud_sync_sqs_poller, :rotate_d42_certificates, :purge_deleted_workflows, :freddy_copilot_license_usage_email, :dst_schedule_seed_spring, :dst_schedule_seed_fall
    ]
end
