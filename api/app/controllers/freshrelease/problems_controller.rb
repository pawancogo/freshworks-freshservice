# frozen_string_literal: true

module Freshrelease
  class ProblemsController < AssociationsController
    private

    def scoper
      permissible_problems.visible
    end

    def fs_integratable_type
      INTEGRATABLE_TYPE_MAP['Problem']
    end

    def edit_access?(item)
      User.current.privilege?(:edit_problems, item)
    end
  end
end
