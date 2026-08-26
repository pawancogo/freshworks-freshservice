class Account
  module Validations
   extend ActiveSupport::Concern

  included do
  	validates_associated :account_configuration, :on => :create
  	validates_format_of :domain, :with => /\A((?=.*?[a-z])(?!.*--)[a-z\d]+[a-z\d-]*[a-z\d]+)\Z/
    validates_exclusion_of :domain, in: Proc.new { ::Account.reserved_domains } , message: Proc.new { I18n.t('domain_not_available_msg', domain_name: '%{value}') }
    validate :domain_in_reserved_domain_regex?
    validates_length_of :name, :in => 3..100, :too_long => I18n.t('long_company_name_error'), :too_short => I18n.t('short_company_name_error')
    validate :valid_domain?
    validate :valid_plan?, :valid_payment_info?, :valid_subscription?, on: :create
    validates_uniqueness_of :google_domain ,:allow_blank => true, :allow_nil => true
    validates_numericality_of :ticket_display_id, less_than: 100000000000, message: 'value must be less than twelve digits'
    validates_inclusion_of :session_timeout,
                           in: ::Admin::SecurityHelper::MINIMUM_SESSION_TIMEOUT..::Admin::SecurityHelper::MAXIMUM_SESSION_TIMEOUT,
                           on: :update, allow_nil: :true
  end

  protected

    def valid_domain?
      conditions = new_record? ? ['full_domain = ?', self.full_domain] : ['full_domain = ? and id <> ?', self.full_domain, self.id]
      self.errors.add(:base, message: 'domain is not available') if self.full_domain.blank? || self.full_domain.split('.').count > 3 || self.class.where(conditions).count() > 0
    end

    def valid_payment_info?
      if needs_payment_info?
        unless @creditcard && @creditcard.valid?
          errors.add(:base,"Invalid payment information")
        end
        
        unless @address && @address.valid?
          errors.add(:base,"Invalid address")
        end
      end
    end
    
    def valid_plan?
      errors.add(:base,"Invalid plan selected.") unless @plan
    end
    
    def valid_subscription?
      return if errors.any? # Don't bother with a subscription if there are errors already
      build_subscription(plan: @plan, next_renewal_at: @plan_start, creditcard: @creditcard, address: @address)
      if !subscription.valid?
        errors.add(:base,"Error with payment: #{subscription.errors.full_messages.to_sentence}")
        return false
      end
    end

    def domain_in_reserved_domain_regex?
      errors.add(:base, message: I18n.t('domain_not_available_msg', domain_name: full_domain)) if ::Account.reserved_domains_regex.any? { |regex| domain.match?(Regexp.new("^#{regex}$")) } # regex should match the exact whole account sub-domain
    end
  end
end