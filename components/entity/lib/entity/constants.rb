# frozen_string_literal: true

module Entity
  module Constants
    GLOBAL_ENTITY_DISPLAY_ID = 1
    PRIMARY_ENTITY_DISPLAY_ID = 2
    MULTI_ENTITY_LENGTH = 2
    ENTITY_LOGO_EXPIRY = 7.days.to_i
    DEFAULT_LOGO_ID = 2
    ENTITY_LOGO = [:entity_logo].freeze
    ENTITY_LOGO_HASH = [{ entity_logo: {} }].freeze
    STATUSES = {
      draft: 0,
      active: 1,
      deactivated: 2,
      deleted: 3
    }.freeze
    INDEX_FIELDS = %w[status].freeze

    # Create/update payload `status` on the private entities API (draft and active only).
    API_ALLOWED_ENTITY_STATUSES = %w[draft active].freeze
    TABLE_UI_COLUMNS = [
      { name: :name, key: :name, label: 'Entity', position: 1, selected: true, column: 'name', default: true },
      { name: :status, key: :status, label: 'Status', position: 2, selected: true, column: 'status', default: true },
      { name: :workspace_ids, key: :workspace_ids, label: 'Mapped workspaces', position: 3, selected: true, column: 'workspace_ids', default: true }
    ].freeze
  end
end
