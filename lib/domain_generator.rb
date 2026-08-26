class DomainGenerator

  DOMAIN_SUGGESTION_KEYWORDS = ["","helpdesk","servicedesk","-helpdesk","-servicedesk"]
  HELPDESK_BASE_DOMAIN = AppConfig['base_domain'][Rails.env]

  include ActiveModel::Validations
  require 'freemail'
  attr_accessor :email , :company_name, :account_domain

  validates_presence_of :email, :company_name
  validate :email_validity
  validate :account_domain_validity, if: -> { account_domain.present? && AccountSignup::SignupHelper.local_signup_enabled? }
  DOMAIN_REGEX = /[^a-zA-Z0-9\-_]/

  def initialize(params)
    self.email = Mail::Address.new(params[:user_email])
    self.company_name = params[:account_name].try(:gsub, DOMAIN_REGEX, "").dasherize.slice(0..25).downcase rescue nil
    self.account_domain = params[:account_domain]
  end

  def email_domain_name
    email_domain_name = (Freemail.free?(email_address) || Freemail.disposable?(email_address)) ? nil : email.domain.split('.').first 
  end

  def email_name
    email_name ||= (email.display_name.try(:downcase) || email.local)
  end

  def account_domain_validity
    errors.add(:base, message: 'domain is not available') unless self.class.valid_domain?("#{account_domain.downcase}.#{HELPDESK_BASE_DOMAIN}")
  end

  def self.run_domain_validations(account)
    Account.validators_on(:domain).each do |validator|
      validator.validate_each(account, :domain, account.domain)
      return false if account.errors[:domain].present?
    end
    return false if account.full_domain.split('.').count > 3
    return true
  end

  def self.valid_domain?(full_domain)
    sample_account = Account.new
    sample_account.full_domain = full_domain
    valid = unique_domain?(full_domain) && run_domain_validations(sample_account)
    return non_global_pod_domain_verification?(full_domain) if valid && non_global_and_not_local_signup_enabled?
    valid
  end

  def self.valid_domain_for_change_url?(full_domain)
    valid = unique_domain?(full_domain, true)
    return non_global_pod_domain_verification?(full_domain) if valid && non_global_and_not_local_signup_enabled?
    valid
  end

  def self.unique_domain?(full_domain, change_url = false)
    return DomainMapping.new(domain: full_domain).valid? unless AccountSignup::SignupHelper.local_signup_enabled?
    !DomainMapping.dm_exists_in_redis?(full_domain) && create_and_verify_cloudflare_entry(full_domain, change_url)
  end

  def self.create_and_verify_cloudflare_entry(full_domain, change_url = false)
    # cloudflare entry is not required for freshservice.com domains
    return true unless full_domain.include?(".#{HELPDESK_BASE_DOMAIN}")

    begin
      # create cloudflare entry
      PodDnsUpdate.new.safe_send(:create_cloudflare_record, full_domain)
      RequestStore.store[:clouflare_record_created] = true
      return true
    rescue PodDnsUpdate::CloudflareError => ex
      # for change_url, for any cf record error, return false
      return false if change_url
      # for any other error, return true
      return true unless ex.response.parsed_response["errors"]&.any? { |error| error["code"] == 81053 }
      # for signup, if the record already exists, return false
      Rails.logger.info "Record already exists for domain: #{full_domain}"
      false
    end
  end

  def self.valid_custom_domain?(domain)
    valid = unique_domain?(domain)
    return non_global_pod_domain_verification?(domain) if valid && non_global_and_not_local_signup_enabled?
    valid
  end

  # Validates portal URL uniqueness across Portal table and domain sources
  # Similar to valid_domain? but for portal URLs
  # @param portal_url [String] The portal URL to validate
  # @param exclude_portal_id [Integer, nil] Portal ID to exclude from Portal table check (for updates)
  # @return [Boolean] true if portal URL is unique and available, false otherwise
  def self.valid_portal_url?(portal_url, exclude_portal_id: nil)
    return false if portal_url.blank?

    # Check Portal table uniqueness
    portal_exists = if exclude_portal_id
                      Portal.where(portal_url: portal_url).where.not(id: exclude_portal_id).exists?
                    else
                      Portal.where(portal_url: portal_url).exists?
    end
    return false if portal_exists
    # Check domain uniqueness (DomainMapping, Redis, Cloudflare, etc.)
    # Similar to how valid_domain? uses unique_domain?
    valid = unique_domain?(portal_url)
    return non_global_pod_domain_verification?(portal_url) if valid && non_global_and_not_local_signup_enabled?
    valid
  end

  def self.non_global_pod_domain_verification?(domain)
    domain_record = {
      domain_name: domain,
      target_method: :fetch_pod_info
    }
    global_pod_response = Fdadmin::ApiCalls.connect_main_pod(domain_record)
    global_pod_response["account_id"]["domain"].nil?
  end

  def subdomain
    @subdomain ||= (account_domain.presence || domain).gsub(".#{HELPDESK_BASE_DOMAIN}", "")
  end

  def domain
    if Fdadmin::ApiCalls.non_global_pods? && !AccountSignup::SignupHelper.local_signup_enabled?
      domain_params = {
                      company_name: company_name,
                      email_domain_name: email_domain_name,
                      email_name: email_name,
                      target_method: :generate_helpdesk_url
                     }
      domain = Fdadmin::ApiCalls.connect_main_pod(domain_params)["account_id"]["domain"]
      domain = Fdadmin::ApiCalls.connect_main_pod(domain_params.merge(random: random_digits))["account_id"]["domain"] if domain.blank?
    else
      domain = self.class.generate_helpdesk_url(company_name, email_domain_name, email_name)[:domain]
      domain = self.class.generate_helpdesk_url(company_name, email_domain_name, email_name, random_digits)[:domain] if domain.blank?
    end
    domain
  end

  def self.generate_helpdesk_url(company_name, email_domain_name, email_name, random = '')
    suggestions = [company_name, email_domain_name, email_name].reject(&:blank?)
      suggestions.each do |sugg|
        DOMAIN_SUGGESTION_KEYWORDS.each do |keyword|
          domain_name = "#{sugg}#{keyword}#{random}.#{HELPDESK_BASE_DOMAIN}"
          return {domain: domain_name} if valid_domain?(domain_name)
        end
      end
    return {}
  end

  def self.non_global_and_not_local_signup_enabled?
    Fdadmin::ApiCalls.non_global_pods? && !AccountSignup::SignupHelper.local_signup_enabled?
  end

  def random_digits
    SecureRandom.random_number.to_s[2..4]
  end

 def email_address
    email.address
 end 

  def email_validity
    unless email_address.match(AccountConstants::EMAIL_VALIDATOR)
      self.errors.add(:email, I18n.t("activerecord.errors.messages.email_invalid"))
    end
  end

end