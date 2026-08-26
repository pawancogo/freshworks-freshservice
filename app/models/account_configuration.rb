class AccountConfiguration < ApplicationRecord

  include ::UtilityConcerns::CentralService

  AUDIT_LOG_FIELDS = [:contact_info, :billing_emails]
  REQ_AUDIT_LOG_FIELDS = [:first_name, :last_name, :email, :phone]

  self.primary_key = :id

  belongs_to_account
  
  serialize :contact_info, Hash
  serialize :billing_emails, Hash

  validate :ensure_values
  validate :admin_notification_emails, on: :update
  validate :invoice_email_count

  after_update :update_billing, unless: Proc.new { account.is_sandbox? || account.cloned_account? }

  central_publishable central_target: :account, blueprint: AccountBlueprint,on: [:update]


  before_update :remove_subscription_creation_failed_key, if: -> { invoice_email_updated? }

  def contact_info=contact_info
    contact_info.each {|key,value| contact_info[key] = RailsFullSanitizer.sanitize(value)}
    self[:contact_info] = contact_info
  end

  def billing_emails=billing_emails
    billing_emails[:invoice_emails] = Array(billing_emails[:invoice_emails]).map {|email| 
      RailsFullSanitizer.sanitize(email).presence 
    }.compact
    self[:billing_emails] = billing_emails
  end

  def admin_first_name
  	contact_info[:first_name]
  end

	def admin_last_name
  	contact_info[:last_name]
  end

  def admin_email
    contact_info[:email]
  end

  def notification_emails
    resultant_notif_emails = fetch_notification_emails
    return resultant_notif_emails[:list] if resultant_notif_emails[:list].present?
    (resultant_notif_emails[:fallback] & Array(contact_info[:email])).presence || resultant_notif_emails[:fallback]
  end

  def admin_phone
  	contact_info[:phone]
  end

  def invoice_emails
  	billing_emails[:invoice_emails]
  end

  private

    def collect_model_changes
      return if transaction_include_any_action?([:create])
      begin
        change_to_collect = saved_changes
        if (change_to_collect.symbolize_keys.keys & AUDIT_LOG_FIELDS).empty?
          @central_changes = nil
        else
          super()
          # changes contains Hash as the serialized previous value because of the declaration above
          # hence, need to deep_symbolize_keys
          @central_changes.deep_symbolize_keys!
          if @central_changes.has_key?(:contact_info)
            contact_info = @central_changes[:contact_info].first
            updated_contact_info = @central_changes[:contact_info].last
            REQ_AUDIT_LOG_FIELDS.each do |detail|
              old_value = contact_info[detail].blank? ? nil : contact_info[detail].try(:strip)
              new_value = updated_contact_info[detail].blank? ? nil : updated_contact_info[detail].try(:strip)
              if contact_info.has_key?(detail) && old_value != new_value
                @central_changes[detail] = [old_value, new_value]
              end
            end
            @central_changes.except!(:contact_info)
          end
          if @central_changes.has_key?(:billing_emails)
            old_billing_mail = @central_changes[:billing_emails].first[:invoice_emails].first.try(:strip)
            new_billing_mail = @central_changes[:billing_emails].last[:invoice_emails].first.try(:strip)
            if old_billing_mail != new_billing_mail
              @central_changes[:invoice_emails] = [old_billing_mail, new_billing_mail]
            end
            @central_changes.except!(:billing_emails)
          end
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
        @central_changes = nil
      end
      @central_changes = nil if (@central_changes && (@central_changes.keys & REQ_AUDIT_LOG_FIELDS).empty? && !@central_changes.has_key?(:invoice_emails))
      @central_changes
    end

  	def ensure_values
      errors.add(:base, I18n.t("activerecord.errors.messages.blank")) if contact_info[:first_name].blank? or contact_info[:email].blank?
  	end

    def fetch_notification_emails
      account_managers_list = self.account.account_managers.map(&:email)
      notif_emails = (account_managers_list & Array(contact_info[:notification_emails]))
      { list: notif_emails, fallback: account_managers_list }
    end

    def admin_notification_emails
      # This validation WILL NOT STOP account configuration controller update
      # as the error is added to account model and not the account_configuration model
      self.account.errors.add(:base, I18n.t("admin.security.index.not_admin_email")) if fetch_notification_emails[:list].blank?
    end

    def update_billing
      Billing::Service::CustomerService.new.update_customer_details
    end

    def remove_subscription_creation_failed_key
      account.remove_redis_key(:subscription_creation_failed) if account.subscription_creation_failed?
    end

    def invoice_email_updated?
      attribute_changed?(:billing_emails)
    end

    def push_to_central_v2
      return if @central_changes.nil?
      params = self.account.send(:collect_properties_v2)
      params[:central_changes][:model_changes] = @central_changes
      super(params)
    end

    def should_hypertrail_consume?(action, model_changes)
      return false if action == :update && model_changes.blank?
      true
    end

    def central_v2_operation
      :update
    end

  def invoice_email_count
    errors.add(:base, I18n.t('account_configuration.invoice_emails_count_error',  count: 1 )) if invoice_emails.length > 1
  end
end
