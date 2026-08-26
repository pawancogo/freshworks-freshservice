# frozen_string_literal: true

module Software
  class MarkSaasAppUsersToStale < BaseWorker
    sidekiq_options queue: :saas_users_cleanup

    def perform(args)
      successful_config = Software::SaasDiscoveryConnector.new.saas_transactions({ params: { to: (Time.now.utc).iso8601, from: (Time.now.utc - 2.hours).iso8601 } })
      Rails.logger.info("initiate_saas_users_cleanup | SaaS users cleanup stats: successful_config: #{successful_config}")
      successful_config[:result][:data].each do |config|
        mark_users_to_stale(config[:account_id], config[:config_id], config[:date_created])
      end
    end

    private

    def mark_users_to_stale(account_id, config_ids, date_created)
      Rails.logger.info("config and account id :: #{account_id}  #{config_ids}")
      Sharding.select_shard_of(account_id) do
        begin
          set_current_account(account_id)
          Rails.logger.info("stalensss rule  #{date_created}")
          Account.current.cmdb_applications.where('config_id in (?)', config_ids).each do |application|
            Rails.logger.info("App Id :: #{application}  ")
            list_application_users(application, date_created).each do |user|
              Rails.logger.info("User Id :: #{user}  ")
              update_users_to_stale(user)
            end
            application.update_users_count
          end
        rescue => e
          Rails.logger.error("exception occured while initiate_saas_users_cleanup for account: #{account_id} | Error: #{e.message} at #{e.backtrace}")
        end
      end
    end

    def set_current_account(account_id)
      Account.fetch_by_id(account_id).make_current
      Account.current.system_user_from_cache.make_current
    end
    def list_application_users(application, date_created)
      application.application_users.active.where('cmdb_application_users.updated_at < ?', date_created)
    end
    def update_users_to_stale(user)
      begin
        Rails.logger.info("user to update as stale: #{user[:id]}")
        user.bulk_operation = true
        user.update!(staleness: true)
      rescue => e
        Rails.logger.error("exception occured while updating state for saas_user: #{user[:id]} | Error: #{e.message} at #{e.backtrace}")
      end
    end
  end
end
