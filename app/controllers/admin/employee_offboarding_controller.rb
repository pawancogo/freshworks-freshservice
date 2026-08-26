# frozen_string_literal: true
module Admin
  class EmployeeOffboardingController < Admin::AdminController
    before_action :require_feature
    def generic_form_builder
      respond_to do |format|
        format.html { render(partial: 'admin/employee_offboarding/generic_form_builder') }
      end
    end

    def require_feature
      return access_denied unless current_account.features_included?(:offboarding)
    end
  end
end
