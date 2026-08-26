# encoding: utf-8
class UserEmail < ApplicationRecord

  self.primary_key = :id
  include Users::Activator
  include Rails.application.routes.url_helpers
  include AccountConstants
  include FsRabbitMq::Publisher
  include ::SearchConcerns::EsIndex
  include ::InstanceManagementConcerns::SandboxConcern

  ALIAS_LABELS = %w[Email_1 Email_2 Email_3 Email_4].freeze
  handle_sandbox_operation parent_module: 'user', parent_column: :user_id

  API_OPTIONS = {
    :only => [:id, :email, :verified, :primary_role]
  }

  DEFAULT_ALIAS_LABEL = "email"

  PAGE_NUMBER = 1
  PAGE_SIZE = 5
  RESPONSE_LENGTH_ONE = 1

  belongs_to :user
  belongs_to_account
  delegate :update_es_index, to: :user
  delegate :push_to_central_v2, to: :user
  delegate :send_to_esv2_and_central, to: :user

  validates_presence_of :email
  validates_format_of :email, with: EMAIL_VALIDATOR

  handle_record_not_unique(index: "index_user_emails_on_email_and_account_id", message: {email: :taken})

  before_validation :downcase_email
  before_update :change_email_status, :if => :email_changed?
  before_update :set_token, :if => :email_changed?
  before_update :save_model_changes

  before_create :set_token, :set_verified, :check_account
  # after_commit :send_activation_on_create, on: :create
  before_commit :update_user_event_uuid
  after_commit :push_to_central_v2

  after_update :drop_authorization, if: :saved_change_to_email?
  after_commit :send_activation, on: :update, :if => :check_for_email_change?

  after_commit :set_department_user_mapping, if: :email_updated?

  scope :primary, -> { where(primary_role: true).limit(1) }

  def self.find_email_using_perishable_token(token, age=1.weeks)
    return if token.blank?
    
    age = age.to_i
    conditions_sql = "perishable_token = ?"
    conditions_subs = [token]
    if age > 0
      conditions_sql += " and updated_at > ?"
      conditions_subs << age.seconds.ago
    end
    where([conditions_sql, *conditions_subs]).first
  end

  def self.user_for_email(email)
    user_email = find_by(email: email)
    user_email ? user_email.user : nil
  end

  def self.existing_emails_for_emails(emails)
    self.where(:email => emails).pluck(:email)
  end

  def self.create_user_alias_label(org_domain, org_id, account = nil)
    response_hash = {}
    account = Account.current if account.nil?
    if account.login_with_alias?
      unless account.account_additional_settings.additional_settings.key?(:alias_label)
        alias_labels_in_org = Freshid::V2::Models::Useralias.list_useralias_label(PAGE_NUMBER, PAGE_SIZE, org_domain)
        # if the alias labels are already created for org we don't have to create again for the account. By default it will have one alias label "email"
        if alias_labels_in_org[:alias_labels].length > RESPONSE_LENGTH_ONE
          alias_labels_in_org[:alias_labels].each do |alias_label_json|
            next if alias_label_json[:name] == DEFAULT_ALIAS_LABEL
            response_hash[alias_label_json[:name].to_sym] = alias_label_json[:id]
          end
        else
          ALIAS_LABELS.each do |label|
            response = Freshid::V2::Models::Useralias.create({alias_label: {name: label}, organisation_identifier: {id: org_id, domain: org_domain}}, org_domain)
            response_hash[label.to_sym] = response[:id] if response
          end
        end
      end
    end
    response_hash
  end

  def self.add_alias_labels_in_account_additional_settings(account, response)
      acc_additional_settings = account.account_additional_settings
      acc_additional_settings.additional_settings = acc_additional_settings.additional_settings.merge!({alias_label: response})
      acc_additional_settings.save!
  end

  def reset_perishable_token
    set_token
    save
  end

  def mark_as_verified
    self.update_attribute(:verified, true) if !self.verified?
  end

  def to_xml(options = {})
    options[:indent] ||= 2
    xml = options[:builder] ||= ::Builder::XmlMarkup.new(:indent => options[:indent])
    xml.instruct! unless options[:skip_instruct]
    options.merge!(API_OPTIONS)
    super(:builder => xml,:root=>options[:root], :skip_instruct => true) 
  end

  def as_json(options = {})
    options.merge!(API_OPTIONS)
    super options
  end

  protected

    def drop_authorization
      user.drop_authorization
    end

  private
    # hack to set account_id during signup while creating user_email entry
    def check_account
      self.account_id = self.user.account_id if !self.account_id && self.user.account_id
    end

    def set_token(portal=nil)
      self.perishable_token = Authlogic::Random.friendly_token
    end

    def set_verified
      self.verified = user.active
      true
    end

    def send_activation
      deliver_contact_activation_email if !user.deleted? && user.active? and !primary_role
    end

    def save_model_changes
      @ue_changes = self.changes
    end

    def check_for_email_change?
      @ue_changes.key?("email")
    end

    def downcase_email
      self.email = email.downcase if email
    end

    def change_email_status
      self.verified = user.freshid_enabled_agent? ? user.active : false
      true
    end

    def email_updated?
      email? && (previous_changes.key?(:email) || transaction_include_any_action?([:create]))
    end

    def set_department_user_mapping
      department_domain = account.department_domains.where(name: email.split('@').last).first
      return unless department_domain
      self.user.department_users.create(department_id: department_domain.department_id) unless self.user.department_users.where(department_id: department_domain.department_id).exists?
    end

    def update_user_event_uuid
      return if user.nil?
      user.event_uuid = event_uuid.presence || generate_event_id
    end
end