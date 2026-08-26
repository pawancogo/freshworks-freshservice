# frozen_string_literal: true
module InstanceManagement
  module Helper
    module DomainOrgMappingConcern
      extend ActiveSupport::Concern

      private

      def change_domain(sb_account_id, existing_domain, old_domain, old_full_domain)
        status = false
        Rails.logger.info('Changing Domain....')
        Sharding.select_shard_of(sb_account_id) do
          Account.fetch_by_id(sb_account_id).make_current
          Account.reset_current_account
          response = ServiceObjects::Account::ChangeUrl.new(existing_domain, old_domain).perform
          Rails.logger.info("Domain change Done...... #{response[0]}")
          status = validate_and_clear_domain_cache(sb_account_id, old_full_domain, existing_domain) if response[0]
        end
        status
      end

      def validate_and_clear_domain_cache(sb_account_id, old_full_domain, existing_domain)
        Rails.logger.info('Validating domain change')
        domain_map = DomainMapping.find_by(account_id: sb_account_id)
        return false unless domain_map&.domain == old_full_domain

        MemcacheKeys.delete_from_cache existing_domain
        MemcacheKeys.delete_from_cache old_full_domain
        Rails.logger.info('Validating old domain success..')
        true
      rescue => e
        Rails.logger.error("change_domain error: #{e.message.inspect}")
        false
      end

      def create_org_mapping(prod_account_id, existing_domain, old_full_domain, user_email)
        status = false
        Sharding.select_shard_of(prod_account_id) do
          Account.fetch_by_id(prod_account_id).make_current
          begin
            prod_org = Account.current.organisation
            Rails.logger.info("prod_account_id org:; #{prod_org.inspect}")
            Rails.logger.info('Restoring org mapping')
            status = restore_org_mapping_in_transaction(prod_org, old_full_domain, user_email, prod_account_id)
            Rails.logger.info('Org mapping restore done.....')
          rescue => e
            Rails.logger.error("create_org_mapping error: #{e.message.inspect}")
          end
        end
        status
      end

      def restore_org_mapping_in_transaction(prod_org, old_full_domain, user_email, prod_account_id)
        Sharding.admin_select_shard_of(old_full_domain) do
          ActiveRecord::Base.transaction do
            account = Account.find_by(full_domain: old_full_domain)
            account.make_current
            setup_account_organisation(account, prod_org, user_email)
            update_or_create_org_account(account, prod_org)
            clear_organisation_cache(prod_account_id, account.id)
            Rails.logger.info("Validate org mapping :: #{prod_org.org_accounts.inspect}")
            true
          end
        end
      end

      def setup_account_organisation(account, prod_org, user_email)
        Rails.logger.info("sb_account_id org:; #{account.org_domain}")
        account.org_domain = prod_org.domain
        user = Account.current.users.find_by(email: user_email)
        account.set_freshid_v2_signup_params(user, nil) if user
        user.make_current if user
        account.organisation = prod_org
        account.save
        Rails.logger.info("sb_account_id org:; #{account.organisation.inspect}")
      end

      def update_or_create_org_account(account, prod_org)
        if account.organisation
          org_account = account.organisation.org_accounts.find_by(account_id: account.id)
          Rails.logger.info("Sandbox org account:: #{org_account.inspect}")
          org_account.update(org_id: prod_org.id) if org_account
        else
          prod_org.org_accounts.create!(account_id: account.id)
        end
      end

      def clear_organisation_cache(prod_account_id, account_id)
        [prod_account_id, account_id].each do |id|
          key = MemcacheKeys.key(:organisation_by_account_id, id)
          MemcacheKeys.delete_from_cache key
          instance_variable_set('@cache_org_data', nil)
        end
      end
    end
  end
end
