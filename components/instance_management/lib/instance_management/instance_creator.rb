# frozen_string_literal: true
module InstanceManagement
  class InstanceCreator
    include Subscription::Currencies::Constants
    include FreshdeskCore::Model

    def create_clone_account(prod_account, user, clone_instance, sign_up_data = nil)
      Account.reset_current_account
      User.reset_current

      sign_up_data = sign_up_data || build_signup_data(prod_account, user, clone_instance)
      domain_name = "#{sign_up_data[:prod_domain]}-#{sign_up_data[:clone_instance_name].parameterize('-').downcase}"
      suggested_domain = validate_and_suggest_domain(domain_name)
      signup_params = signup_params(sign_up_data, suggested_domain.dup)
      prod_account_params = prod_account_params(sign_up_data)
      @new_account = nil
      Rails.logger.info("InstanceCreator:: before signup - #{ActiveRecord::Base.current_shard_selection.shard}")
      Sharding.select_latest_shard do
        Rails.logger.info("InstanceCreator:: inside signup - #{ActiveRecord::Base.current_shard_selection.shard}")
        signup = Signup.new(signup_params)
        if prod_account.present?
          signup.source_account_id = prod_account.id
          Rails.logger.info("InstanceCreator:: inside signup itam_powered_from_device42 - #{prod_account.itam_powered_from_device42?}")
          signup.temp_features = ['itam_powered_from_device42'] if prod_account.itam_powered_from_device42?
        end
        signup.account.cloned_account = true # since its protected attribute assigning it here
        signup.account.detached_clone_account = true if sign_up_data[:detached_clone]
        signup.account.detached_clone_account = true if sign_up_data[:cross_pod]
        signup.account.multi_ws_source_account = !prod_account_params[:single_workspace_mode]
        signup.instance_variable_set(:@time_zone, prod_account_params[:time_zone])
        signup.save!
        ::WorkflowService::RegisterSandboxAccountService.new({account_id: signup.account.id }).perform({}) if (prod_account&.er_waas_sdk_onboarding? || sign_up_data[:detached_clone]) && signup.account
        @new_account = signup.account
      end
      @new_account
    ensure
      Rails.logger.info("InstanceCreator:: outside signup - #{ActiveRecord::Base.current_shard_selection.shard}")
      prod_account&.make_current
      user&.make_current
      ActsAsTenant.current_tenant = Account.current if Account.current.present?
    end

    def build_signup_data(prod_account, user, clone_instance)
      {
        prod_domain: prod_account.domain,
        prod_name: prod_account.name,
        prod_language: prod_account.language,
        prod_time_zone: prod_account.time_zone,
        org_domain: prod_account.organisation&.domain,
        cloned_instance_id: clone_instance.id,
        clone_instance_name: clone_instance.name,
        user_name: user.name,
        user_email: user.email,
        user_api_name: user.api_name,
        single_workspace_mode: prod_account.account_additional_settings_from_cache.additional_settings[:single_workspace_mode],
        detached_clone: clone_instance.additional_data&.dig('detached_clone'),
        cross_pod: clone_instance.additional_data&.dig('cross_pod')
      }
    end

    private

    def signup_params(sign_up_data, domain_name)
      {
        user_email: sign_up_data[:user_email],
        user_name: sign_up_data[:user_name],
        user_api_name: sign_up_data[:user_api_name],
        account_name: "#{sign_up_data[:prod_name]}(#{sign_up_data[:clone_instance_name]})",
        account_domain: domain_name,
        locale: sign_up_data[:prod_language],
        time_zone: sign_up_data[:prod_time_zone],
        org_domain: sign_up_data[:org_domain], # rspec accounts are v1 accounts hence adding it for safe handling
        cloned_instance_id: sign_up_data[:cloned_instance_id]
      }
    end

    def prod_account_params(sign_up_data)
      {
        single_workspace_mode: sign_up_data[:single_workspace_mode],
        time_zone: sign_up_data[:prod_time_zone]
      }
    end

    def validate_and_suggest_domain(domain_name)
      domain_name = domain_name[0..48].gsub(/-$/, '')
      new_domain = "#{domain_name}.#{AppConfig[:base_domain][Rails.env]}"
      return domain_name if DomainGenerator.valid_domain?(new_domain)
      suggested_domain = DomainGenerator.generate_helpdesk_url(domain_name, nil, SecureRandom.random_number.to_s[2..4])[:domain]
      suggested_domain.split('.')[0] if suggested_domain.present?
    end
  end
end
