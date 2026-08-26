# frozen_string_literal: true
module AccountSignup
  module SubscriptionHelper
    include AccountSignup::FeaturesHelper

    def perform_subscription_actions
      set_cloud_type_and_plan
      populate_skipped_fixtures
      perform_feature_actions
    end

    private

    def set_cloud_type_and_plan
      subscription.plan = SubscriptionPlan.from_cache.find { |p| p.id == plan_id }
      assign_cloud_type_and_save
    end

    def assign_cloud_type_and_save
      subscription.cloud_type = cloud_type_params
      subscription.save! # push_to_ubx is done in subscription after_commit callback
    end

    def populate_skipped_fixtures # todo: change in bharath's seeding PR.
      skipped_fix_filter = ::Signup::SKIPPED_FIXTURES_ESM_SIGNUP.select do |f|
        f =~ /#{cloud_type_params.dig(:name).downcase}/
      end
      SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, skipped_fix_filter) if skipped_fix_filter.any? # no need to seed if no filter
    end

    def plan_id
      esm_cloud_type? ? SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro] : SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
    end
  end
end
