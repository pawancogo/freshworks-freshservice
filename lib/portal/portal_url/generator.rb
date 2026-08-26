# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
module Portal::PortalUrl
  class Generator
    MAX_ATTEMPTS = 3

    def initialize(portal)
      @portal = portal
      @sanitized_name = portal.portal_name.gsub(/[^a-zA-Z0-9\-_]/, '').dasherize.slice(0, 25).downcase
      @account = Account.current
    end

    def call
      return if @sanitized_name.blank?
      generate_portal_url
    end

    private

    def generate_portal_url
      (1..MAX_ATTEMPTS + 1).each do |attempt|
        random_suffix = (attempt == 1) ? nil : random_digits
        portal_url = build_portal_url(random_suffix)
        if DomainGenerator.valid_portal_url?(portal_url)
          Rails.logger.info("Auto-generated portal_url: #{portal_url} for account: #{@account.full_domain} ID: #{@account.id} (attempt #{attempt})")
          return portal_url
        end
      end
      Rails.logger.error("Failed to generate valid portal_url after #{MAX_ATTEMPTS + 1} attempts for account: #{@account.full_domain}, sanitized_name: #{@sanitized_name}, account_subdomain: #{@account.domain}")
      nil
    end

    def build_portal_url(random_suffix = nil)
      base_domain = AppConfig['base_domain'][Rails.env]
      if random_suffix
        "#{@sanitized_name}-#{random_suffix}-#{@account.domain}.#{base_domain}"
      else
        "#{@sanitized_name}-#{@account.domain}.#{base_domain}"
      end
    end

    def random_digits
      SecureRandom.random_number.to_s[2..4]
    end
  end
end
