# frozen_string_literal: true

module Cmdb
  class AssetAssignmentHistory < ApplicationRecord
    self.table_name = 'asset_assignment_histories'
    self.primary_key = :id

    belongs_to_account

    validates :account_id, :assigned_by_source_id, :asset_id, :user_id, presence: true
    validates :unassigned_by_source_id, presence: true, if: -> { assigned_till.present? }
    validates :assigned_by, presence: true, if: -> { assigned_by_source_id == Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID }
    validates :unassigned_by, presence: true, if: -> { unassigned_by_source_id == Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID }

    belongs_to :config_item, class_name: 'Cmdb::ConfigItem', foreign_key: :asset_id
    belongs_to :assigned_by_user, class_name: 'User', foreign_key: :assigned_by
    belongs_to :unassigned_by_user, class_name: 'User', foreign_key: :unassigned_by
    belongs_to :assigned_by_source, class_name: 'Cmdb::ConfigItemSource', primary_key: :choice_id
    belongs_to :unassigned_by_source, class_name: 'Cmdb::ConfigItemSource', primary_key: :choice_id
    belongs_to :user, class_name: 'User'

    def user_avatar_url
      user&.avatar_url_with_expiry
    end

    def asset_display_id
      config_item&.display_id
    end

    def user_name
      user&.name
    end

    def assigned_by_name
      assigned_by_user&.name
    end

    def unassigned_by_name
      unassigned_by_user&.name
    end

    def assigned_by_source_name
      assigned_by_source&.value
    end

    def unassigned_by_source_name
      unassigned_by_source&.value
    end

    def asset_name
      config_item&.name
    end

    def managed_by_id
      config_item&.agent_id
    end

    def managed_by_name
      config_item&.agent_name
    end
  end
end
