# frozen_string_literal: true
module InstanceManagement
  module Helper
    module FreshidRestorationConcern
      extend ActiveSupport::Concern

      private

      def enable_freshid_org_creation(account)
        Rails.logger.info('creating freshid account ...')
        enable_org_creation(account, account.organisation_domain)
        Rails.logger.info('freshid account creation done...')
      end

      def update_freshid_account_and_mappings(account, existing_domain, old_full_domain, user, sb_account_id)
        update_existing_freshid_account(existing_domain, old_full_domain, account.organisation_domain)
        freshid_account = Freshid::V2::Models::Account.find_by_domain(old_full_domain, account.organisation_domain)
        return false unless freshid_account

        Rails.logger.info('Updated in switcher....')
        update_account_freshid_mappings(account, freshid_account, user, sb_account_id)
        true
      end

      def update_existing_freshid_account(existing_domain, old_full_domain, org_domain)
        protocol = 'https'
        path = '/support/login'
        v2_params = { domain: old_full_domain, url: "#{protocol}://#{old_full_domain}#{path}" }
        freshid_account = Freshid::V2::Models::Account.find_by_domain(existing_domain, org_domain)
        freshid_account&.update(v2_params, org_domain)
      end

      def update_account_freshid_mappings(account, freshid_account, user, sb_account_id)
        account.update(freshid_account_id: freshid_account.id)
        update_org_account_freshid_id(sb_account_id, freshid_account.id)
        update_freshid_user_mapping(user, account) if user
        update_user_mapping(account)
        clear_cache(account.id, account.full_domain)
      end

      def update_org_account_freshid_id(sb_account_id, freshid_account_id)
        org_account = OrgAccount.find_by(account_id: sb_account_id)
        org_account.update(freshid_account_id: freshid_account_id) if org_account
      end

      def update_freshid_user_mapping(user, account)
        Freshid::V2::Models::User.new(id: user.freshid_uuid).update(
          {},
          account.organisation_domain,
          false,
          { account_identifier: account.freshid_account_id.to_s, show_in_omnibar: true }
        )
      end

      def enable_org_creation(account, new_org_domain)
        account_creator = create_freshid_account(account, new_org_domain)
        return unless account_creator

        update_account_with_freshid_details(account, account_creator)
      end

      def create_freshid_account(account, new_org_domain)
        account_creator = Freshid::V2::AccountCreator.new
        account_creator.create_in_existing_org(account.freshid_attributes, new_org_domain)
        return account_creator if account_creator.success?

        handle_existing_freshid_account(account_creator, account, new_org_domain)
      end

      def handle_existing_freshid_account(account_creator, account, new_org_domain)
        freshid_account = Freshid::V2::Models::Account.find_by_domain(account.full_domain, new_org_domain)
        return nil if freshid_account.blank?

        organisation_hash = Freshid::V2::Models::Organisation.find_by(domain: new_org_domain)
        account_creator.organisation = Freshid::V2::Models::Organisation.new(organisation_hash)
        account_creator.account = freshid_account
        account_creator
      end

      def update_account_with_freshid_details(account, account_creator)
        account.update(freshid_account_id: account_creator.account.id)
        account.reload
        log_freshid_account_details(account, account_creator)
        account.clear_organisation_from_cache
        account.reload
        Rails.logger.info("New organisation #{account.organisation.inspect}")
      end

      def log_freshid_account_details(account, account_creator)
        Rails.logger.info("New freshid account id #{account_creator.account.id.inspect}")
        Rails.logger.info("Old organisation #{account.organisation&.inspect}")
      end

      def update_user_mapping(account)
        counters = { auth_created: 0, auth_updated: 0, uid_updated: 0 }
        account.all_users.where('deleted=0').find_each(batch_size: 500) do |user|
          next if user.email.blank?

          process_user_mapping(user, account.organisation_domain, counters)
        end
        log_user_mapping_results(counters)
      end

      def process_user_mapping(user, org_domain, counters)
        freshid_user = find_or_create_freshid_user(user, org_domain)
        return if freshid_user.blank?

        update_user_freshid_mappings(user, freshid_user, counters)
      end

      def find_or_create_freshid_user(user, org_domain)
        user_already_mapped = user.send(:user_already_mapped_in_org?)
        if user_already_mapped
          Freshid::V2::Models::User.find_by(email: user.email)
        else
          Freshid::V2::Models::User.create(user.freshid_attributes, org_domain)
        end
      rescue => e
        Rails.logger.info("Error in creating user #{user.email} in freshid: #{e.message}")
        nil
      end

      def update_user_freshid_mappings(user, freshid_user, counters)
        freshid_uid = freshid_user.id
        update_freshid_authorization(user, freshid_uid, counters)
        update_freshid_user_id(user, freshid_uid, counters)
      end

      def update_freshid_authorization(user, freshid_uid, counters)
        auth_entry = user.freshid_authorization
        if auth_entry.blank?
          counters[:auth_created] += 1
          user.create_freshid_authorization(uid: freshid_uid)
        elsif auth_entry.uid != freshid_uid
          counters[:auth_updated] += 1
          auth_entry.update_columns(uid: freshid_uid)
        end
      end

      def update_freshid_user_id(user, freshid_uid, counters)
        return if user.freshid_user_id == freshid_uid

        counters[:uid_updated] += 1
        user.update_columns(freshid_user_id: freshid_uid)
      end

      def log_user_mapping_results(counters)
        Rails.logger.info("Auth created count #{counters[:auth_created]}")
        Rails.logger.info("Auth updated count #{counters[:auth_updated]}")
        Rails.logger.info("freshid_uid updated count #{counters[:uid_updated]}")
      end

      def clear_cache(account_id, portal_url)
        key = MemcacheKeys.key(:portal_by_url, portal_url)
        cache_data = MemcacheKeys.get_from_cache(key)
        Rails.logger.info('--- before updating cache --------')
        Rails.logger.info(cache_data.inspect)
        MemcacheKeys.delete_from_cache key
        key = MemcacheKeys.key(:portal_by_url, portal_url)
        cache_data = MemcacheKeys.get_from_cache(key)
        Rails.logger.info('--- after updating cache -------')
        Rails.logger.info(cache_data.inspect)
        key = MemcacheKeys.key(:account_main_portal, account_id)
        MemcacheKeys.delete_from_cache key
      end
    end
  end
end
