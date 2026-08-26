class EmailNotification < ApplicationRecord

  include Itil::EmailNotificationConstants
  include Workspace::ModelMethods
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::UtilityConcerns::CentralService

  central_publishable central_target: :email_notification, blueprint: EmailNotificationBlueprint

  attr_accessor :dynamic_language, :a_notification, :notify_agents
  self.primary_key = :id
  has_many :dynamic_notification_templates, dependent: :destroy
  belongs_to_account
  validate :check_options_hash , if: :reminder_key_exists?
  before_create :set_default_version
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  before_update :set_agent_or_requester_notification
  after_update :clear_agent_notifications_cache, if: :saved_change_to_agent_notification?
  after_commit :subscription_state_spam_watcher_action, if: :subscription_state_spam_watcher_key_present?

  xss_sanitize only: [:requester_template, :agent_template], decode_calm_sanitizer: [:requester_template, :agent_template]

  has_many :email_notification_agents, class_name: "EmailNotificationAgent", dependent: :destroy
  
  has_many :agents, -> { 
    where({ users: {deleted:  false}})
    .select("users.id, users.email, users.name, users.language, users.api_name, users.helpdesk_agent") },
    through: :email_notification_agents, source: :user, after_add: :clear_notify_cache, before_remove: :clear_notify_cache
  
  handle_record_not_unique(index: "index_email_notifications_on_account_id_and_notification_type", message: {
    notification_type: :taken
  })
  
  #Notification types
  NEW_TICKET = 1
  TICKET_ASSIGNED_TO_GROUP = 2
  TICKET_ASSIGNED_TO_AGENT = 3
  COMMENTED_BY_AGENT = 4
  REPLIED_BY_REQUESTER = 6
  TICKET_RESOLVED = 7
  TICKET_CLOSED = 8
  
  #2nd batch
  USER_ACTIVATION = 10
  USER_INVITATION_FRESHID = 25
  TICKET_UNATTENDED_IN_GROUP = 11
  FIRST_RESPONSE_SLA_VIOLATION = 12
  RESOLUTION_TIME_SLA_VIOLATION = 13
  PASSWORD_RESET = 14
  ADDITIONAL_EMAIL_VERIFICATION = 17
  NEW_TICKET_CC = 19
  PUBLIC_NOTE_CC = 20
  TICKET_SHARED_CC = 21
  TICKET_RESOLVED_CC = 22
  TICKET_CLOSED_CC = 23
  REQUESTED_ITEM_STAGE_CHANGE_CC = 24
  SERVICE_REQUEST_APPROVED_OR_REJECTED_CC = 26
  AGENT_API_KEY_ENABLED = 27
  AGENT_API_KEY_DISABLED = 28
  TICKET_XLA_SCORE_BREACHED = 29

  DEFAULT_REPLY_TEMPLATE = 15

  # WARNING: Check usages before removing any value from CACHED_NOTIFICATION_TYPES.
  # Should only have agent notification supported types
  # Call email_notification.clear_agent_notifications_cache to invalidate cache while adding/deleting notification types
  CACHED_NOTIFICATION_TYPES = [NEW_TICKET]
  # This constants uses in outgoing email failure to differentiate email type
  REPLY = 5
  FORWARD = 9
  # This constants uses in outgoing email to set the email header
  TICKET_EMAIL_NOTIFICATION_TYPES = {
    NEW_TICKET => 'new_ticket',
    NEW_TICKET_CC => 'new_ticket_cc',
    TICKET_RESOLVED => 'ticket_resolved',
    TICKET_CLOSED => 'ticket_closed',
    TICKET_ASSIGNED_TO_GROUP => 'ticket_assigned_to_group',
    TICKET_ASSIGNED_TO_AGENT => 'ticket_assigned_to_agent',
    COMMENTED_BY_AGENT => 'commented_by_agent',
    REPLIED_BY_REQUESTER => 'replied_by_requester',
    NEW_TICKET_CC => 'new_ticket_cc',
    PUBLIC_NOTE_CC => 'public_note_cc',
    TICKET_SHARED_CC => 'ticket_shared_cc',
    TICKET_RESOLVED_CC => 'ticket_resolved_cc',
    TICKET_CLOSED_CC => 'ticket_closed_cc',
    REQUESTED_ITEM_STAGE_CHANGE_CC => 'requested_item_stage_change_cc',
    SERVICE_REQUEST_APPROVED_OR_REJECTED_CC => 'service_request_approved_or_rejected_cc',
    ADDED_AS_WATCHER => 'added_as_watcher',
    REMOVED_AS_WATCHER => 'removed_as_watcher',
    SERVICE_REQUEST_APPROVAL => 'service_request_approval',
    SERVICE_REQUEST_APPROVED_OR_REJECTED => 'service_request_approved_or_rejected',
    PIR_APPROVAL => 'pir_approval',
    PIR_SHARED => 'pir_share',
    REQUESTED_ITEM_STAGE_CHANGE => 'requested_item_stage_change',
    TICKET_UNATTENDED_IN_GROUP => 'ticket_unattended_in_group',
    FIRST_RESPONSE_SLA_VIOLATION => 'first_response_sla_violation',
    RESOLUTION_TIME_SLA_VIOLATION => 'resolution_time_sla_violation',
    TICKET_XLA_SCORE_BREACHED => 'xla_score_breached',
    NOTE_ADDED_NOTIFICATION_FOR_TICKETS => 'note_added_notification_for_tickets',
    REPLY => 'reply',
    FORWARD => 'forward'
  }

  EMAIL_SUBJECTS = {
    NEW_TICKET                    => "Ticket Received - {{ticket.encoded_id}} {{ticket.subject}}",
    TICKET_ASSIGNED_TO_GROUP      => "Assigned to Group - {{ticket.encoded_id}} {{ticket.subject}}",
    TICKET_ASSIGNED_TO_AGENT      => "Ticket Assigned - {{ticket.encoded_id}} {{ticket.subject}}",
    COMMENTED_BY_AGENT            => "Ticket Updated - {{ticket.encoded_id}} {{ticket.subject}}",
    REPLIED_BY_REQUESTER          => "New Reply Received - {{ticket.encoded_id}} {{ticket.subject}}",
    TICKET_RESOLVED               => "Ticket Resolved - {{ticket.encoded_id}} {{ticket.subject}}",
    TICKET_CLOSED                 => "Ticket Closed - {{ticket.encoded_id}} {{ticket.subject}}",
    # TICKET_REOPENED               => "Ticket re-opened - {{ticket.encoded_id}} {{ticket.subject}}",
    TICKET_UNATTENDED_IN_GROUP    => "Unattended Ticket - {{ticket.encoded_id}} {{ticket.subject}}",
    FIRST_RESPONSE_SLA_VIOLATION  => "Response time SLA violated - {{ticket.encoded_id}} {{ticket.subject}}",
    RESOLUTION_TIME_SLA_VIOLATION => "Resolution time SLA violated - {{ticket.encoded_id}} {{ticket.subject}}",
    TICKET_XLA_SCORE_BREACHED => "XLA Score Breached - {{ticket.encoded_id}} {{ticket.subject}}"

  }

  DISABLE_NOTIFICATION = { 
    NEW_TICKET =>{ :requester_notification => false, :agent_notification => false },
    TICKET_ASSIGNED_TO_GROUP =>{:agent_notification =>false},
    TICKET_ASSIGNED_TO_AGENT => {:agent_notification => false},
    TICKET_RESOLVED => {:requester_notification => false},
    TICKET_CLOSED => {:requester_notification => false},
    COMMENTED_BY_AGENT =>{:requester_notification => false},
    TICKET_RESOLVED =>{:requester_notification => false},
    # TICKET_REOPENED =>{:agent_notification => false},
    REPLIED_BY_REQUESTER =>{:agent_notification =>false},
    USER_ACTIVATION => {:requester_notification => false, :agent_notification => false},
    USER_INVITATION_FRESHID => { agent_notification: false, requester_notification: false },
    ADDITIONAL_EMAIL_VERIFICATION => {:requester_notification => false}
  }.merge!(ITIL_DISABLE_NOTIFICATION)

  DISABLE_NOTIFICATION_BULK_APIS = {
    NEW_TICKET_CC => { requester_notification: false, agent_notification: false },
    PUBLIC_NOTE_CC => { requester_notification: false, agent_notification: false },
    TICKET_SHARED_CC => { requester_notification: false, agent_notification: false },
    TICKET_RESOLVED_CC => { requester_notification: false, agent_notification: false },
    TICKET_CLOSED_CC => { requester_notification: false, agent_notification: false }
  }.merge!(DISABLE_NOTIFICATION.except(USER_ACTIVATION, USER_INVITATION_FRESHID)) # Excluding USER_ACTIVATION and USER_INVITATION_FRESHID to avoid disabling activation notifications during bulk API operations

  AGENT_API_KEY_ENABLEMENT_NOTIFICATION = [
    [:agent_api_key_enabled, AGENT_API_KEY_ENABLED, VISIBILITY[:AGENT_ONLY]],
    [:agent_api_key_disabled, AGENT_API_KEY_DISABLED, VISIBILITY[:AGENT_ONLY]]
  ]

  # notification_token, notification_type, visibility
  EMAIL_NOTIFICATIONS = [
    [:user_activation_email,                            USER_ACTIVATION,                                          VISIBILITY[:AGENT_AND_REQUESTER]   ],
    [:password_reset_email,                             PASSWORD_RESET,                                           VISIBILITY[:AGENT_AND_REQUESTER]   ],
    [:new_ticket_created,                               NEW_TICKET,                                               VISIBILITY[:AGENT_AND_REQUESTER]   ],
    [:tkt_assigned_to_group,                            TICKET_ASSIGNED_TO_GROUP,                                 VISIBILITY[:AGENT_ONLY]            ],
    [:tkt_unattended_in_grp,                            TICKET_UNATTENDED_IN_GROUP,                               VISIBILITY[:AGENT_ONLY]            ],
    [:tkt_assigned_to_agent,                            TICKET_ASSIGNED_TO_AGENT,                                 VISIBILITY[:AGENT_ONLY]            ],
    [:agent_adds_comment,                               COMMENTED_BY_AGENT,                                       VISIBILITY[:REQUESTER_ONLY]        ],
    [:first_response_sla,                               FIRST_RESPONSE_SLA_VIOLATION,                             VISIBILITY[:AGENT_ONLY]            ],
    [:requester_replies,                                REPLIED_BY_REQUESTER,                                     VISIBILITY[:AGENT_ONLY]            ],
    [:resolution_time_sla,                              RESOLUTION_TIME_SLA_VIOLATION,                            VISIBILITY[:AGENT_ONLY]            ],
    [:agent_solves_tkt,                                 TICKET_RESOLVED,                                          VISIBILITY[:REQUESTER_ONLY]        ],
    [:agent_closes_tkt,                                 TICKET_CLOSED,                                            VISIBILITY[:REQUESTER_ONLY]        ],
    [:default_reply_template,                           DEFAULT_REPLY_TEMPLATE,                                   VISIBILITY[:REPLY_TEMPLATE]        ],
    [:new_ticket_cc,                                    NEW_TICKET_CC,                                            VISIBILITY[:CC_NOTIFICATION]       ],
    [:public_note_cc,                                   PUBLIC_NOTE_CC,                                           VISIBILITY[:CC_NOTIFICATION]       ],
    [:ticket_shared_cc,                                 TICKET_SHARED_CC,                                         VISIBILITY[:CC_NOTIFICATION]       ],
    [:pir_share,                                         PIR_SHARED,                                               VISIBILITY[:CC_NOTIFICATION]       ],
    [:ticket_resolved_cc,                               TICKET_RESOLVED_CC,                                       VISIBILITY[:CC_NOTIFICATION]       ],
    [:ticket_closed_cc,                                 TICKET_CLOSED_CC,                                         VISIBILITY[:CC_NOTIFICATION]       ],
    [:requested_item_stage_change_cc,                   REQUESTED_ITEM_STAGE_CHANGE_CC,                           VISIBILITY[:CC_NOTIFICATION]       ],
    [:service_request_approved_or_rejected_cc,          SERVICE_REQUEST_APPROVED_OR_REJECTED_CC,                  VISIBILITY[:CC_NOTIFICATION]       ],
    [:user_invitation_email,                            USER_INVITATION_FRESHID,                                  VISIBILITY[:AGENT_AND_REQUESTER]   ],
    [:new_ticket_cc,                                    NEW_TICKET_CC,                                            VISIBILITY[:CC_NOTIFICATION]       ],
    [:public_note_cc,                                   PUBLIC_NOTE_CC,                                           VISIBILITY[:CC_NOTIFICATION]       ],
    [:ticket_task_dependency_modification,              TICKET_TASK_DEPENDENCY_MODIFICATION,                      VISIBILITY[:AGENT_ONLY]            ],
    [:portal_access_modified,                           PORTAL_ACCESS_MODIFIED,                                   VISIBILITY[:AGENT_AND_REQUESTER]   ],
    [:portal_access_removed,                            PORTAL_ACCESS_REMOVED,                                    VISIBILITY[:AGENT_AND_REQUESTER]   ],
    [:xla_score_breached,                               TICKET_XLA_SCORE_BREACHED,                                VISIBILITY[:AGENT_ONLY]            ]
    # [:additional_email_verification, ADDITIONAL_EMAIL_VERIFICATION, VISIBILITY[:REQUESTER_ONLY]  ]
  ].concat(PROBLEM_MAIL_NOTIFICATION +
        CHANGE_MAIL_NOTIFICATION  +
        RELEASE_MAIL_NOTIFICATION +
        TASK_MAIL_NOTIFICATION    + 
        APPROVAL_MAIL_NOTIFICATION +
        ASSET_EXPIRY_NOTIFICATION + 
        CONTRACT_NOTIFICATION +
        WATCHER_NOTIFICATION +
        PROJECT_MAIL_NOTIFICATION +
        PURCHASE_ORDER_NOTIFICATION +
        FR_PROJECT_NOTIFICATION +
        OCS_NOTIFICATION +
        WORKSPACE_NOTIFICATION +
        STATUS_PAGE_NOTIFICATION +
        AGENT_API_KEY_ENABLEMENT_NOTIFICATION +
        JOURNEY_NOTIFICATION)
  
  # List of notfications to agents which cannot be turned off
  AGENT_MANDATORY_LIST = [ :password_reset_email, :user_invitation_email].concat(ITIL_AGENT_MANDATORY_LIST).concat(PURCHASE_ORDER_AGENT_MANDATORY_LIST).concat(WORKSPACE_MANDATORY_LIST).concat(OCS_MANADATROY_TEMPLATE_LIST)  # List of notfications to requester which cannot be turned off

  REQUESTER_MANDATORY_LIST = [ :password_reset_email, :user_invitation_email ].concat(PURCHASE_ORDER_REQUESTER_MANDATORY_LIST)

  TOKEN_BY_KEY  = Hash[EMAIL_NOTIFICATIONS.map { |i| [i[1], i[0]] }]
  VISIBILITY_BY_KEY  = Hash[EMAIL_NOTIFICATIONS.map { |i| [i[1], i[2]] }]
  VISIBILITY_BY_VALUE = VISIBILITY.invert
  TOKEN_BY_VALUE = TOKEN_BY_KEY.invert

  def clear_notify_cache(_agent)
    self.notify_agents = true
    workspace.clear_agents_to_notify_cache(notification_type: notification_type) if notification_type == EmailNotification::NEW_TICKET
  end

  def set_requester_and_agent_template
    if (self.version == 1)
      self.requester_template = (RedCloth.new(requester_template).to_html) if requester_template
      self.agent_template = (RedCloth.new(agent_template).to_html) if agent_template
    end
    self
  end

  def set_agent_or_requester_notification
    return unless VISIBILITY_BY_KEY[notification_type] == VISIBILITY[:AGENT_AND_REQUESTER]
    set_agent_notification if agent_notification_changed? || agent_subject_template_changed? || agent_template_changed? || outdated_agent_content_changed?
  end

  def set_agent_notification
    self.a_notification = true
  end

  def token
    TOKEN_BY_KEY[self.notification_type]
  end

  def subject(agent_notification)
    agent_notification ? agent_subject_template : requester_subject_template
  end

  def body(agent_notification)
    agent_notification ? agent_template : requester_template
  end

  def visible_to_agent?
    return false if token == :password_reset_email and account.freshid_integration_enabled?
    return false if token == :user_invitation_email and !account.freshid_integration_enabled?

    [ VISIBILITY[:AGENT_AND_REQUESTER], VISIBILITY[:AGENT_ONLY] ].include? VISIBILITY_BY_KEY[self.notification_type]
  end

  def visible_to_requester?
    return false if token == :user_invitation_email && account.freshid_enabled?
    return false if token == :password_reset_email && account.freshid_org_v2_enabled?
    [ VISIBILITY[:AGENT_AND_REQUESTER], VISIBILITY[:REQUESTER_ONLY] ].include? VISIBILITY_BY_KEY[self.notification_type]
  end

  def reply_template?
    (VISIBILITY_BY_KEY[self.notification_type] == VISIBILITY[:REPLY_TEMPLATE])
  end

  def stakeholder_notification?
    (VISIBILITY_BY_KEY[notification_type] == VISIBILITY[:STAKEHOLDER_NOTIFICATION])
  end

  def journey_approval_notification?
    notification_type == JRN_ACTIVITY_APPROVAL
  end

  def can_turn_off_for_agent?
    !AGENT_MANDATORY_LIST.include?(self.token)
  end

  def can_turn_off_for_requester?
    !REQUESTER_MANDATORY_LIST.include?(self.token)
  end

  def outdate_email_notification!(category)
    if (category == DynamicNotificationTemplate::CATEGORIES[:requester]) 
      templates = dynamic_notification_templates.requester_template.active
      self.outdated_requester_content = templates.any?{|x| x.outdated}  
    else
      templates = dynamic_notification_templates.agent_template.active
      self.outdated_agent_content = templates.any?{|x| x.outdated}
    end
    save
  end 

  def check_model_changes?
    true
  end

  def push_to_central_v2?
    return true if destroyed? # Destroy use case applies only to MSP mode(override capability for audit logging TBD).
    return false if @central_changes.empty?
    return Workspace.current&.itil_enabled? if itil_notification?
    if Workspace.multi_workspace_mode? && Workspace.current && !Workspace.current.global_workspace?
      return Workspace.current.features_included?(:oncall_scheduling) if on_call_notification?
      return Workspace.current.features_included?(:status_page) if status_page_notification?
    end
    true
  end

  def ticket_subject(ticket)
    Liquid::Template.parse(EMAIL_SUBJECTS[notification_type]).render('ticket' => ticket)
  end
  
  def agent_notification?
    agent_notification && allowed_in_thread_local?(:agent_notification)
  end
  
  def requester_notification?
    requester_notification && allowed_in_thread_local?(:requester_notification)
  end

  def cc_notification?
    (VISIBILITY_BY_KEY[self.notification_type] == VISIBILITY[:CC_NOTIFICATION])
  end
  
  def formatted_agent_template
    agent_template
  end
  
  def formatted_requester_template
    requester_template
  end

  def get_agent_plain_template(agent)
    template = get_agent_template(agent)
    Helpdesk::HtmlSanitizer.plain(template.last)
  end

  def get_requester_plain_template(requester = nil)
    template = get_requester_template(requester)
    Helpdesk::HtmlSanitizer.plain(template.last)
  end

  def check_user?(user = nil)
    user.nil? || user.language.nil? || (account.language == user.language) || multi_lang_disabled?
  end

  def get_agent_template(agent = nil)
    check_user?(agent) ? [ agent_subject_template, agent_template] : get_dynamic_template(agent.language)
  end

  def get_dynamic_template(lang)
    d_template = dynamic_notification_templates.agent_template.active.for_language(lang).first
    d_template ? [ d_template.subject, d_template.description ] : [ agent_subject_template, agent_template ]
  end

  def get_language_template(language,flag = true)
    flag ? [ agent_subject_template, agent_template] : get_dynamic_template(language)
  end

  def multi_lang_disabled?
    !account.features_included?(:dynamic_content) || account.account_additional_settings_from_cache.supported_languages.blank?
  end

  def return_template(type,language)
    if (type == DynamicNotificationTemplate::CATEGORIES[:requester])
      dynamic_notification_templates.requester_template.for_language(language)
    else
      dynamic_notification_templates.agent_template.for_language(language)
    end  
  end

  def get_requester_template(requester = nil)
    if check_user?(requester)
      template = [ requester_subject_template, requester_template ]
    else
      d_template = dynamic_notification_templates.requester_template.active.for_language(requester.language).first
      d_template ? [ d_template.subject, d_template.description ] : [ requester_subject_template, requester_template ]
    end
  end

  def get_reply_template(user)
    if check_user?(user)
      template =requester_template
    else
       d_template = dynamic_notification_templates.requester_template.active.for_language(user.language).first
       d_template ? d_template.description : requester_template
    end     
  end  

  def self.disable_notification (account)
    Thread.current["notifications_#{account.id}"] = EmailNotification::DISABLE_NOTIFICATION  
  end

  # to mimick an import like bulk action scenario but not actually disabling any email notifications
  def self.invalid_disable!(account)
    Thread.current["notifications_#{account.id}"] = { invalid: true }
  end

  def self.enable!(account)
    Thread.current["notifications_#{account.id}"] = nil
  end

  def self.disabled?(account)
    Thread.current["notifications_#{account.id}"].present?
  end

  def self.enabled?(account)
    !disabled?(account)
  end

  #itil related methods
  def options
    val = read_attribute(:options)
    JSON.parse(val) if val.is_a?(String)
  end

  def options=(value)
    write_attribute(:options, value.blank? ? nil : value.to_json)
  end

  def cached_notification?
    EmailNotification::CACHED_NOTIFICATION_TYPES.include?(self.notification_type)
  end

  def clear_agent_notifications_cache
    return unless cached_notification?
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:agent_notification, self.account_id))
  end

  private
    #Introduced to restrict notification storm, during other helpdesks data import.
    #Notification can be disabled for requesters and ticket creation in the import thread.
    #Format to use is 
    #Thread.current[:notifications][<notification type>][:agent|:requester_notification]
    #For ex., Thread.current[:notifications][1][:requester_notification] = false
    def allowed_in_thread_local?(user_role)
      (n_hash = Thread.current["notifications_#{account_id}"]).nil? || 
        (my_hash = n_hash[notification_type]).nil? || !my_hash[user_role].eql?(false)
    end

    def set_default_version
      self.version = 2
    end

    def check_options_hash
      errors.add(:base,I18n.t("itil.email_notifications.invalid_number")) if !options['reminder'].to_i.between?(1,72)
    end

    def reminder_key_exists?
      options? && options.key?('reminder')
    end

    def subscription_state_spam_watcher_key_present?
      BaseRedis.key_exists?(Redis::RedisKeys.key(:subscription_state_spam_watcher, account.id))
    end

    def subscription_state_spam_watcher_action
      account_additional_settings = account.account_additional_settings_from_cache
      if account.subscription_payments.size == 0 && (!account_additional_settings.additional_settings.key?(:auto_collection) || account_additional_settings.additional_settings[:auto_collection] == "on")
        Rails.logger.info "[SumoLogic Automation] Block outgoing emails for account - #{account.id} due to subscription state change without payment"
        return if EnvHelper.ci?
        BaseRedis::SpamWatcher.sadd(Redis::RedisKeys::SPAM_EMAIL_ACCOUNTS, account.id)
        # Notify devops about this block account email outgoing
        subject = "FS : Email outgoing blocked due to suspicious state change : #{account.id} : #{account.full_domain}"
        content = "Account(#{account.id}) #{account.full_domain} state is changed to active without any subscription payments. Blocked outgoing emails for the account."
        CustomMailer.post(to: Helpdesk::EMAIL[:devops_email], subject: subject, content: content).deliver_custom
      else
        BaseRedis.del(Redis::RedisKeys.key(:subscription_state_spam_watcher, account.id))
      end
    end
end
