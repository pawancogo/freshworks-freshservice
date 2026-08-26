# frozen_string_literal: true

module Entity
  class WorkspaceEntity < ApplicationRecord
    self.table_name = 'workspace_entities'
    self.primary_key = :id

    belongs_to_account

    validates :workspace_id, uniqueness: { scope: %i[account_id entity_id] }

    handle_record_not_unique(
      index: 'index_workspace_entities_on_account_workspace_entity',
      message: { workspace_id: :already_associated }
    )

    belongs_to :entity,
               class_name: 'Entity::Entity',
               primary_key: :display_id,
               inverse_of: :workspace_entities

    belongs_to :workspace,
               class_name: '::Workspace',
               primary_key: :display_id,
               inverse_of: false
  end
end
