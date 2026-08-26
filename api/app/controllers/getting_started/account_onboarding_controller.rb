# frozen_string_literal: true
module GettingStarted
  class AccountOnboardingController < ApiApplicationController
    include GettingStarted::AccountOnboardingHelper
    include GettingStarted::OnboardingHelper
    include GettingStarted::AccountOnboardingConcern

    skip_before_action :load_object, :build_object
    before_action :ensure_trial_account, :feature_enabled?
    before_action :validate_params, only: [:save_progress]
    before_action :calendly_request_demo?, only: [:calendly_invite_url]
    after_action :save_onboarding_progress, only: [:change_helpdesk_url], if: -> { can_save_progress? }

    def meta
      @response_data = fetch_all_steps
      render '/response', status: :ok
    end

    def save_progress
      config_data = progress_config.deep_merge!(params[cname])
      Config.nuo_progress = config_data
      @response_data = {success: 'true'}
      render '/response', status: :ok
    end

    def change_helpdesk_url
      res = rebrand_helpdesk
      res, msg, new_url = change_to_new_url if res && validate_url_change?
      new_url = Account.current.full_domain if new_url.blank?
      msg = msg || 'success' if res
      @response_data = {status: res, msg: msg, url: new_url}
      render '/response', status: :ok
    end

    def get_progress
      steps = group_steps_by_completion_status(steps_hash: fetch_all_steps.except(:more_recommendations)) # Excluding more recommendations as we are not displaying the progress at FE.
      completed_steps_count = steps[:completed_steps].size
      total_steps = completed_steps_count + steps[:incomplete_steps].size
      progress_percentage = (total_steps > 0) ? (completed_steps_count * 100 / total_steps) : 100

      @response_data = { progress_percentage: progress_percentage }
      render '/response', status: :ok
    end

    def calendly_invite_url
      cache_key = "demo_scheduling_endpoints:#{Account.current.id}"
      cached_data = BaseRedis.get_key(cache_key)
      if cached_data.present?
        @response_data = JSON.parse(cached_data)
      else
        response = Interstellar::Integration.new.fetch_customer_info
        @response_data = {event_details: response&.dig('demo_scheduling_endpoints') || [] }
        # Set TTL based on response: 15 minutes if empty (Max(Rapid AE assignment(5), Open AE Assignment(15 min))), 24 hours(Endpoints refresh interval is once per day)
        ttl = @response_data[:event_details].blank? ? 15.minutes.to_i : 24.hours.to_i
        BaseRedis.set_key_and_expiry(cache_key, @response_data.to_json, ttl)
      end
      render '/response', status: :ok
    end

    private

    def accessible_permit_keys
      [onboarding: {}, recommended_features: {}, more_recommendations: {}]
    end

    def allowed_permit_action?
      [:save_progress].include?(action_name.to_sym)
    end

    def validate_params
      validation = AccountOnboardingValidation.new(params[cname])
      render_errors(validation.errors, validation.error_options) unless validation.valid?
    end

    def ensure_trial_account
      render_base_error('Account is not in trial mode', 400) unless Account.current.subscription_from_cache.trial?
    end

    def feature_enabled?
      render_base_error('Personalized Onboarding not enabled', :forbidden) unless Account.current.personalized_onboarding?
    end

    def calendly_request_demo?
      render_base_error('Calendly Request demo not enabled', :forbidden) unless Account.current.grow_calendly_req_demo?
    end
  end
end
