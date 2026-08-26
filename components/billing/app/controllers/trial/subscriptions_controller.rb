# frozen_string_literal: true
module Trial
  class SubscriptionsController < ApiApplicationController
    include Trial::Helper::SubscriptionsHelper
    skip_before_action :validate_params, :load_object, :build_object
    before_action :validate_feature, except: [:dismiss_banner, :contact_support]
    before_action :validate_params, :construct_params, :delegator_validation, only: [:create, :cancel]

    def create
      response = Trial::Service::SubscriptionsService.call(params: params[cname], action: :create)
      if response[:status] == :ok
        head :no_content
      else
        head :internal_server_error
      end
    end

    def cancel
      response = Trial::Service::SubscriptionsService.call(params: params[cname], action: action)
      if response[:status] == :ok
        head :no_content
      else
        head :internal_server_error
      end
    end

    def remove_feature
      if current_account.features_included?(params[cname][:feature_name].to_sym)
        feature = current_account.features.safe_send(params[cname][:feature_name])
        if feature.destroy
          @response_data = { status: 'Feature removed' }
        else
          @response_data = { status: 'Unable to remove feature' }
        end
      end
      render '/response', status: :ok
    end

    def dismiss_banner
      return unless Trial::Constants::SUBSCRIPTION_BANNER.include?(params[cname][:banner_name])
      BaseRedis.sadd(Redis::RedisKeys::DISMISS_SUBSCRIPTION_TRIALS_BANNER % { account_id: current_account.id }, params[cname][:banner_name])
      render '/response', status: :ok
    end

    def contact_support
      args = {addon_id: Trial::Constants::BUSINESS_AGENT, email_action: Trial::AddonEmailConstants::CONTACT_SUPPORT.to_sym}
      Trial::AddonMailer.send_with_sidekiq(:send_notification, args, Trial::AddonEmailConstants::ACTION_HANDLERS[Trial::Constants::BUSINESS_AGENT][:contact_support])
      @response_data = { success: true }
      render '/response', status: :ok
    end

    private

    def validate_params
      params[cname] = params[cname].permit(addons: Trial::Constants::ADDONS_SUPPORTED_PARAMS)
      subscription_validation = Trial::AddonsValidation.new(params[cname])
      render_custom_errors(subscription_validation, true) unless subscription_validation.valid?(action)
    end

    # o/p: {"id": "business_agents", "quantity": 10, "subscription_addon_id": 36}
    def construct_params
      params[cname][:addons].each do |addon|
        addon[:subscription_addon_id] = addons_entity(addon[:id])&.id
      end
    end

    def delegator_validation
      subscription_delegator = Trial::AddonsDelegator.new(params[cname])
      render_custom_errors(subscription_delegator, true) unless subscription_delegator.valid?(action)
    end

    def validate_feature
      render_base_error(:trial_feature_not_supported, :forbidden) unless Account.current.business_agent_addon_trial_feature_enabled?
    end
  end
end
