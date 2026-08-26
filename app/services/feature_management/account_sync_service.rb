# frozen_string_literal: true

module FeatureManagement
  class AccountSyncService < ApplicationService
    def initialize(args)
      # args = { account_id: account.id, action: :create / :destroy / :update }
      @args = args
    end

    def call
      send("#{@args[:action]}_account")
    end

    private

    def create_account
      Api::Account.create(account_id: Account.current.id, collections: fmp_collection_for_new_signups, attributes: construct_fmp_account_attributes)
      seed_flags # new singups flags which are relevant to feature_management
    end

    def update_account
      Api::Account.update(account_id: Account.current.id, attributes: construct_fmp_account_attributes)
    end

    def destroy_account
      # Since this will be invoked as after_commit callback under GlobalSidekiqWorker, we can't use Account.current
      Api::Account.delete(account_id: @args[:account_id])
    end

    def sync_sandbox_account
      # target account will be current account in this case
      sandbox_flags.each do |flag|
        Api::AccountFeatures.override_feature(account_id: Account.current.id, feature_name: flag, enabled: true)
      end
    end

    def seed_flags
      feature_management_flags.each do |flag|
        Api::AccountFeatures.override_feature(account_id: Account.current.id, feature_name: flag, enabled: true)
      end
    end

    # These attributes can be utilized to manipulate features in bulk if required in the Fmp portal
    def construct_fmp_account_attributes
      {
        # subscription_from_cache.plan_name returns capitalized name, which is different from  SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN mapping
        subscription_plan: Account.current.subscription_from_cache.plan_name.downcase,
        subscription_status: Account.current.subscription_from_cache.state
      }
    end

    def fmp_collection_for_new_signups
      # ["temporary_features"] # new signups are always on enterprise by default
    end

    # feature flags having owner as feature_management and have been added in the new signups set.
    def feature_management_flags
      Erm.config.temporary_features.select do |temp_flag, feature_template|
        feature_template['owners'].include?(:feature_management) && Erm.enable_for_new_signups?(temp_flag, Account.current.mode, false)
      end.keys
    end

    def sandbox_flags
      enabled_erm_flags_in_fs = Account.current.account_additional_settings.flags
      Erm.config.temporary_features.select do |temp_flag, feature_template|
        feature_template['owners'].include?(:feature_management) && enabled_erm_flags_in_fs.include?(temp_flag)
      end.keys
    end
  end
end
