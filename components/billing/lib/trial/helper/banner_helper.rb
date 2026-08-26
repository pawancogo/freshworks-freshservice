# frozen_string_literal: true
module Trial
  module Helper
    module BannerHelper
      include Trial::Helper::SubscriptionsHelper

      def retrieve_banner_content(addon_billing_id)
        addon_record = subscription_trial_addon_entity(addon_billing_id)
        days_left = addon_record&.days_left_till_trial_end
        status = addon_record&.status
        banner_params = construct_params(addon_billing_id, status, days_left)
        addon_banner_content(banner_params, days_left) if banner_params
      end

      private

      def checkout_url
        Account.current.manage_subscription_url
      end

      def addon_banner_content(params, days_left)
        content_tag(:div, content_tag(:div, sanitize(t("user_onboarding.#{params[:key]}", days_left: days_left.to_s + ((days_left != 1) ? ' days' : ' day'), subscription_url: checkout_url)), class: "banner-content ba-trial-modal-toggle ba-#{params[:css_class]}-btn") +
          (params[:close] ? content_tag(:span, nil, class: 'fs-close dismiss-ba-addon-banner') : nil), class: "fs-banner #{params[:type]}")
      end

      def construct_params(id, status, days_left)
        if status == Trial::Constants::TRIAL_STATUSES[:active] # Post Activation Banner
          (days_left > Trial::Constants::EXPIRY_WARNING_LENGTH) ? banner_params(id, :active) : banner_params(id, :to_be_expired)
        elsif Account.current.business_agent_addon_trial_allowed?
          # Preserve the Order of pre-activation Banner, changing it affects the expiry logic
          if Account.current.business_agent_addon_trial_feature_enabled?
            banner_params(id, :pre_active, addon_trial_activation_banner) # Pre Activation Banner
          elsif status == Trial::Constants::TRIAL_STATUSES[:expired]
            banner_params(id, :expired)
          end
        end
      end

      def banner_params(key, status, addon_key = '')
        {key: key + Trial::Constants::BANNER_PARAMS[status][:key] + addon_key, css_class: Trial::Constants::BANNER_PARAMS[status][:css], type: Trial::Constants::BANNER_PARAMS[status][:type] + ba_addon_banner_diff_attr, close: Trial::Constants::BANNER_PARAMS[status][:close]}
      end

      def business_workspaces
        Workspace.fetch_business_workspaces(current_account.workspaces_from_cache)
      end

      def addon_trial_activation_banner
        business_workspaces.present? ? Trial::Constants::BUSINESS_ADDON_BANNER[:business] : Trial::Constants::BUSINESS_ADDON_BANNER[:global]
      end

      def subscription_trial_banner_enabled?(banner_name)
        !BaseRedis.sismember?(Redis::RedisKeys::DISMISS_SUBSCRIPTION_TRIALS_BANNER % { account_id: current_account.id }, banner_name)
      end

      def ba_addon_banner_diff_attr
        Workspace.current.business_workspace? ? Trial::Constants::BUSINESS_ADDON_BANNER[:business] : Trial::Constants::BUSINESS_ADDON_BANNER[:global]
      end
    end
  end
end
