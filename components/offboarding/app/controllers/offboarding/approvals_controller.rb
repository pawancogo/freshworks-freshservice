# frozen_string_literal: true
module Offboarding
  class ApprovalsController < Offboarding::ApplicationController
    include Constants
    skip_before_action :load_object, :build_object
    before_action { |c| c.requires_feature :offboarding }
    before_action :filter_params, only: [:update]

    def show
      json_response({ approvals: scoper.form_data[:approvals] })
    end

    def update
      begin
        scoper.form_data[:approvals] = ParamsHelper.mark_unsafe(params: params[cname])
        response, status = scoper.update_columns(form_data: scoper.form_data) ? 
        [{approvals: scoper.form_data[:approvals]}, :ok] : [{error: "Failed to update approvals"}, :unprocessable_entity]
        json_response(response, status)
      rescue Exception
        render_request_error(:opertion_failure, 500)
      end
    end

    private

    def scoper
      current_account.employee_offboarding_form
    end
    def filter_params
      params_to_permit = [fields: [:reporting_manager, :department]]
      params_to_permit << :auto_approve if params[:auto_approve].nil?
      params_to_permit << {auto_approve:[:reporting_manager, :department]} unless params[:auto_approve].nil?
      params[cname] = params[cname].permit(params_to_permit)
      params[cname].require(:fields).permit(:reporting_manager, :department)
    end

    def json_response(response, response_code = :ok)
      @json_response = response.to_json
      render '/json_response', status: response_code
    end
  end
end
