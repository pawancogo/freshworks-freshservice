# encoding: utf-8
class AdminUser < ActiveRecord::Base
  not_sharded
  self.primary_key = :id
  
  EMAIL_REGEX_TIMEOUT = 10
  FD_EMAIL_REGEX = /\b[-a-zA-Z0-9.'’&_%+]+[a-zA-Z0-9.-]+@(freshdesk|freshworks|freshservice)\.com\b/
  PASSWORD_REGEX = /\A(?=.*?[A-Z])(?=.*?[a-z])(?=.*?[0-9])(?=.*?[#?!@$%^&*-_]).{8,}\z/

  validates :password, format: { with: PASSWORD_REGEX}, confirmation: true

  acts_as_authentic do |c|
    c.session_class = AdminSession
    c.crypto_provider = Authlogic::CryptoProviders::Sha512
  end

  include Itil::PasswordPolicy
  
  validate :email_validity
  validates_uniqueness_of :name, :message => "is already in use"
 
  validates_format_of :name, :with => /\A([a-z0-9_]{2,16})\z/i,
    :message => "must be 4 to 16 letters, numbers or underscores and have no spaces"

  ADMIN_ROLES = [
    [:super_admin, "Super Admin", 1],
    [:marketer, "Marketer", 2],
    [:support, "Support", 3],
    [:developer, "Developer", 5],
    [:senior_support_executive, "Senior Support Executive",6],
    [:noc,"NOC",7],
    [:fs_bot,"FS Bot",8],
    [:root_user,"Root User",9],
    [:head_marketer, "Head Marketer", 10],
    [:partner, "Partner", 11],
    [:sales, "Sales", 12],
    [:product_manager, "Product Manager", 13]
  ]

  ADMIN_ROLES_OPTIONS = ADMIN_ROLES.map { |i| [i[1], i[2]] }
  ADMIN_ROLES_NAMES_BY_KEY = Hash[ADMIN_ROLES.map { |i| [i[2], i[1]] }]
  ADMIN_ROLES_NAMES_BY_ID =Hash[ADMIN_ROLES.map { |i| [i[2], i[0]] }]
  ADMIN_ROLES_KEYS_BY_TOKEN = Hash[ADMIN_ROLES.map { |i| [i[0], i[2]] }]
  ADMIN_ROLES_KEYS_BY_NAME = Hash[ADMIN_ROLES.map { |i| [i[1], i[2]] }]


  
  #authlogic method to specify idle time before logging out the user.1 day
  def logged_in_timeout
    1440.minutes
  end

  def self.role_list
     ADMIN_ROLES_KEYS_BY_NAME
  end

  def human_role_name
    ADMIN_ROLES_NAMES_BY_KEY[self.role]
  end

  def role_name
    ADMIN_ROLES_NAMES_BY_ID[self.role]
  end

  def super_admin?
    self.role == ADMIN_ROLES_KEYS_BY_TOKEN[:super_admin]
  end

  def marketer?
    self.role == ADMIN_ROLES_KEYS_BY_TOKEN[:admin]
  end

  def support?
    self.role == ADMIN_ROLES_KEYS_BY_TOKEN[:support]
  end

  def root_user?
    self.role == ADMIN_ROLES_KEYS_BY_TOKEN[:root_user]
  end

  def has_role?(user_role)
    ADMIN_ROLES_LIST[self.role_name.downcase].include?(user_role.to_s.downcase)
  end

  def email_validity
    allowed_import_domain = email.split("@")[1]
    begin
      Timeout.timeout(EMAIL_REGEX_TIMEOUT) do
        valid = !(email.match(FD_EMAIL_REGEX).nil?) || BaseRedis.sismember?(Itil::RedisKeys::ALLOWED_IMPORT_DOMAINS, allowed_import_domain)
        errors.add(:base, "Email Validation Failed") unless valid
      end
    rescue Timeout::Error => e
      Rails.logger.error "Timedout while validating email - #{email}. \n#{e.message}\n#{e.backtrace.join("\n")}"
    end
  end

end