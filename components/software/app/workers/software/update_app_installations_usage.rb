# frozen_string_literal: true
class Software::UpdateAppInstallationsUsage < BaseWorker
  sidekiq_options queue: :cmdb_applications_sync

  # TODO:
  # 1. Add condition in account_iterator to select only accounts that has scan_agent.
  # 2. After removing methods from InstallationsUsageDataBitsDiscarder class, here select & iterate only applications to update based on condition present in InstallationsUsageDataBitsDiscarder
  def perform(args)
    Sharding.run_on_all_shards do
      AccountIterator.each(joins: [:subscription, :features], conditions: "(subscriptions.state = 'active' OR subscriptions.state = 'trial') AND features.type = 'CmdbFeature' AND MOD(accounts.id, #{Software::ApplicationConstants::SCHEDULES_PER_DAY_TO_UPDATE_USAGE_DATA}) = #{args[:account_modulo]}") do |account|
        next unless account.cmdb_application_installations.where('usage_data != 0').exists?
        account.cmdb_applications.where(author_type: Cmdb::Application::AUTHOR_TYPE[:asset_discovery]).find_each(batch_size: 500) do |application|
          begin
            Software::InstallationsUsageDataBitsDiscarder.new(application, true).call
          rescue => e
            Rails.logger.info("Updating application installations usage data failed through kairos. Error:#{e.message}, app_id:#{application.id}, account_id:#{account.id} - #{e.backtrace[0..2].join("\n")}")
            NewRelic::Agent.notice_error(e)
          end
        end
      end
    end
  end
end
