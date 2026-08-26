# frozen_string_literal: true
module Asset
  module CloudDiscovery
    class SoftwareInstallationUpdateWorker < BaseWorker
      sidekiq_options queue: :probe

      def perform(args)
        begin
          Current::MigrationQueue.enable_migration_queue!
          RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::PROBE_AUTHOR]
          cloud_asset = Cmdb::ConfigItem.find_by(id: args[:cloud_asset_id])
          Asset::CloudDiscovery::SoftwareInstallationUpdater.call(cloud_asset, args[:provider_type])
        rescue => err
          Rails.logger.error("Error occurred in updating software details for cloud_asset #{args[:cloud_asset_id]} of account_id:#{Account.current.id} : #{err} - #{err.backtrace[0..3].join("\n")}")
          raise err
        end
      end
    end
  end
end
