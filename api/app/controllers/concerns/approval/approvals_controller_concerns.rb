# frozen_string_literal: true

module Approval
  module ApprovalsControllerConcerns
    extend ActiveSupport::Concern
    included do
      before_action :load_parent, only: [:create, :update, :index, :cancel]
      before_action :validate_approvable, :validate_params, only: [:create, :update, :cancel]
      skip_before_action :build_object, :load_object
    end

    def load_parent
      @item = fetch_parent_object
      log_and_render_404 and return unless @item

      return if bypass_permission?
      render_request_error :access_denied, 403 unless can_access_parent?
    end

    def validate_approvable
      return if @item.is_a?(Helpdesk::PostIncidentReport) # Skip validation for PIR's as PIR doesn't have completed/deleted columns
      approvable_validation = Itil::ApprovableValidation.new(@item)
      render_custom_errors(approvable_validation, true) and return unless approvable_validation.valid?
    end

    private

    def bypass_permission?
      false
    end
  end
end
