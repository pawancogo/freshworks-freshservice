# frozen_string_literal: true

module ServiceObjects
  module Entity
    module WorkspaceEntities
      class Link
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

          begin
            ::Entity::WorkspaceEntity.create!(
              account_id: account.id,
              entity_id: entity.display_id,
              workspace_id: workspace_id.to_i
            )
            true
          rescue ActiveRecord::RecordNotUnique
            # Keep the error on the entity object so controller can render it.
            entity.errors.add(:workspace_ids, :already_associated)
            false
          rescue ActiveRecord::RecordInvalid => e
            e.record.errors.each { |attr, msg| entity.errors.add(attr, msg) }
            false
          end
        end

        private

        attr_reader :entity, :workspace_id, :account
      end
    end
  end
end
