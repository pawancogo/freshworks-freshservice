# frozen_string_literal: true

module Users
  module Permissions
    class VersionManager
      class << self
        # Increments the account permission version after successful FID write
        # Should be called only when FID returns 200 status
        def increment_version_for_account(account_id)
          return if account_id.nil?
          key = Redis::RedisKeys::ACCOUNT_PERMISSION_ENTITIES_CACHE_VERSION % { account_id: account_id }
          current_version = get_version_for_account(account_id)
          new_version = BaseRedis.incr_key(key)

          Rails.logger.info "[PermissionVersion] INITIAL VERSION INCREMENT - account #{account_id} moving from 0 to #{new_version}" if current_version == 0 && new_version.to_i > 0
          Rails.logger.info "[PermissionVersion] Incremented version for account #{account_id} to #{new_version}"
          new_version
        end

        # Gets the current account permission version
        def get_version_for_account(account_id)
          return 0 if account_id.nil?
          key = Redis::RedisKeys::ACCOUNT_PERMISSION_ENTITIES_CACHE_VERSION % { account_id: account_id }
          BaseRedis.get_key(key).to_i
        end

        # Updates the account permission version to a specific value
        # Used when syncing with PlatformAuthZ version
        def update_version_for_account(account_id, new_version)
          return if account_id.nil? || new_version.nil? || new_version.to_i < 0
          key = Redis::RedisKeys::ACCOUNT_PERMISSION_ENTITIES_CACHE_VERSION % { account_id: account_id }
          current_version = get_version_for_account(account_id)

          # Allow updating to version 0 (initial state) or higher versions
          return unless new_version.to_i != current_version

          Rails.logger.info "[PermissionVersion] INITIAL VERSION SET - account #{account_id} moving from 0 to #{new_version}" if current_version == 0 && new_version.to_i > 0

          BaseRedis.set_key(key, new_version)
          Rails.logger.info "[PermissionVersion] Updated version for account #{account_id} from #{current_version} to #{new_version}"
        end

        # Wrapper method to call after FID operations
        # Increments version only if response is successful (status 200 or status: true)
        # and account has er_rbac_platform_integration enabled
        # @param fid_response [Object] FreshID response object
        # @param account [Account, nil] Optional account object. If not provided, uses Account.current
        def increment_if_successful(fid_response, account = nil)
          account ||= ::Account.current

          unless account
            Rails.logger.info '[PermissionVersion] Skipping version increment - account is nil'
            return
          end

          return unless should_increment?(account, fid_response)

          increment_version_for_account(account.id)
        end

        private

        def should_increment?(account, response)
          unless account.er_rbac_platform_integration?
            Rails.logger.debug "[PermissionVersion] Skipping version increment - er_rbac_platform_integration is not enabled for account #{account.id}"
            return false
          end

          response.present?
        end
      end
    end
  end
end
