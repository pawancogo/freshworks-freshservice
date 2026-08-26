# frozen_string_literal: true
# Used for Ember List View.
module Itil
  module ItilQuickActionHelper
    private

    def set_quick_action_success_response
      "#{@parent_class}::#{@parent_class}Blueprint".constantize.render_as_hash(@item, { view: :table_ui_private, root: cname, include: params[:include] })
    end

    def resolved_statuses
      "Itil::#{cname.camelize}Constants::RESOLVED_STATUSES".constantize
    end

    def quick_update_validation_class
      ::Itil::ItilQuickUpdateValidation
    end

    def quick_update_delegator_class
      ::Itil::ItilQuickUpdateDelegator
    end
  end
end
