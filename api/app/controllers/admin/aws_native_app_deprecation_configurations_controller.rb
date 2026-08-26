# frozen_string_literal: true

module Admin
  class AwsNativeAppDeprecationConfigurationsController < ApiApplicationController
    include SecurityNotification
    CREATE_FIELDS = %w(support_help_needed)

    skip_before_action :build_object, only: :create
    before_action :occasional_agent?, only: :create

    def create
      save_agent_details unless agent_accepted
      head :accepted
    end

    private

    def validate_params
      params[cname].permit(*CREATE_FIELDS)
      validation = Admin::AwsNativeAppDeprecationConfigurationsValidation.new(params)
      render_errors(validation.errors, validation.error_options) unless validation.valid?
    end

    def allowed_to_access?
      return true if current_user.can_manage_ci || current_user.can_delete_ci || current_user.can_view_ci || current_user.is_account_admin? || current_user.is_admin?
    end

    def occasional_agent?
      access_denied if current_user.occasional_agent?
    end

    def save_agent_details
      deprecation_data = acceptance_details
      agent_data = {
        agent_accepted: true,
        id: current_user.id,
        email: current_user.email,
        name: current_user.name,
        agent_agreement_time: Time.now.utc,
        support_help_needed: params['support_help_needed']
      }
      AwsNativeAppDeprecation.remove(current_account.id)
      deprecation_data.merge!(agent_data)
      AwsNativeAppDeprecation.set(current_account.id, deprecation_data)
    end

    def agent_accepted
      acceptance_details['agent_accepted'].present?
    end

    def acceptance_details
      @acceptance_details ||= AwsNativeAppDeprecation.get(current_account.id)
    end
  end
end
