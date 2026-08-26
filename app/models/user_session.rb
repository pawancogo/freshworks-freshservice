class UserSession < Authlogic::Session::Base

  @@sign_cookie = true
  record_selection_method :find_by_user_emails
  last_request_at_threshold 14400 # 4 hours
  consecutive_failed_logins_limit 10
  params_key :k
  single_access_allowed_request_types :any
  after_create :check_session_activity_and_send_intent
  after_save :set_user_time_zone, :set_node_session
  before_destroy :delete_node_session,:clear_persistence_token
  after_validation :set_missing_node_session
  generalize_credentials_error_messages true
  disable_magic_states true

  validate :active_status
  before_create  :reset_persistence_token
  before_destroy :reset_persistence_token
  after_destroy :clear_survey_serv_session

  SECRET_KEY = "3f1fd135e84c2a13c212c11ff2f4b205725faf706345716f4b6996f9f8f2e6472f5784076c4fe102f4c6eae50da0fa59a9cc8cf79fb07ecc1eef62e9d370227f"

  def self.sign_cookie
    @@sign_cookie
  end
  
  def set_user_time_zone
    Time.zone = self.attempted_record.time_zone
  end

  def set_node_session
    generated_hash = Digest::SHA512.hexdigest("#{SECRET_KEY}::#{self.attempted_record.id}")
    controller.cookies['helpdesk_node_session'] = { value: generated_hash, httponly: true, secure: true }
  end

  def delete_node_session
    controller.cookies.delete 'helpdesk_node_session'
  end

  def active_status
    return true if attempted_record.nil? || Account.current.aloha_signup?
    unless self.attempted_record.active?
      errors.add(:base, I18n.t("activate_and_log_in"))
      return false
    end
    true
  end
  
  def set_missing_node_session
    if controller.cookies['helpdesk_node_session'].blank?
      generated_hash = Digest::SHA512.hexdigest("#{SECRET_KEY}::#{self.attempted_record.id}")
      controller.cookies['helpdesk_node_session'] = { value: generated_hash, httponly: true, secure: true }
    end
  end
  
  def clear_persistence_token
    Rails.logger.info "Account => #{Account.current.try(:id)}, User => #{User.current.try(:id)} logged out at #{Time.now}"
    return if ActiveRecord::Base.on_replica?
    return attempted_record.reset_persistence_token if web_session && Account.current && Account.current.freshid_org_v2_enabled?
    attempted_record.reset_persistence_token if attempted_record.account.reset_persistence_token? && !nmobile
  end

  attr_accessor :email, :password,:nmobile, :web_session
  password_field(:password)

  def reset_persistence_token
   self.record.reset_persistence_token! if self.web_session and Account.current and Account.current.features_included?(:single_session_per_user)
  end

  def check_session_activity_and_send_intent
    return if !record.try(:helpdesk_agent)
    record.try(:check_session_activity_and_send_intent)
  end

  def set_last_request_at
    return if (ActiveRecord::Base.on_replica?) || (!record.try(:helpdesk_agent))

    super
  end

  private

  def clear_survey_serv_session
    return unless Account.current && User.current && Account.current.csat_survey_serv?

    SidekiqWorker.enqueue(Csat::TenantWorker, action: :delete_user_session, account_id: Account.current.id, user_id: User.current.id)
  end
end
