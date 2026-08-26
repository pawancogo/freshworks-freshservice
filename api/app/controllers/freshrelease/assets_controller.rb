# frozen_string_literal: true

module Freshrelease
  class AssetsController < AssociationsController
    private

    def scoper
      current_account.config_items.permissible(current_user).visible
    end

    def fs_integratable_type
      'Asset'
    end

    def edit_access?(item)
      User.current.privilege?(:manage_ci, item)
    end
  end
end
