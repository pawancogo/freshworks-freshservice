# frozen_string_literal: true

module AccountMode
  module AccountModeHelper
    private

    def build_msp_to_esm_portal_limit_precheck(allowed:, count:)
      { allowed: allowed, count: count, max: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX }
    end

    def build_esm_to_msp_validation_response(applicable:, portals_to_review: [], solution_categories_to_review: [])
      {
        applicable: applicable,
        valid: portals_to_review.empty? && solution_categories_to_review.empty?,
        portals_to_review: portals_to_review,
        solution_categories_to_review: solution_categories_to_review
      }
    end

    def render_account_mode_switch_failed(esm:, precheck:, error_message:)
      message = I18n.t(error_message, **precheck)
      if esm
        render json: { **precheck.except(:applicable, :allowed, :count, :max), errors: [{ message: message }] }, status: :unprocessable_entity
      else
        flash[:error] = message
        redirect_to account_url
      end
    end
  end
end
