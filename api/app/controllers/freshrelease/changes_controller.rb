# frozen_string_literal: true

module Freshrelease
  class ChangesController < AssociationsController
    private

    def scoper
      permissible_changes.visible
    end

    def fs_integratable_type
      INTEGRATABLE_TYPE_MAP['Change']
    end

    def edit_access?(item)
      User.current.privilege?(:edit_changes, item)
    end
  end
end
