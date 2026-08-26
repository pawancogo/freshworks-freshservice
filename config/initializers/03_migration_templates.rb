MigrationTemplates.config = {
	store: $redis_others,
	enqueue: proc { |args|
		unless args[:meta_args] && args[:meta_args][:delay_job]
			GlobalSidekiqWorker.enqueue(RunMigrationTemplate, args)
		else
			args[:meta_args].delete(:delay_job)
			GlobalSidekiqWorker.enqueue_in(15.minutes, RunMigrationTemplate, args)
		end
	},
  migration_user_credentials: proc { |shard_name|
    AwsWrapper::ConfigManager.migration_user_credentials(shard_name)
  }
}

Rails.application.reloader.to_prepare do
MigrationTemplates.extend = [
	"tenants_by_plan"
]
end
