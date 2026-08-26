# frozen_string_literal: true

module ServiceObjects
  module Entity
    module WorkspaceEntities
      class Unlink
        def self.call(entity:, workspace_id:)
          new(entity: entity, workspace_id: workspace_id).call
        end

        def initialize(entity:, workspace_id:)
          @entity = entity
          @workspace_id = workspace_id
          @account = ::Account.current
        end

        def call
          return false unless entity
          return true if workspace_id.blank?

          ::Entity::WorkspaceEntity
            .where(account_id: account.id, entity_id: entity.display_id, workspace_id: workspace_id.to_i)
            .delete_all
          true
        end

        private

        attr_reader :entity, :workspace_id, :account
      end
    end
  end
end
