# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren
class Portal::LoginConfig < ApplicationRecord
  include Users::PortalAccessHandler
  self.table_name = 'portal_login_configs'

  LOGIN_TYPES = {
    all: 1,
    specific: 2
  }.freeze

  ENQUEUE_DELAY = 5.minutes

  LOGIN_TYPE_INVERSE_MAP = LOGIN_TYPES.invert.freeze

  FRESHID_TYPE_MAP = LOGIN_TYPES.keys.index_with { |k| (k == :all) ? 'ALL_ACCOUNT' : k.to_s.upcase }.with_indifferent_access.freeze
  DEFAULT_LOGIN_TYPE = LOGIN_TYPE_INVERSE_MAP[1].freeze

  enum login_type: LOGIN_TYPES, _prefix: true

  belongs_to_account
  belongs_to :portal, inverse_of: :login_config

  validate :specific_users_feature_check, if: :login_type_specific?
  after_commit_for_account :update_user_portal_mappings, on: %i[create update], mode: :itsm, if: -> { Account.current&.multiple_portals_itsm_enabled? }
  after_commit_for_account :delete_user_portal_mappings, on: %i[destroy], mode: :itsm, if: :should_delete_user_portal_mappings?
  private

  def specific_users_feature_check
    return if Account.current&.features_included?(:multiple_portals_itsm)

    errors.add(:login_type, I18n.t('errors.admin.products.portal.specific_users_not_allowed'))
  end

  def should_delete_user_portal_mappings?
    Account.current&.multiple_portals_itsm_enabled? && login_type_specific?
  end

  def update_user_portal_mappings
    operation = transaction_include_any_action?([:create]) ? :create : :update

    # enqueue only if:
    # - create + login_type is specific
    # - update + login_type/login_configs changed
    unless should_enqueue_user_portal_mapping_worker?(operation)
      Rails.logger.info("UserMappingsUpdateWorker not enqueued for portal_id: #{portal_id} operation: #{operation}")
      return
    end

    add_main_portal_playgod_admin_mappings_inline
    persist_login_type_switched_from_all

    unless acquire_user_portal_mappings_enqueue_lock
      Rails.logger.info("UserMappingsUpdateWorker lock not acquired for portal_id: #{portal_id} operation: #{operation}")
      return
    end

    SidekiqWorker.enqueue_in(
      ENQUEUE_DELAY.to_i,
      Portal::UserMappingsUpdateWorker,
      {
        portal_id: portal_id,
        method: if operation == :create
                  Portal::UserMappingsUpdateWorker::ACTIONS[:create]
                elsif login_type_all?
                  Portal::UserMappingsUpdateWorker::ACTIONS[:remove]
                else
                  Portal::UserMappingsUpdateWorker::ACTIONS[:reconcile]
                end,
        login_config_updated_at: updated_at.to_i,
        current_user_id: User.current&.id
      }
    )
  rescue StandardError
    BaseRedis.remove_key(user_portal_mappings_enqueue_lock_key)
    raise
  end

  def delete_user_portal_mappings
    SidekiqWorker.enqueue(
      Portal::UserMappingsUpdateWorker,
      {
        portal_id: portal_id,
        method: Portal::UserMappingsUpdateWorker::ACTIONS[:remove],
        current_user_id: User.current&.id
      }
    )
  end

  def should_enqueue_user_portal_mapping_worker?(operation)
    if operation == :create
      login_type_specific?
    else
      previous_changes.key?('login_type') || previous_changes.key?('login_configs')
    end
  end

  def persist_login_type_switched_from_all
    return unless saved_change_to_login_type?(from: :all, to: :specific)

    BaseRedis.set_key_with_expiry(
      login_type_switched_from_all_redis_key(account_id: account_id, portal_id: portal_id),
      24.hours.to_i,
      updated_at.to_i.to_s
    )
  end

  def add_main_portal_playgod_admin_mappings_inline
    return unless login_type_specific?
    return unless portal&.main_portal?
    account.admin_task_agents.visible.includes(:user_portal_mapping).find_each(batch_size: 100) do |user|
      user.sync_portal_mappings_with_freshid([user.portal_sync_info(portal)])
      add_portal_to_user_mapping(
        user: user,
        user_portal_mapping: user.user_portal_mapping,
        portal_id: portal_id,
        version: updated_at.to_i,
        sync_to_dependent_services: false
      )
      user.push_to_central_v2
    end
  end

  def acquire_user_portal_mappings_enqueue_lock
    BaseRedis.set_key_with_expiry(
      user_portal_mappings_enqueue_lock_key,
      ENQUEUE_DELAY.to_i,
      updated_at.to_i,
      true
    )
  end

  def user_portal_mappings_enqueue_lock_key
    "user_portal_mappings:enqueue:#{account_id}:#{portal_id}"
  end
end
# rubocop:enable Style/ClassAndModuleChildren
