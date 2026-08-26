# frozen_string_literal: true

module Change
  module ChangeApprovalControllerConcern
    extend ActiveSupport::Concern

    def fetch_parent_object
      current_account.itil_changes.find_by(display_id: params[:change_id])
    end

    def can_access_parent?
      @item && view_change_permission?
    end

    def view_change_permission?
      api_current_user && api_current_user.has_change_permission?(@item)
    end
  end
end
