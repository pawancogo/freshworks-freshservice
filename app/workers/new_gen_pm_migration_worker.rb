# frozen_string_literal: true
# worker to migrate account to new-gen pm account
class NewGenPmMigrationWorker < BaseWorker
  sidekiq_options queue: :fs_fr_project_migration, retry: 0, backtrace: true, failures: :exhausted

  def perform(args)
    account_id = Account.current&.id || args.delete(:acc_id)
    return unless account_id.present?
    migrator, method, params = select_migrator(args)
    params.present? ? migrator.safe_send(method, [account_id], params) : migrator.safe_send(method, [account_id])
  rescue Exception => e
    NewRelic::Agent.notice_error(e, { args: args })
    raise e
  end

  # will send the instance of migrator with the method to call
  def select_migrator(options)
    return  Export::Project::NewGenProjectDataMigrator.new(options[:migration_version]), :perform_post_migration, options if options[:is_post_migration].to_s.to_bool
    return  Export::Project::NewGenProjectDataMigrator.new(options[:migration_version], options[:skip_fs_pm_data_export]), :migrate, nil if options[:migration_with_project_data].to_s.to_bool
  end
end
