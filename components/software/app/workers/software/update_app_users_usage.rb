# frozen_string_literal: true
class Software::UpdateAppUsersUsage < BaseWorker
  sidekiq_options queue: :cmdb_applications_sync

  # TODO: After removing methods from UsersUsageDataBitsDiscarder class, here select & iterate only applications to update based on condition present in UsersUsageDataBitsDiscarder
  def perform(args)
    Sharding.run_on_all_shards do
      AccountIterator.each(joins: [:subscription, :features], conditions: "(subscriptions.state = 'active' OR subscriptions.state = 'trial') AND (features.type = 'SaasAppManagementFeature' OR features.type = 'SaasAppManagementTrialFeature') AND MOD(accounts.id, #{Software::ApplicationConstants::SCHEDULES_PER_DAY_TO_UPDATE_USAGE_DATA}) = #{args[:account_modulo]}") do |account|
        next unless account.cmdb_application_users.where('usage_data != 0').exists?
        account.cmdb_applications.find_each(batch_size: 500) do |application|
          begin
            Software::UsersUsageDataBitsDiscarder.new(application, nil, true).call
          rescue => e
            Rails.logger.info("Updating application users usage data failed through kairos. Error:#{e.message}, app_id:#{application.id}, account_id:#{account.id} - #{e.backtrace[0..2].join("\n")}")
            NewRelic::Agent.notice_error(e)
          end
        end
      end
    end
  end
end
