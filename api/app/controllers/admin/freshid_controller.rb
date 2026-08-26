# frozen_string_literal: true

module Admin
  class FreshidController < ApiApplicationController
    include ::Freshid::ControllerMethods

    rescue_from HTTParty::ResponseError, with: :service_unavailable

    skip_before_action :load_object
    before_action :validate_url_params, only: %i[authentications]

    # GET /api/_/admin/freshid/authentications
    def authentications
      auth_response = get_authentications_from_org(params[:entrypoint_id])
      render_data({authentications: Admin::Freshid::LoginPolicyFetchService.call(auth_response: auth_response)})
    end

    # GET /api/_/admin/freshid/org-admins
    def org_admins
      render_view(UserBlueprint, current_account.get_org_admin_users, :ok, view: :summary, root: :org_admins)
    end

    private

    def validate_url_params
      params_validation = Admin::Freshid::LoginPolicyParamValidation.new(params, nil, true)
      render_errors(params_validation.errors, params_validation.error_options) unless params_validation.valid?
    end

    def service_unavailable
      render_request_error(:service_unavailable, 503)
    end
  end
end
