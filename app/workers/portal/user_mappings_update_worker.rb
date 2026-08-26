# frozen_string_literal: true

class Portal::UserMappingsUpdateWorker < BaseWorker
  include Users::PortalAccessHandler

  ACTIONS = {
    create: :create_mappings,
    reconcile: :reconcile_user_portal_mappings,
    remove: :remove_mappings
  }.freeze

  sidekiq_options queue: :portal_users, retry: 6, backtrace: 10
  # queue name to be updated

  #  consider initial login_type and criteria.
  #  also consider updates(all->specific, specific->all, specific->specific) made in between while processing.
  # can we enqueue another job from this worker immediately.
  # But we should have a lock while processing for portal.
  # can we skip if user was updated before batch was processed but after update of portal

  class LockNotAcquiredError < StandardError; end
  class StaleLoginConfigError < StandardError
    attr_reader :latest_login_config

    def initialize(latest_login_config:)
      @latest_login_config = latest_login_config
      super('stale login config')
    end
  end

  def perform(args)
    set_args_context(args)
    lock_key = acquire_lock!(portal_id: @portal_id, account_id: Account.current&.id)
    @portal = Portal.find_by(id: @portal_id)
    @login_config = Portal::LoginConfig.find_by(portal_id: @portal_id)
    raise_if_stale_login_config!
    process_users
    send_mapping_success_email
  rescue StaleLoginConfigError => e
    re_enque_job_with_updated_info(login_config: e.latest_login_config)
  ensure
    release_lock(lock_key) if @lock_acquired
  end

  private

  BATCH_SIZE = 500
  SYNC_BATCH_COUNT = 5

  def set_args_context(args)
    Rails.logger.info("[Portal::UserMappingsUpdateWorker] received params: #{args.inspect}")
    @portal_id = args[:portal_id]
    @user_portal_mapping_action = args[:method]&.to_sym
    @enqueued_login_config_updated_at = args[:login_config_updated_at]
    @current_user_id = args[:current_user_id]
    @access_changed_from_login_type_all = access_changed_from_all?
  end

  def acquire_lock!(portal_id:, account_id:)
    lock_key = lock_key_for(account_id: account_id, portal_id: portal_id)
    @lock_acquired = acquire_lock(lock_key)
    raise LockNotAcquiredError, "account_id=#{account_id} portal_id=#{portal_id}" unless @lock_acquired
    lock_key
  end

  def raise_if_stale_login_config!
    login_config = Portal::LoginConfig.find_by(portal_id: @portal_id)
    stale_login_config = @enqueued_login_config_updated_at.to_i != login_config&.updated_at.to_i

    raise StaleLoginConfigError.new(latest_login_config: login_config) if stale_login_config
  end

  def access_changed_from_all?
    return false unless @user_portal_mapping_action == ACTIONS[:reconcile]

    BaseRedis.get_key(login_type_switched_from_all_redis_key(account_id: Account.current&.id, portal_id: @portal_id)).present?
  end

  def compute_user_portal_mapping_action(login_config:)
    return ACTIONS[:remove] if login_config.nil? || login_config.login_type_all?

    ACTIONS[:reconcile]
  end

  def re_enque_job_with_updated_info(login_config:)

    updated_method = compute_user_portal_mapping_action(login_config: login_config)
    Rails.logger.info(
      'UserMappingsUpdateWorker stale login config job re-enqueue: ' \
      "portal_id=#{@portal_id} method=#{updated_method} " \
      "enqueued_login_config_updated_at=#{@enqueued_login_config_updated_at} " \
      "current_login_config_updated_at=#{login_config&.updated_at.to_i}"
    )

    SidekiqWorker.enqueue(
      Portal::UserMappingsUpdateWorker,
      {
        portal_id: @portal_id,
        method: updated_method,
        login_config_updated_at: login_config&.updated_at.to_i,
        current_user_id: @current_user_id
      }
    )
  end

  def send_mapping_success_email
    return if @current_user_id.blank?
    admin = Account.current.users.find_by(id: @current_user_id)
    return unless admin.active? && admin.email.present?
    UserNotifier.send_with_sidekiq(:portal_user_mapping_success, Account.current, admin, @portal)
  rescue StandardError => e
    Rails.logger.error(
      '[Portal::UserMappingsUpdateWorker] Failed to send mapping success email ' \
      "portal_id=#{@portal_id} admin_id=#{@current_user_id}: #{e.message}"
    )
  end

  def process_users
    scope = users_scope_for_action(
      action: @user_portal_mapping_action,
      portal_id: @portal_id
    )

    checkpoint_key = process_checkpoint_key
    last_processed_id = last_processed_user_id(checkpoint_key: checkpoint_key)
    users_scope = scope.preload(:user_portal_mapping)
    users_scope = users_scope.where('users.id > ?', last_processed_id.to_i) if last_processed_id.present?

    add_entries = []
    remove_entries = []
    staged_db_updates = []
    batch_count = 0

    users_scope.find_in_batches(batch_size: BATCH_SIZE) do |users|
      raise_if_stale_login_config!

      users.each do |user|
        user_portal_mapping = user.user_portal_mapping
        version = user_portal_version(user: user)
        case @user_portal_mapping_action
        when ACTIONS[:create]
          portal_accessible = portal_accessible_for?(user: user, login_config: @login_config, portal: @portal)
          next unless portal_accessible
          next if portal_mapped?(user_portal_mapping: user_portal_mapping, portal_id: @portal_id)

          add_entries << freshid_user_entry(user: user, version: version)
          staged_db_updates << stage_update(action: :add, user: user, user_portal_mapping: user_portal_mapping, version: version)
        when ACTIONS[:reconcile]
          portal_accessible = portal_accessible_for?(user: user, login_config: @login_config, portal: @portal)
          if portal_accessible
            if portal_mapped?(user_portal_mapping: user_portal_mapping, portal_id: @portal_id)
              if @access_changed_from_login_type_all
                portal_version = user_portal_mapping.portal_versions&.dig(@portal_id.to_s) || user_portal_version(user: user)
                add_entries << freshid_user_entry(user: user, version: portal_version)
                # run_add_callbacks(user: user) #add callback if needed
              end
              next
            end

            add_entries << freshid_user_entry(user: user, version: version)
            staged_db_updates << stage_update(action: :add, user: user, user_portal_mapping: user_portal_mapping, version: version)
          else
            unless portal_mapped?(user_portal_mapping: user_portal_mapping, portal_id: @portal_id)
              run_remove_callbacks(user: user) if @access_changed_from_login_type_all
              next
            end

            remove_entries << freshid_user_entry(user: user, version: version)
            staged_db_updates << stage_update(action: :remove, user: user, user_portal_mapping: user_portal_mapping)
          end
        when ACTIONS[:remove]
          next unless portal_mapped?(user_portal_mapping: user_portal_mapping, portal_id: @portal_id)

          staged_db_updates << stage_update(action: :remove, user: user, user_portal_mapping: user_portal_mapping)
        end
      end

      batch_count += 1
      total_entries = staged_db_updates.count
      should_sync = total_entries >= BATCH_SIZE || add_entries.count >= BATCH_SIZE || remove_entries.count >= BATCH_SIZE || batch_count % SYNC_BATCH_COUNT == 0
      if should_sync
        sync_updates(add_entries: add_entries, remove_entries: remove_entries, staged_db_updates: staged_db_updates)
        batch_count = 0
      end
    end

    sync_updates(add_entries: add_entries, remove_entries: remove_entries, staged_db_updates: staged_db_updates)
    return unless @access_changed_from_login_type_all && @user_portal_mapping_action == ACTIONS[:reconcile]

    clear_login_type_switched_from_all_key(login_config: @login_config, portal_id: @portal_id)
  end

  def last_processed_user_id(checkpoint_key:)
    value = BaseRedis.get_key(checkpoint_key)
    value.present? ? value.to_i : nil
  end

  def update_last_processed_user_id(checkpoint_key:, user_id:)
    BaseRedis.set_key_and_expiry(checkpoint_key, user_id)
  end

  def process_checkpoint_key
    account_id = @login_config&.account_id || Account.current&.id
    portal_id = @portal_id || @login_config&.portal_id
    config_version = @enqueued_login_config_updated_at.presence || @login_config&.updated_at.to_i
    "user_portal_mapper:#{account_id}:#{portal_id}:#{config_version}"
  end

  def users_scope_for_action(action:, portal_id:)
    users_scope = User.visible
    return users_scope unless action == ACTIONS[:remove]

    users_scope.joins(:user_portal_mapping)
               .where('CAST(? AS UNSIGNED) MEMBER OF (user_portal_mappings.portal_ids)', portal_id.to_i)
  end

  def lock_key_for(account_id:, portal_id:)
    "portal_user_mapper:#{account_id}:#{portal_id}"
  end

  def acquire_lock(key)
    BaseRedis.set_key_with_expiry(key, 15.minutes.to_i, Time.current.to_i, true)
  end

  def release_lock(key)
    BaseRedis.remove_key(key)
  end

  def portal_accessible_for?(user:, login_config:, portal:)
    return false if portal.blank? || login_config.blank?

    Users::PortalMapper.portal_accessible_for?(
      user: user,
      login_config: login_config,
      portal: portal
    )
  end

  def portal_mapped?(user_portal_mapping:, portal_id:)
    portal_ids = Array(user_portal_mapping&.portal_ids).map(&:to_i)
    portal_ids.include?(portal_id.to_i)
  end

  def user_portal_version(user:)
    user_updated_at = user.updated_at.to_i
    login_config_updated_at = @login_config&.updated_at.to_i
    (login_config_updated_at > user_updated_at) ? login_config_updated_at : user_updated_at
  end

  def portal_version_from_mapping(user_portal_mapping:, portal_id:)
    versions = user_portal_mapping&.portal_versions
    return Time.current.to_i unless versions.is_a?(Hash)
    value = versions[portal_id.to_s]
    value.present? ? value.to_i : Time.current.to_i
  end

  def freshid_user_entry(user:, version:)
    UserPortalMappings::FreshidSyncService.freshid_user_entry(
      action: @user_portal_mapping_action,
      user: user,
      version: version
    )
  end

  def sync_updates(add_entries:, remove_entries:, staged_db_updates:)
    sync_with_freshid(add_entries: add_entries, remove_entries: remove_entries)
    write_staged_changes(staged_db_updates)
    last_synced_user_id = staged_db_updates.last&.dig(:user)&.id.to_i
    update_last_processed_user_id(checkpoint_key: process_checkpoint_key, user_id: last_synced_user_id) if last_synced_user_id > 0
    add_entries.clear
    remove_entries.clear
    staged_db_updates.clear
  end

  def sync_with_freshid(add_entries:, remove_entries:)
    return if add_entries.blank? && remove_entries.blank?
    # skip user removal from freshid in case of all login type?
    UserPortalMappings::FreshidSyncService.call(
      portal: @portal,
      action: @user_portal_mapping_action,
      add_entries: add_entries,
      remove_entries: remove_entries
    )
    # error handling to be added
  end

  def stage_update(action:, user:, user_portal_mapping:, version: nil)
    {
      action: action,
      user: user,
      user_portal_mapping: user_portal_mapping,
      version: version
    }
  end

  def write_staged_changes(db_updates)
    Array(db_updates).each do |update|
      user = update[:user]
      case update[:action]
      when :add
        add_portal_to_user_mapping(
          user: user,
          user_portal_mapping: update[:user_portal_mapping],
          portal_id: @portal_id,
          version: update[:version]
        )
      when :remove
        remove_portal_from_user_mapping(
          user: user,
          user_portal_mapping: update[:user_portal_mapping],
          portal_id: @portal_id)
      end
    end
  end
end
