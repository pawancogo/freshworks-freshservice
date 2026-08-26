# frozen_string_literal: true
module Problem
  class ChangesController < Problem::ApplicationController
    include Itil::LinkModulesConcern

    private

    def scoper
      @parent.itil_changes
    end

    def load_objects
      filter_list? ? load_changes : @items = load_associated_entities
      super(@items)
    end

    def load_changes
      @items = current_account.itil_changes.permissible(api_current_user).latest.exclude(@parent.changes_mapping.pluck(:primary_item_id)).includes(:itil_module_status, :custom_field)
    end

    def load_associated_entities(conditions: {})
      @items = scoper.exclude_archived_ws.where(conditions).includes([:itil_module_status, :custom_field, :requester])
    end

    def delegator_class
      Problem::ChangeDelegator
    end

    def blueprint
      ::Change::ChangeBlueprint
    end
  end
end
