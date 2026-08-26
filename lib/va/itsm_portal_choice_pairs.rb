# frozen_string_literal: true

module Va
  # ITSM portal id/name pairs for workspace-scoped UIs. Same scoping rules as business-rules
  # portal choices; business rules serialize with +.to_h.stringify_keys+, workflow automators use
  # the raw +pluck_pairs+ array for the dropdown template.
  module ItsmPortalChoicePairs
    def self.pluck_pairs
      if ::Account.current.multiple_portals_itsm_enabled? && !::Workspace.current.global_workspace?
        ::Account.current.portals.where(id: ::Workspace.current.portal_ids_with_global_mapping).pluck(:id, :name)
      else
        ::Account.current.portals.pluck(:id, :name)
      end
    end
  end
end
