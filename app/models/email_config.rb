class EmailConfig < ApplicationRecord

  self.primary_key = :id

  include HashUtil
  include AccountConstants
  include ::UtilityConcerns::CentralService
  include Workspace::NonArchivedScope

  belongs_to_account

  belongs_to :group, :foreign_key =>'group_id' #?!?!?! Not a literal belonging in true ER sense.
  belongs_to :dkim_config, inverse_of: :email_configs, class_name: 'Admin::DkimConfig'

  has_one :imap_mailbox, -> { where(enabled: true) }, dependent: :destroy
  has_one :smtp_mailbox, -> { where(enabled: true) }, dependent: :destroy
  belongs_to :department, class_name: "Itil::Department"
  serialize :oauth_config, JSON

  accepts_nested_attributes_for :imap_mailbox, allow_destroy: true
  accepts_nested_attributes_for :smtp_mailbox, allow_destroy: true

  validates_presence_of :to_email, :reply_email

  handle_record_not_unique(
    {index: "index_email_configs_on_account_id_and_reply_email", message: { base: -> { I18n.t('email_configs.duplicate_reply_email') } }},
    {index: "index_email_configs_on_account_id_and_to_email", message: { base: -> { I18n.t('email_configs.duplicate_reply_email') } }}
  )


  validates_uniqueness_of :activator_token, allow_nil: true
  validates_format_of :reply_email, with: AccountConstants::EMAIL_SCANNER, message: I18n.t('activerecord.errors.messages.invalid')
  validates_format_of :to_email, with: AccountConstants::EMAIL_SCANNER, message: I18n.t('activerecord.errors.messages.invalid')
  validate :validate_reply_email, if: :reply_email_changed?
  validate :validate_disallowed_mailbox_email, on: [:create, :update]

  xss_sanitize only: [:to_email, :reply_email], plain_sanitizer: [:to_email, :reply_email]

  before_create :set_activator_token

  before_update :reset_activator_token

  before_save :assign_category, :check_primary_role, :set_name, :mark_as_primary, :set_forward_address

  after_commit :nullify_email_config_in_tickets_and_itil, :nullify_dkim_config, on: :destroy

  after_commit :deliver_email_activation, on: [:create, :update]

  after_commit :create_dkim_config, on: [:create]

  after_commit :remove_or_create_dkim_config, :enqueue_survey_trigger_collector, on: [:update]

  after_commit :push_to_email_service_on_create, on: :create, if: :custom_mailbox?

  after_commit :push_to_email_service_on_update, on: :update, if: :custom_mailbox?

  after_commit :update_oauth_redis_flag, on: :update, if: :custom_mailbox?

  after_commit :push_to_email_service_on_destroy, on: :destroy, if: :custom_mailbox?

  after_commit :remove_config_from_redis_flag, :remove_email_settings_and_bcc, on: :destroy

  central_publishable central_target: :email_config, blueprint: EmailConfigBlueprint

  ITIL_MODULES = [:problems, :itil_changes, :releases]

  attr_accessor :is_shared_mailbox
  def friendly_email
    active? ? get_friendly_email : "support@#{account.full_domain}"
  end

  def random_noreply_email
    noreply_id = SecureRandom.base64(40).tr('+/=', '').strip.delete("\n")
    noreply_domain = Helpdesk::EMAIL[:activation_email_domain] || "smtp.freshdesk.com"
    "#{format_name(account.name)} <noreply-#{noreply_id}@#{noreply_domain}>"
  end

  def friendly_email_personalize(user_name)
    user_name = user_name ? user_name : name
    active? ? "#{format_name(user_name)} <#{reply_email}>" : "support@#{account.full_domain}"
  end

  def set_activator_token
    (self.active = true) and return if reply_email.downcase.ends_with?("@#{account.full_domain.downcase}") || (oauth? && !destroying_custom_mailbox?) # In case the mailbox getting updated to default and child associations gets destroy in the same parent transaction.

    self.active = false
    self.activator_token = digest_hash(reply_email + Time.now.to_f.to_s).downcase
  end

  def reset_activator_token
    set_activator_token if reply_email_changed?
  end

  def get_friendly_email
    "#{format_name(name)} <#{reply_email}>"
  end

  def push_to_email_service_on_create
    enqueue_smtp_worker('post', imap_mailbox&.id, smtp_mailbox&.id)
  end

  def push_to_email_service_on_destroy(push_now: false)
    enqueue_smtp_worker('delete', imap_mailbox&.id, smtp_mailbox&.id, push_now)
  end

  def push_to_email_service_on_update
    if imap_mailbox
      imap_action = get_mailbox_action(imap_mailbox)
      enqueue_smtp_worker(imap_action, imap_mailbox.id , nil)
    end
    return if smtp_mailbox.blank?
    smtp_action = get_mailbox_action(smtp_mailbox)
    enqueue_smtp_worker(smtp_action, nil, smtp_mailbox.id)
  end

  def error_present?
    imap_mailbox&.error_state?
  end

  def imap_error_key
    return unless imap_mailbox&.error_state?
    mapping = imap_mailbox.graph_connection? ? MailboxConstants::MS_GRAPH_IN_CODE_MAPPING : MailboxConstants::IMAP_INTERNAL_ERROR_CODES_MAPPING
    mapping[imap_mailbox.error_type]
  end

  def smtp_error_key
    return unless smtp_mailbox&.error_state?
    mapping = smtp_mailbox.graph_connection? ? MailboxConstants::MS_GRAPH_OUT_CODE_MAPPING : MailboxConstants::SMTP_INTERNAL_ERROR_CODES_MAPPING
    mapping[smtp_mailbox.error_type]
  end

  def profile_name
    oauth_config ? oauth_config['profile_name'] : ''
  end

  def profile_name=(value)
    self.oauth_config ||= {}
    self.oauth_config['profile_name'] = value
  end

  def avatar
    oauth_config ? oauth_config['avatar'] : ''
  end

  def avatar=(value)
    self.oauth_config ||= {}
    self.oauth_config['avatar'] = value
  end

  def custom_mailbox?
    imap_mailbox || smtp_mailbox
  end
  alias_method :custom_mailbox, :custom_mailbox?

  # non primary (secondary) email config can be deleted
  # if the account has only one email config that is primary and linked to the department, then we can delete primary email config.
  # if the account has more than one email config and all are linked to the same department, then we can't delete the primary email config.
  def can_delete_mailbox?
    !primary_role || department_has_only_one_config? || client_has_only_one_config?
  end

  def oauth?
    custom_mailbox? &&
    (imap_mailbox.nil? || imap_mailbox.oauth?) &&
    smtp_mailbox.oauth?
  end

  def workspace
    account.memoize_results("@current_workspace_#{workspace_id}") do
      if workspace_id.present?
        account.workspaces.find_by(display_id: workspace_id)
      else
        account
      end
    end
  end

  private

    def department_has_only_one_config?
      department_id && account.all_email_configs.where(department_id: department_id).count == 1
    end

    # If the client has only one primary email configuration, they can able to delete.
    def client_has_only_one_config?
      account.msp? && !workspace.global_workspace? && workspace.all_email_configs.count == 1
    end

    # Wrap name with double quotes if it has a special character and not already wrapped
    def format_name(name)
      (name =~ SPECIAL_CHARACTERS_REGEX and name !~ /".+"/) ? "\"#{name}\"" : name
    end

    def check_primary_role
      if Account.current && Account.current.msp? && new_record?
        self.primary_role = workspace && !workspace.primary_email_config
      elsif (workspace || account).primary_email_config && (new_record? || department_id_changed?)
        # If non primary email config is changed department to a new department w/o email config
        self.primary_role = department && !department.primary_email_config
      end
      true
    end

    def set_name
      self.name = department.name if name.blank? && department
    end

    def mark_as_primary
      return unless primary_role_changed? && primary_role?
      old_primary_email_config = department ? department.primary_email_config : ( workspace || account ).primary_email_config
      old_primary_email_config.update(primary_role: false) if old_primary_email_config && !old_primary_email_config.new_record?
    end

    def assign_category
      domain_name = reply_email.split("@").last
      self.category = account.outgoing_email_domain_categories.active.where('email_domain = ?', "#{domain_name.strip}").first.try(:category) if domain_name
    end

    def nullify_email_config_in_tickets_and_itil
      SidekiqWorker.enqueue(NullifyEmailConfig, { email_config_id: id })
    end

    def nullify_dkim_config
      return if dkim_config.nil?
      dkim_config.destroy if dkim_config.allow_destroy?
    end

    def deliver_email_activation
      EmailConfigNotifier.send_with_sidekiq(:activation_instructions, self, { portal: Portal.current }) if !active? && (previous_changes.include?("reply_email") || previous_changes.include?("activator_token"))
    end

    def create_dkim_config
      Admin::DkimConfigService.create_dkim_config(self) if (smtp_mailbox.nil? || !smtp_mailbox.persisted?) && active
    end

    def remove_or_create_dkim_config
      return create_dkim_config if dkim_config.nil?
      Admin::DkimConfigService.remove_or_update_dkim_config(self, dkim_config)
    end

    def enqueue_smtp_worker(action, imap_id, smtp_id, push_now = false)
      params = { email_config_id: id, action: action, imap_id: imap_id, smtp_id: smtp_id}
      params[:ms_graph] = true if imap_mailbox&.graph_connection? || smtp_mailbox&.graph_connection?
      params[:is_shared_mailbox] = true if is_shared_mailbox
      push_now ? (ConfigureMailbox.new.perform(params)) : (SidekiqWorker.enqueue(ConfigureMailbox, params))
    end

    def set_forward_address
      email_split  = reply_email.split("@")
      email_name   = email_split[0] ||  ''
      email_domain = email_split[1] ||  ''

      account_full_domain = account.full_domain

      if email_domain.downcase == account_full_domain
        self.to_email = reply_email
      else
        self.to_email = "#{email_domain.gsub('.', '')}#{email_name}@#{account_full_domain}"
      end
    end

    def get_mailbox_action(mailbox)
      if mailbox.created?
        'post'
      elsif mailbox.destroyed?
        'delete'
      else
        'put'
      end
    end

    def update_oauth_redis_flag
      mailbox = imap_mailbox || smtp_mailbox
      return unless mailbox.authentication.eql?(MailboxConstants::GOOGLE_AUTHENTICATION_TYPE) || mailbox.authentication.eql?(MailboxConstants::MICROSOFT_AUTHENTICATION_TYPE)
      remove_config_from_redis_flag
    end

    def remove_config_from_redis_flag
      # Needed to remove from oauth migrate list stored in redis also to prevent banner from being permanently enabled
      key = Redis::RedisKeys.key(:migrate_mailbox_to_oauth, Account.current.id)
      BaseRedis.srem(key, id)
    end

    def remove_email_settings_and_bcc
      return unless account.msp? && workspace.all_email_configs.none?
      workspace.update(preferences: (workspace.preferences || {}).except(*MailboxConstants::EMAIL_AND_BCC_SETTINGS_KEYS))
    end

    def destroying_custom_mailbox?
      custom_mailbox && custom_mailbox.marked_for_destruction?
    end

    def validate_reply_email
      # we are building the default email config for new account signup and that time the Account.current can be nil
      return unless Account.current && Account.current.user_emails.exists?(email: reply_email)
      errors.add(:reply_email, I18n.t('email_configs.invalid_reply_email'))
    end

    def validate_disallowed_mailbox_email
      return if errors[:reply_email].present? || (Account.current && Account.current.er_skip_disallow_mailbox_email?)
      emails_to_check = get_changed_mailbox_emails
      return if emails_to_check.blank?
      errors.add(:base, I18n.t('email_configs.disallowed_mailbox_email')) if emails_to_check.any? { |email| disallowed_mailbox_email?(email) }
    end

    def get_changed_mailbox_emails
      emails = []
      emails << reply_email if reply_email_changed?
      emails << imap_mailbox.user_name if imap_mailbox&.will_save_change_to_user_name?
      emails << smtp_mailbox.user_name if smtp_mailbox&.will_save_change_to_user_name?
      emails.compact.map(&:downcase).uniq
    end

    def disallowed_mailbox_email?(email)
      !whitelisted_mailbox_emails.include?(email) && disallowed_mailbox_email_regexes.any? { |regex| email.match?(regex) }
    end

    def disallowed_mailbox_email_regexes
      @disallowed_mailbox_email_regexes ||= begin
        stored_patterns = BaseRedis.smembers(Redis::RedisKeys::DISALLOWED_MAILBOX_EMAIL_REGEXES)
        stored_patterns.empty? ? MailboxConstants::DISALLOWED_EMAIL_REGEXES : stored_patterns.map { |pattern| Regexp.new(pattern.gsub(%r{\A/|/\z}, '')) }
      end
    end

    def whitelisted_mailbox_emails
      @whitelisted_mailbox_emails ||= BaseRedis.smembers(Redis::RedisKeys::WHITELISTED_MAILBOX_EMAILS)
    end

  # skip activator_token from central model changes
  def collect_model_changes_v2
    super()
    @central_changes&.except!(:activator_token)
    # we manually add is_custom_mailbox key to central changes based of if it's
    # going to be destroyed or added as part of this transaction.
    converted_to_custom_mailbox = converted_to_custom_mailbox?
    converted_to_default_mailbox = converted_to_default_mailbox?
    if central_v2_operation == :update && (converted_to_custom_mailbox || converted_to_default_mailbox)
      if converted_to_custom_mailbox
        @central_changes[:is_custom_mailbox] = [false, true]
      else
        @central_changes[:is_custom_mailbox] = [true, false]
      end
    end
  end

  def check_model_changes?
    true
  end

  def push_to_central_v2?
    # during mailbox activation we see cases were only the updated_at timestamp is changed
    return false if central_v2_operation.eql?(:update) && (@central_changes.empty? || @central_changes.except(:updated_at).empty?)
    true
  end

  def converted_to_custom_mailbox?
    # when default is converted to custom mailbox(outgoing) smpt_mailbox is added
    # when default is converted to custom mailbox(incoming & outgoing) imap_mailbox, stmp_mailbox are added
    smtp_mailbox&.saved_change_to_id?
  end

  def converted_to_default_mailbox?
    # when both smpt_mailbox, imap_mailbox are destroyed in case of custom mailbox(incoming & outgoing) is converted to default
    # when smpt_mailbox is destroyed in case of custom mailbox(outgoing) is converted to default
    smtp_mailbox&.destroyed?
  end

  # TODO: need to remove this method once we handled it in analytics side - FS-104822
  def push_to_central_v2(params = collect_properties_v2)
    super(params)
    # for esm enabled account, sync primary workspace primary email config data for Analytics
    primary_email_config = Workspace.primary_workspace&.primary_email_config
    return if primary_email_config.nil? || primary_email_config.id == id
    params = {model_name: self.class.name.demodulize, id: primary_email_config.id}
    SidekiqWorker.enqueue(Central::AnalyticsSyncWorker, params)
  end

  def enqueue_survey_trigger_collector
    return unless account.csat_survey_serv? && primary_role?
    SidekiqWorker.enqueue(Csat::SurveyTriggerCollectorWorker, { account_id: account_id, workspace_id: workspace_id }) if saved_change_to_primary_role? || saved_change_to_name? || saved_change_to_reply_email? || converted_to_custom_mailbox? || converted_to_default_mailbox?
  end
end
