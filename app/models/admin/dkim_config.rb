# frozen_string_literal: true

module Admin
  class DkimConfig < ApplicationRecord
    belongs_to_account

    handle_record_not_unique(index: 'index_dkim_configs_on_account_id_and_domain', message: { email_domain: :taken })

    validate :validate_domain_name

    after_commit :remove_dkim_records, on: :destroy

    has_many :email_configs, dependent: :nullify, inverse_of: :dkim_config

    scope :verified_domains, -> { where(status: STATUS['verified']) }

    STATUS = {
      'disabled' => 0,
      'unverified' => 1,
      'verified' => 2
    }

    def allow_destroy?
      active_email_configs.count == 0 && !status.eql?(STATUS['verified'])
    end

    def remove_dkim_records
      return if status.eql?(STATUS['disabled'])
      GlobalSidekiqWorker.enqueue(DkimConfigRecords, { domain: email_domain, account_id: account_id })
    end

    def verified?
      status.eql?(STATUS['verified'])
    end

    def set_status_and_records(status:, dkim_config:)
      update(status: status ? STATUS['verified'] : STATUS['unverified'], dkim_config: dkim_config)
    end

    def disable!
      update(status: STATUS['disabled'], dkim_config: nil, selector: get_selector)
    end

    private

    def validate_domain_name
      errors.add(:base, :invalid_domain) unless DkimConfigService.valid_dkim_domain?(email_domain)
    end

    def active_email_configs
      account.email_configs.where('reply_email like (?) AND dkim_config_id IS NOT NULL', "%@#{email_domain}")
    end

    def get_selector
      return DkimConfigConstants::DEFAULT_SELECTOR_VALUE if selector.nil?
      value = selector + DkimConfigConstants::SELECTOR_INCREMENT_VALUE
      value if value < DkimConfigConstants::MAX_SELECTOR_LIMIT
    end
  end
end
