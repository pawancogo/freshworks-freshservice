# frozen_string_literal: true
module AccountSignup
  module FeaturesHelper
    def perform_feature_actions
      populate_features
    end

    def populate_features
      account.msp_website_signup = true if cloud_type_params[:msp]
      account.seed_fs_features
      enable_ma_msp if @ma_msp
      account.features.reload
    end

    def enable_ma_msp
      account.add_feature(:multi_account_msp)
      account.block_org_transfer(account.organisation_domain)
    end
  end
end
