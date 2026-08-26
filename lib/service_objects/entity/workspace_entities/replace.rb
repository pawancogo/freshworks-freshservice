# frozen_string_literal: true

module ServiceObjects
  module Entity
    module WorkspaceEntities
      class Replace
        def self.call(entity:, workspace_ids:)
          new(entity: entity, workspace_ids: workspace_ids).call
        end

        def initialize(entity:, workspace_ids:)
          @entity = entity
          @workspace_ids = Array(workspace_ids).compact.map(&:to_i).uniq
          @account = ::Account.current
        end

        def call
          return false unless entity

          existing = ::Entity::WorkspaceEntity
            .where(account_id: account.id, entity_id: entity.display_id)

          existing_ids = existing.pluck(:workspace_id)

          to_add = workspace_ids - existing_ids
          to_remove = existing_ids - workspace_ids

          ::Entity::WorkspaceEntity
            .where(account_id: account.id, entity_id: entity.display_id, workspace_id: to_remove)
            .delete_all if to_remove.any?

          to_add.each do |ws_id|
            ok = ::ServiceObjects::Entity::WorkspaceEntities::Link.call(entity: entity, workspace_id: ws_id)
            return false unless ok
          end

          true
        end

        private

        attr_reader :entity, :workspace_ids, :account
      end
    end
  end
end
