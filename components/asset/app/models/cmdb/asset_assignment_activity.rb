# frozen_string_literal: true
module Cmdb
  class AssetAssignmentActivity < ApplicationRecord
    self.table_name = 'asset_assignment_activities'
    self.primary_key = :id

    belongs_to_account
    belongs_to :config_item, class_name: 'Cmdb::ConfigItem', foreign_key: :asset_id

    validates :account_id, :assignment_activity_id, :asset_id, presence: true
  end
end
