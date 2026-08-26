# frozen_string_literal: true

module DataVersion
  module Model
    extend ActiveSupport::Concern

    included do
      after_commit :update_version_timestamp, if: :update_version_timestamp?
    end

    private

    def update_version_timestamp
      DataVersion::Account.set(account_id: account_id, entity: self.class.name)
    end

    def update_version_timestamp?
      true
    end
  end
end
