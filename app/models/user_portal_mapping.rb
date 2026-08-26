# frozen_string_literal: true
class UserPortalMapping < ApplicationRecord
  self.table_name = 'user_portal_mappings'
  self.primary_key = 'id'
  belongs_to_account
  belongs_to :user, class_name: 'User'

  validates :account_id, presence: true
  validates :user_id, presence: true

  before_update :capture_removed_portal_ids, if: :will_save_change_to_portal_ids?
  before_destroy :capture_removed_portal_ids_on_destroy
  after_commit :reset_user_persistence_token_after_portal_access_removal, on: %i[update destroy]
  after_commit :sync_to_dependent_services

  # Store portal ids as JSON array
  attribute :portal_ids, :json, default: []
  # Map of portal_id => version (epoch)
  attribute :portal_versions, :json, default: {}

  # Returns Portal records for the portal_ids array
  # Usage: user_portal_mapping.portals => ActiveRecord::Relation of Portal
  def portals
    Portal.where(id: portal_ids || [])
  end

  private

  def capture_removed_portal_ids
    old_portal_ids, new_portal_ids = portal_ids_change_to_be_saved
    @removed_portal_ids = Array(old_portal_ids).map(&:to_i) - Array(new_portal_ids).map(&:to_i)
  end

  def capture_removed_portal_ids_on_destroy
    @removed_portal_ids = Array(portal_ids).map(&:to_i)
  end

  def reset_user_persistence_token_after_portal_access_removal
    removed_portal_ids = Array(@removed_portal_ids).uniq
    return if removed_portal_ids.empty?

    specific_access_removed = Portal::LoginConfig.where(
      portal_id: removed_portal_ids,
      login_type: Portal::LoginConfig.login_types[:specific]
    ).exists?
    return unless specific_access_removed

    user&.reset_persistence_token!
  ensure
    @removed_portal_ids = nil
  end

  def sync_to_dependent_services
    Rails.logger.info("sync_to_dependent_services called for user #{user&.id}")
    user&.sync_portal_mappings_with_search_service
  end
end
