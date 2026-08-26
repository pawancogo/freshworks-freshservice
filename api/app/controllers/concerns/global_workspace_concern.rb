# frozen_string_literal: true
module GlobalWorkspaceConcern
  extend ActiveSupport::Concern

  included do
    validate :global_workspace_check, on: :create

    private

    def workspace_id_to_validate
      raise NotImplementedError
    end

    def global_workspace_check
      errors.add(:workspace_id, message: :invalid_workspace) if workspace_id_to_validate == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    end
  end
end
