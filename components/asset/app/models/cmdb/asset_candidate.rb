# frozen_string_literal: true

class Cmdb::AssetCandidate < ApplicationRecord
  # Update delete calls to destory_all when introducing callbacks
  self.primary_key = :id

  belongs_to :config_item
  belongs_to_account
  belongs_to :workspace, primary_key: 'display_id', class_name: 'Workspace'

  enum source_type: { alert_integrations: 1 }

  xss_sanitize only: [:discovered_asset_name]

  validates :source_id, :discovered_asset_name, presence: true
  validates :source_type, inclusion: { in: source_types }

  validate :services_ci, on: [:create, :update], if: :asset_id_changed?

  handle_record_not_unique(index: 'index_asset_candidate_on_account_id_source_id_asset_name', message: { discovered_asset_name: :taken })

  scope :unmapped, -> { where(asset_id: nil) }

  scope :deleted, -> { where(deleted: true) }

  scope :active, -> { where(deleted: false) }

  scope :permissible , lambda { |user|
      query = Asset::PermissibleQuery::AssetCandidates.build(user, :asset, CommonConstants::VIEW_PRIVILEGE_MAPPING[:asset])
      where(query)
  }

  private

  def services_ci
    return if Account.current.config_items.services.active.find_by(id: asset_id).present?
    errors.add(:asset_id, 'ci_not_service_type')
  end
end
