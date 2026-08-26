# frozen_string_literal: true
module InstanceManagement
  class ClonedInstanceCleanupWorker < BaseWorker
    sidekiq_options queue: :im_sandbox, retry: 3, dead: true, failures: :exhausted

    def perform(args)
      Rails.logger.info("Inside ClonedInstanceCleanupWorker args - #{args.inspect} account ID - #{Account.current.id}")
      account = Account.current
      domain_mapping_clearance(account)
      move_to_suspended_state(account)
    end

    private

    def domain_mapping_clearance(account)
      org_domain = account.organisation&.domain
      return if org_domain.blank?

      Rails.logger.info("Account.current.full_domain:: #{Account.current.full_domain.inspect}")
      fid_account = Freshid::V2::Models::Account.new(domain: account.full_domain)
      Rails.logger.info("fid_account:: #{fid_account.inspect}")
      fid_account.destroy(org_domain)

      org_account = account.organisation.org_accounts&.find_by(account_id: account.id)
      org_account&.destroy

      account.clear_organisation_from_cache
    end

    def move_to_suspended_state(account)
      account.subscription.update({ state: Billing::Constants::SUSPENDED })
    end
  end
end
