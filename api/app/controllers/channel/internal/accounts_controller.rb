# frozen_string_literal: true

module Channel
  module Internal
    class AccountsController < ChannelController
      include Channel::Internal::InternalServicesConcern
      skip_before_action :load_object, only: [:details, :show, :features]
      skip_before_action :redirect_to_workspace_selection, only: [:features]
      before_action :validate_include_params, only: :details
      def details
        @response_data = { account:
          { helpdesk_name: current_account.main_portal_from_cache.name,
            domain: current_account.full_domain,
            account_id: current_account.id,
            account_status: current_account.subscription_from_cache.state
          }
        }
        # :nocov:
        @response_data[:account][:system_user_id] = current_account.system_user_from_cache&.id if params[:include].present? && params[:include].include?('system_user_id')
        # :nocov:

        render '/response'
      end

      def features
        render_view(AccountBlueprint, current_account, 200, { view: :account_features_list })
      end

      def show
        response_data = {
          account: {
            name: current_account.main_portal_from_cache.name,
            full_domain: current_account.full_domain,
            id: current_account.id,
            status: current_account.subscription_from_cache.state,
            plan_name: current_account.subscription_from_cache.subscription_plan.name,
            time_zone: current_account.time_zone
          }
        }
        response_data[:account][:erm_ftrs] = current_account.get_journey_erm_flags if params[:include].present? && params[:include].include?('journey_erm')
        render_data(response_data)
      end

      private

      def validate_include_params
        return if params[:include].blank?
        validator = Validations::IncludeValidations.new(params)
        unless validator.valid?
          render_errors(validator.errors, validator.error_options.merge({ code: 400 }))
        else
          params[:include] = validator.include_array
        end
      end
    end
  end
end
