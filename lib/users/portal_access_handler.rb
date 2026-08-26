# frozen_string_literal: true

module Users
  module PortalAccessHandler
    # Optimistic locking via updated_at to prevent stale overwrites from
    # concurrent inline updates and batch job processing.
    # Uses update_all/delete_all (bypasses AR callbacks). Callers must handle
    # side effects (ex: persistence token reset, dependent service sync).
    # After successful writes, the user's user_portal_mapping association
    # is reloaded from primary so callers always see fresh data.

    MAX_RETRIES = 3

    def add_portal_to_user_mapping(user:, user_portal_mapping:, portal_id:, version: nil, sync_to_dependent_services: true)
      portal_id = portal_id.to_i

      version = (version || user.updated_at).to_i
      MAX_RETRIES.times do
        if user_portal_mapping.nil?
          begin
            user_portal_mapping = create_user_portal_mapping(
              user: user, portal_id: portal_id,
              version: version
            )
            reload_user_mapping(user, user_portal_mapping)
            return
          rescue ActiveRecord::RecordNotUnique
            Rails.logger.info("RecordNotUnique error caught for user #{user.id} in account #{user.account_id} for portal #{portal_id}")
            user_portal_mapping = find_mapping_from_primary(account_id: user.account_id, user_id: user.id)
            next if user_portal_mapping.nil?
          end
        end

        existing_ids = Array(user_portal_mapping.portal_ids).map(&:to_i)
        return if existing_ids.include?(portal_id)

        updated_ids = normalize_ids(existing_ids + [portal_id])
        updated_versions = normalize_versions(user_portal_mapping.portal_versions).merge(portal_id.to_s => version)

        updated = UserPortalMapping
          .where(account_id: user.account_id, user_id: user.id, updated_at: user_portal_mapping.updated_at)
          .update_all(
            portal_ids: updated_ids,
            portal_versions: updated_versions,
            updated_at: Time.current
          )
        if updated > 0
          reload_user_mapping(user)
          run_add_callbacks(user: user) if sync_to_dependent_services
          return
        end
        user_portal_mapping = find_mapping_from_primary(account_id: user.account_id, user_id: user.id)
      end
    end

    def remove_portal_from_user_mapping(user:, user_portal_mapping:, portal_id:, sync_to_dependent_services: true)
      return if user_portal_mapping.blank?

      portal_id = portal_id.to_i
      MAX_RETRIES.times do
        existing_ids = Array(user_portal_mapping.portal_ids).map(&:to_i)
        return unless existing_ids.include?(portal_id)

        updated_ids = normalize_ids(existing_ids - [portal_id])

        if updated_ids.blank?
          deleted = UserPortalMapping
            .where(account_id: user_portal_mapping.account_id, user_id: user_portal_mapping.user_id, updated_at: user_portal_mapping.updated_at)
            .delete_all
          if deleted > 0
            reload_user_mapping(user)
            run_remove_callbacks(user: user) if sync_to_dependent_services
            return
          end
        else
          updated_versions = normalize_versions(user_portal_mapping.portal_versions).tap { |v| v.delete(portal_id.to_s) }
          updated = UserPortalMapping
            .where(account_id: user_portal_mapping.account_id, user_id: user_portal_mapping.user_id, updated_at: user_portal_mapping.updated_at)
            .update_all(
              portal_ids: updated_ids,
              portal_versions: updated_versions,
              updated_at: Time.current
            )
          if updated > 0
            reload_user_mapping(user)
            run_remove_callbacks(user: user) if sync_to_dependent_services
            return
          end
        end

        user_portal_mapping = find_mapping_from_primary(account_id: user_portal_mapping.account_id, user_id: user_portal_mapping.user_id)
        return if user_portal_mapping.nil?
      end
    end

    def login_type_switched_from_all_redis_key(account_id:, portal_id:)
      "user_portal_mappings:login_type_switched_from_all:#{account_id}:#{portal_id}"
    end

    # Clears the login_type_switched_from_all Redis key only if its timestamp <= login_config.updated_at.
    def clear_login_type_switched_from_all_key(login_config:, portal_id:)
      return if login_config.blank?

      key = login_type_switched_from_all_redis_key(account_id: login_config.account_id, portal_id: portal_id)
      login_type_switched_from_all_at = BaseRedis.get_key(key).to_i
      return if login_type_switched_from_all_at > login_config.updated_at.to_i

      BaseRedis.remove_key(key)
    end

    def run_add_callbacks(user:)
      # callbacks for insert case should be added in model callback
      user&.sync_portal_mappings_with_search_service
    end

    def run_remove_callbacks(user:)
      user&.sync_portal_mappings_with_search_service
      user&.reset_persistence_token!
    end

    private

    def create_user_portal_mapping(user:, portal_id:, version:)
      UserPortalMapping.create!(
        account_id: user.account_id,
        user_id: user.id,
        portal_ids: [portal_id],
        portal_versions: { portal_id.to_s => version }
      )
    end

    def find_mapping_from_primary(account_id:, user_id:)
      Sharding.run_on_primary do
        UserPortalMapping.find_by(account_id: account_id, user_id: user_id)
      end
    end

    def reload_user_mapping(user, user_portal_mapping = nil)
      return unless user

      mapping = user_portal_mapping || find_mapping_from_primary(account_id: user.account_id, user_id: user.id)
      user.association(:user_portal_mapping).target = mapping
    end

    def normalize_ids(ids)
      Array(ids).map(&:to_i).uniq
    end

    def normalize_versions(versions)
      Hash(versions || {}).each_with_object({}) do |(key, value), acc|
        acc[key.to_s] = value.to_i
      end
    end
  end
end
