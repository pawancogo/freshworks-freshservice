# encoding: utf-8

class Helpdesk::Ticket < ApplicationRecord

  self.primary_key = :id

  include Ticket::TicketModelExtension
  include ::Ticket::TicketField::TicketStatus
  include Helpdesk::TagMethods
  include ParserUtil
  include Itil::ApprovalHelperMethods
  include BusinessRulesObserver
  include Mobile::Actions::Ticket
  include Search::ElasticSearchIndex
  # include Va::Observer::Util - included in below include
  include Va::Observer::TicketObserverUtil
  include ApiWebhooks::Methods
  include Redis::RedisKeys
  include Redis::TicketsRedis
  include Redis::ReportsRedis
  include Redis::OthersRedis
  include Reports::TicketStats
  include ::Ticket::TicketsHelperMethods
  include ActionView::Helpers::TranslationHelper
  include Ticket::TicketActivities, Ticket::TicketCustomFields, Ticket::TicketNotifications
  include Helpdesk::Services::Ticket
  include Workspace::Migration::TicketDataMigrationService
  include BusinessHoursCalculation
  include ::UtilityConcerns::CentralService
  include ItilWebhook::WebhookCentralConcern
  include AnalyticsSync
  include Enrichment::Constant
  include Marketplace::DataApiConcern
  include MicrosoftteamsNotificationMethods::TicketNotifications
  include ServiceBot::Notifications::Ticket
  include ServiceBot::AiAgent::A3ConversationResolver
  include Va::Observer::CommonWorkflowUtil
  include Itil::MultiselectMethods
  include ApiSlaSummaryMethods
  include Itil::LookupMethods
  include Itil::NonFilterableFieldMethods
  include Ocs::EscalationPolicyTicketMethods
  include Ticket::PostIncidentReport::TicketExtensionMethods
  include Communication::TicketExtensionMethods
  include StatusPage::TicketMethods
  include Workload::ResourceCalendarConcern
  include Workload::StatusCategoryConcern
  include Itil::TaskChangeIntegrationMethods
  include Workspace::NonArchivedScope
  include Portal::WorkspaceScope
  include ::InstanceManagementConcerns::FairUsagePolicy
  include ::SearchConcerns::Esv2CentralSync
  include Helpdesk::ConversationStoreTicket
  include TimeTracking::Actions::TimeEntryActions
  include ::PolicyConcerns::Xla

  self.table_name =  :helpdesk_tickets
  
  serialize :cc_email

  alias_attribute :department_id, :department_id_value
  
  concerned_with :associations, :validations, :callbacks, :itil_associations, :itil_ticket, :rabbitmq, :esv2_methods, :permissions, :central_v2_methods, :count_es_methods, :major_incident
    
  include ::Helpdesk::Ticket::Associations
  include ::Helpdesk::Ticket::Validations
  include ::Helpdesk::Ticket::Callbacks

  include RabbitMq::Publisher
  include Enrichment::Constant
  include Itil::LookupMethods
  include Itil::TaskUpdatesForOlaConcern

  include ::Helpdesk::Ticket::ItilAssociations
  include ::Helpdesk::Ticket::ItilTicket
  include ::Helpdesk::Ticket::Rabbitmq
  include ::Helpdesk::Ticket::Esv2Methods
  include ::Helpdesk::Ticket::Permissions
  include ::Helpdesk::Ticket::CentralV2Methods
  include ::Helpdesk::Ticket::CountEsMethods
  include ::Helpdesk::Ticket::MajorIncident


  include Workflow::Inherits::HasWorkflow
  include Va::Observer::TicketWorkflowUtil
  include ::GamificationConcerns::Quest
  include ::GamificationConcerns::Score
  include ::InfraConcerns::BigBrother
  include ::SearchConcerns::EsIndex
  include UseIndex
  extend Helpdesk::ConversationsUtility
  def _bb_user_id
    requester_id
  end
  #by Shan temp
  attr_accessor :email, :name, :custom_field, :customizer, :nscname, :external_id, :phone, :send_and_set, 
                :requester_name, :meta_data, :disable_observer, :highlight_subject, :highlight_description,
                :escape_liquid_attributes, :description_changed, :note_observer_changes, :skip_closure_rules,
                :fd_ticket_id, :freddy_trace_id, :freddy_message_id, :is_helpful, :event_source, :sync_wlm, :conversation_id,
                :skip_eob_eof_status_update, :ws_migration_cache, :workflow_approval_info, :approval_meta_info, :initiated_by, :assigned_via_route_service, :skip_survey_notification,
                :requester_portal_selection, :portal_access_error

  attr_writer :planned_start_date_date, :planned_start_date_time, :planned_end_date_date, :planned_end_date_time

  scope :created_at_inside, lambda { |start, stop|
    where([" helpdesk_tickets.created_at >= ? and helpdesk_tickets.created_at <= ?", start, stop])
  }
  
  scope :resolved_at_inside, lambda { |start, stop|
    where([%( helpdesk_ticket_states.resolved_at >= ? and helpdesk_ticket_states.resolved_at <= ?), start, stop])
    .joins([:ticket_states,:requester])
  }

  scope :pending, -> { where(status: PENDING) }

  scope :resolved_and_closed_tickets, -> { where(status: RESOLVED_STATUSES) }
  scope :user_open_tickets, lambda { |user| 
    where(status: [OPEN], requester_id: user.id)
  }
  
  scope :resolved_on_time, -> {
    where(["helpdesk_tickets.due_by >  helpdesk_ticket_states.resolved_at"])
    .joins(%(INNER JOIN helpdesk_ticket_states on 
      helpdesk_tickets.id = helpdesk_ticket_states.ticket_id and 
      helpdesk_tickets.account_id = helpdesk_ticket_states.account_id))
  }
   
  scope :first_call_resolution, -> {
    where(["(helpdesk_ticket_states.resolved_at is not null)  and  helpdesk_ticket_states.inbound_count = 1"])
    .joins(%(INNER JOIN helpdesk_ticket_states on 
      helpdesk_tickets.id = helpdesk_ticket_states.ticket_id and 
      helpdesk_tickets.account_id = helpdesk_ticket_states.account_id))
  }
        
  scope :newest, lambda { |num| 
    limit(num).order('created_at DESC') 
  }
  
  scope :updated_in, lambda { |duration| 
    where(["helpdesk_tickets.updated_at > ?", duration])
  }
  
  scope :created_in, lambda { |duration| 
    where(["helpdesk_tickets.created_at > ?", duration])
  }
 
  scope :visible, -> { where(["spam=? AND helpdesk_tickets.deleted=? AND status > 0", false, false]) } 
  scope :active, -> { where(deleted: false) }
  scope :unresolved, -> { where(["status not in (#{RESOLVED}, #{CLOSED})"]) }
  scope :resolved, -> { where(["status in (#{RESOLVED}, #{CLOSED})"]) }
  scope :not_closed, -> { where().not(status: CLOSED) }
  scope :assigned_to, lambda { |agent|
    where(["responder_id=?", agent.id])
  }
  scope :requester_active, lambda { |user| 
    where([ "requester_id=? ", user.id ]).order('created_at DESC') 
  }
  scope :requester_completed, lambda { |user| 
    where(["requester_id=? and status in (#{RESOLVED}, #{CLOSED})", user.id ]) 
  }
 
  scope :latest_tickets, lambda {|updated_at| 
    where(["helpdesk_tickets.updated_at > ?", updated_at])
  }

  scope :with_tag_names, lambda { |tag_names|
    select("helpdesk_tickets.id")
    .where(["helpdesk_tags.name in (?)",tag_names])
    .joins(:tags)
  }
              
  scope :spam_created_in, lambda { |user| 
    where([ "helpdesk_tickets.created_at > ? and helpdesk_tickets.spam = true and requester_id = ?",
      user.deleted_at, user.id ])
    }

  scope :with_display_id, lambda { |search_string|
    where(["helpdesk_tickets.display_id like ? and helpdesk_tickets.deleted is false","#{search_string}%" ])
    .includes(:requester).order('helpdesk_tickets.display_id').limit(1000)
  }

  scope :with_requester, lambda { |search_string|
    select("helpdesk_tickets.*, users.name as requester_name")
    .where(["users.name like ? and helpdesk_tickets.deleted is false","%#{search_string}%" ])
    .joins(%(INNER JOIN users ON users.id = helpdesk_tickets.requester_id and 
      users.account_id = helpdesk_tickets.account_id and users.deleted = false))
    .order("helpdesk_tickets.status, helpdesk_tickets.created_at DESC").limit(1000)
  }

  scope :planned, -> {
    joins(:schema_less_ticket).where(helpdesk_schema_less_tickets: { Helpdesk::SchemaLessTicket.planned_column => true })
  }

  scope :unplanned, -> {
    joins(:schema_less_ticket).where(helpdesk_schema_less_tickets: { Helpdesk::SchemaLessTicket.planned_column => false })
  }

  scope :open_visible_tickets, -> {
    where(status: OPEN, spam: false, deleted: false)
  }

  scope :high_or_urgent_priority, -> {
    where(priority: [PRIORITY_KEYS_BY_TOKEN[:high], PRIORITY_KEYS_BY_TOKEN[:urgent]])
  }

  scope :with_impacted_services, lambda { |item_ids|
    joins('INNER JOIN cmdb_requests on cmdb_requests.account_id = helpdesk_tickets.account_id and cmdb_requests.requestable_id = helpdesk_tickets.id and cmdb_requests.requestable_type = "Helpdesk::Ticket"')
    .where('cmdb_requests.item_type' => Cmdb::Request::ITEM_TYPE[:cmdb_service], 'cmdb_requests.item_id' => item_ids)
  }

  scope :with_impacted_itam_services, lambda { |item_ids|
    joins('INNER JOIN device42_cmdb_requests on device42_cmdb_requests.account_id = helpdesk_tickets.account_id and device42_cmdb_requests.requestable_id = helpdesk_tickets.id and device42_cmdb_requests.requestable_type = "Helpdesk::Ticket"')
      .where('device42_cmdb_requests.item_type' => Itam::Cmdb::Request::ITEM_TYPE[:business_services], 'device42_cmdb_requests.item_id' => item_ids)
  }

  scope :with_ticket_summary, -> {
    joins(:schema_less_ticket)
    .where("helpdesk_schema_less_tickets.text_tc04 LIKE ? AND helpdesk_schema_less_tickets.text_tc03 IS NOT NULL", '%summary_info%')
  }

  scope :with_conversations, lambda { |count|
    joins(:notes)
     .where(notes: { deleted: false })
     .group('helpdesk_tickets.id')
     .having('COUNT(*) > ?', count)
  }

  scope :with_resolution_notes, lambda { |user|
    joins(:resolution_notes)
    .where("helpdesk_resolution_notes.user_id = ?", user.id)
  }

  scope :with_reply_suggester, -> {
    joins(:schema_less_ticket)
     .where("helpdesk_schema_less_tickets.text_tc04 LIKE ?", '%response_suggestion_info%')
  }

  scope :request_type_tickets, lambda {
    where(ticket_type: TicketConstants::SR_TYPES_BY_NAME.keys)
  }

  scope :major_incidents, -> { where(ticket_type: TicketConstants::MAJOR_INCIDENT) }

  after_commit :create_calendar_event, on: :create, if: :owner_id
  after_commit :update_calendar_event, on: :update, unless: :deleted
  after_commit :delete_calendar_event, on: :update, if: :deleted
  after_commit :update_req_status, on: :update, if: -> { !skip_eob_eof_status_update && (@model_changes.key?(:status) || @model_changes.key?(:deleted) || restored_now?) }
  after_destroy :destroy_survey_results

  class << self # Class Methods

    def find_by_param(token, account)
      where(display_id: token, account_id: account.id).first
    end

    def extract_id_token(text, delimeter)
      pieces = text.match(Regexp.new("\\[\\#{delimeter}#{id_prefix_text}([0-9]*)\\]"))
      pieces && pieces[2]
    end

    def id_prefix_text
      '(INC|SR|ALT|CASE|QUERY|ISSUE|REQ)-'
    end

    def search_display(ticket)
      "#{ticket.subject} (##{ticket.display_id})"
    end

    def default_cc_hash
      { cc_emails: [], fwd_emails: [], reply_cc: [], tkt_cc: [] , tkt_bcc: []}
    end

    def find_all_by_param(tokens)
      where(display_id: tokens)
    end

    def as_blueprint(options = {})
      blueprint.render_as_json(where(nil), options)
    end

    def mark_as_trash!(display_ids = nil)
      Helpdesk::SchemaLessTicket.deleted_tickets(display_ids).update_all(Helpdesk::SchemaLessTicket.trashed_column => true)
    end
  end

  [:ticket, :summary, :resolution].each do |lang_type|
    define_method("update_#{lang_type}_lang") do |value|
      schema_less_ticket.detected_languages = schema_less_ticket.detected_languages.merge(lang_type => value)
      schema_less_ticket.save
    end
    define_method("#{lang_type}_lang") do
      schema_less_ticket.detected_languages[lang_type]
    end
  end

  def ticket_lang_change
    return nil unless account.ai_copilot_translation_ux_improvements?

    change = schema_less_ticket.detected_languages_change
    ticket_change = change.is_a?(Hash) ? (change[:ticket] || change['ticket']) : nil
    ticket_change&.dig(:current_lang) || ticket_change&.dig('current_lang') # current_lang = manual correction; fallback for legacy from_language
  end

  # used in support Custom Translate by default in CustomLocaleExtractor
  def custom_translatable?
    true
  end

  def build_ticket_body(...)
     super(...)
     self.description_changed = true if (ticket_body && (ticket_body.description || ticket_body.description_html))
  end

  def build_tkt_and_othr_assns
    self.build_flexifield
    build_ticket_additional_data
    build_non_filterable_data
    build_multi_select_values(multi_dropdown_data: {})
    self.ff_def = Account.current.flexi_field_defs.first.id
    self.build_ticket_body
  end

  def load_linked_attachments(attachable_type, requested_item_ids)
    query = linked_attachments
      .where(attachable_type: attachable_type) # TODO: attachable type params should replace Helpdesk::Note by Catalog::RequestedDocument during esm_doc_list_view_m1 cleanup
      .or(linked_attachments.where(attachable_type: 'Catalog::RequestedItem', attachable_id: requested_item_ids))

    query = query.or(linked_attachments.where(attachable_type: 'Catalog::RequestedDocument')) if Account.current.esm_doc_list_view_m1?
    query
  end
 
  def workflow_event
    schema_less_ticket.workflow_event
  end

  def associated_journey
    @associated_journey ||= begin
      journey = JourneyService::Utils.associated_journey(self)
      # Will do the cleanup of OR(||) block in next PR, added for the backward compability
      journey&.dig(:journey_request, :journey_id).presence || journey&.dig(:journey_request, :journey_config_id)
    end
  end

  def business_hour
    schema_less_ticket.business_hour || Group.default_business_calendar(group)
  end

  def source_portal
    @source_portal ||= Portal.find_by(id: source_portal_id) if source_portal_id.present?
  end

  def source_portal_name
    source_portal&.name
  end

  def to_param 
    display_id ? display_id.to_s : nil
  end 

  def split_ticket_properties= args
    @split_ticket_properties = {is_split_ticket: args[:is_split_ticket]}
    @split_ticket_properties.update({
      id: args[:ticket][:id],
      name: args[:ticket][:name]
    })
  end

  def merge_ticket_properties= args
    @merge_ticket_properties ||= {is_target_ticket: args[:is_target_ticket]}
    @merge_ticket_properties[:tickets] = [] unless @merge_ticket_properties.has_key?(:tickets)
    @merge_ticket_properties[:tickets].push ({
      id: args[:ticket][:id],
      name: args[:ticket][:name],
      human_display_id: args[:ticket][:human_display_id]
    })
  end

  def freshness #Need to clean it up later.. by Shan
    responder ? :reply : :new
  end

  def ams_ticket?
    (incident? || major_incident?) && (source_alert? || Account.current.itom_dis_alert_inc?)
  end

  # only if INC/MI has source as alerts, invoke AMS to get primary_alert
  def primary_alert
    @primary_alert ||= ams_ticket? ? Ams::TicketService.new(incident_id: display_id).primary_alert : Ams::Alert.instance
  end

  def status=(val)
    self[:status] = (Helpdesk::TicketStatus.status_keys_by_name(account)[val] unless account.nil?) || val
  end

  def requester_status_name
    Helpdesk::TicketStatus.translate_status_name(ticket_status, "customer_display_name")
  end

  def requester_status_hash
    { id: status, name: requester_status_name }
  end

  def priority=(val)
    self[:priority] = PRIORITY_KEYS_BY_TOKEN[val] || val
  end
  
  def priority_key
    PRIORITY_TOKEN_BY_KEY[priority]
  end

  def populate_access_token #for generating access_token for old tickets
    schema_less_ticket.update_access_token
  end

  def wf_department_head
    # Return User object when called from object evaluator, otherwise return ID for other workflow behaviors
    if Thread.current[:object_evaluator_context]
      department&.head
    else
      department&.head_id
    end
  end

  def wf_reporting_manager
    # Return User object when called from object evaluator, otherwise return ID for other workflow behaviors
    if Thread.current[:object_evaluator_context]
      actual_requester&.reporting_manager
    else
      actual_requester&.reporting_manager_id
    end
  end

  def wf_requester_responded_at
    requester_responded_at
  end

  def wf_agent_responded_at
    agent_responded_at
  end

  def update_req_status
    return if minor_ticket?
    if onboarding_request.present?
      onboarding_request.status = FormService::EmpOnboardingConstants::STATUS[:in_progress]
      onboarding_request.status = FormService::EmpOnboardingConstants::STATUS[:closed] if RESOLVED_STATUSES.include?(status)
      onboarding_request.status = FormService::EmpOnboardingConstants::STATUS[:cancelled] if deleted_now?
      onboarding_request.save!
    elsif offboarding_request.present?
      offboarding_request.status = Offboarding::Constants::STATUS[:in_progress]
      offboarding_request.status = Offboarding::Constants::STATUS[:closed] if RESOLVED_STATUSES.include?(status)
      offboarding_request.status = Offboarding::Constants::STATUS[:cancelled] if deleted_now?
      offboarding_request.save!
    end
  end

  def hours_since_custom_status # used in supervisor time based custom statuses
    status_updated_at
  end

  def source=(val)
    self[:source] = SOURCE_KEYS_BY_TOKEN[val] || val
  end

  def source_name #Custom Source Change:: Previosuly handled translated name for default sources
    Helpdesk::TicketSource.sources_key_by_name(account)[source]
  end

  def nickname
    subject
  end

  def resolution_sla_violated?
    due_by.present? && ((ticket_states.resolved_at || Time.zone.now) > due_by)
  end

  def chat?
    source == SOURCE_KEYS_BY_TOKEN[:chat]
  end

  def onboarding?
    source == SOURCE_KEYS_BY_TOKEN[:onboarding]
  end

  def offboarding?
    source == SOURCE_KEYS_BY_TOKEN[:offboarding]
  end

  def source_alert?
    source == SOURCE_KEYS_BY_TOKEN[:alerts]
  end

  def not_editable?
    requester and !requester_has_email? and !requester_has_phone?
  end
  
  def requester_has_email?
    requester and requester.email.present? and !requester.system_user?
  end

  def requester_has_phone?
    requester and requester.phone.present?
  end

  def requester_has_phone?
    requester.phone.present?
  end

  def encode_display_id
    "[#{ticket_id_delimiter}#{human_display_id}]"
  end

  def generated_freddy_response
    cache_response = fetch_cache_response
    return unless valid_cache?(cache_response)
    JSON.parse(cache_response)
  end

  def valid_cache?(cache_response)
    cache_response && valid_articles?(cache_response)
  end

  def valid_articles?(cache_response)
    cache_article_ids = extract_article_ids(cache_response)
    valid_articles = fetch_valid_articles(cache_article_ids)
    return true if valid_articles.size == cache_article_ids.size
    clear_cache_response
    false
  end

  def extract_article_ids(cache_response)
    return [] if cache_response.blank?
    parsed_response = JSON.parse(cache_response).dig('articles_used')
    parsed_response ? parsed_response.map { |article| article['id'].to_i } : []
  end

  def fetch_valid_articles(article_ids)
    Account.current.solution_articles.where(id: article_ids, workspace_id: workspace_id)
  end

  def clear_cache_response
    $redis_others.del(response_suggester_key)
  end

  def fetch_cache_response
    target_lang = Ticket::FreddyTicketConstants.target_language(I18n.locale.to_s)
    BaseRedis.get_full_hash(response_suggester_key)[target_lang]
  end

  def response_suggester_key
    Ticket::FreddyTicketConstants::REDIS_KEYS[:response_suggester] % { account_id: Account.current.id, ticket_display_id: display_id, user_id: User.current.id }
  end

  def conversation(page = nil, no_of_records = 5, includes=[])
    notes.visible.exclude_source('meta').newest_first.includes(includes).paginate(:page => page, :per_page => no_of_records)
  end

  def conversation_since(since_id)
    notes.visible.exclude_source('meta').newest_first.since(since_id)
  end
 
  def conversation_before(before_id,incl,no_of_records,offset=nil)
    includes=[:survey_result, :user, :attachments, :schema_less_note, :cloud_files]
    includes << incl
    return notes.visible.exclude_source('meta').newest_first.offset(offset)
                .includes(includes).limit(no_of_records) if offset.present?
    notes.visible.exclude_source('meta').newest_first.before(before_id).includes(includes).all
  end

  def conversation_count(page = nil, no_of_records = 5)
    notes.visible.exclude_source('meta').size
  end

  def time_tracked
    return tt_time_tracked if Account.current.advanced_time_tracking?
    time_spent = 0
    time_sheets.each do |entry|
      time_spent += entry.running_time
    end
    time_spent
  end

  def timer_active_agents
    time_sheets.timer_active.map(&:user_id)
  end

  def time_tracked_hours
    hhmm(time_tracked)
  end

  def first_res_time_bhrs
    hhmm(self.first_resp_time_by_bhrs)
  end

  def resolution_time_bhrs
    hhmm(self.resolution_time_by_bhrs)
  end

  def hhmm(seconds)
    seconds = 0 if seconds.nil?
    hh = (seconds/3600).to_i
    mm = ((seconds % 3600) / 60).to_i
    ss = (seconds % 60).to_i
    "#{hh.to_s.rjust(2,'0')}:#{mm.to_s.rjust(2,'0')}:#{ss.to_s.rjust(2,'0')}"
  end

  def train(category)
    self[:trained] = true
    self[:spam] = (category == :spam)
  end

  def set_time_zone
    return set_account_time_zone unless account.features_included?(:multiple_business_hours)
    if self.group.nil? || self.group.business_calendar.nil?
      set_account_time_zone
    else
      Time.zone = self.group.business_calendar.time_zone
    end
  end
    
  def out_of_office?
    TicketConstants::OUT_OF_OFF_SUBJECTS.any? { |s| subject.downcase.include?(s) }
  end
  
  def included_in_fwd_emails?(from_email)
    (cc_email_hash) and  (cc_email_hash[:fwd_emails].any? {|email| email.include?(from_email) }) 
  end
  
  def included_in_cc?(from_email)
    (cc_email_hash) and  ((cc_email_hash[:cc_emails]&.any? {|email| email.include?(from_email.downcase) }) or 
                     (cc_email_hash[:fwd_emails]&.any? {|email| email.include?(from_email.downcase) }) or
                     included_in_to_emails?(from_email))
  end

  def included_in_to_emails?(from_email)
    (self.to_emails || []).select{|email_id| email_id.downcase.include?(from_email.downcase) }.present?
  end

  def included_in_private_note_emails?(from_email)
    (cc_email_hash) and (cc_email_hash[:pvt_cc_emails]&.any? { |email| email.include?(from_email.downcase) })
  end

  def ticket_id_delimiter
    delimiter = account.ticket_id_delimiter
    delimiter = delimiter.blank? ? '#' : delimiter
  end
  
  def to_s
    begin
    "#{subject} (##{human_display_id})"
    rescue ActiveRecord::MissingAttributeError
      "#{id}"
    end
  end
  
  def reply_email_config
    WorkspaceStrategies::Helpers::EmailConfig.fetch('reply_email_config', self)
  end
  
  def friendly_reply_email
    email_config ? email_config.friendly_email : workspace.default_friendly_email
  end

  def friendly_reply_email_personalize(user_name)
    email_config ? email_config.friendly_email_personalize(user_name) : workspace.default_friendly_email_personalize(user_name)
  end
  
  def reply_email
    email_config ? email_config.reply_email : workspace.default_email
  end
  
  def reply_name
    email_config ? email_config.name : workspace.primary_email_config.name
  end

  #Some hackish things for virtual agent rules.
  def tag_names
    tags.collect { |tag| tag.name }
  end

  def ticket_tags
    tag_names.join(',')
  end

  def recent_survey
    WorkspaceStrategies::Helpers::Ticket.fetch(:survey_results, self).recently_rated.last
  end

  def ticket_survey_results
    recent_survey.feedback_text if recent_survey
  end

  def subject_or_description
    [subject, description]
  end
  
  def from_email
    (sender_email.present? && requester.emails.include?(sender_email)) ? sender_email : requester.email
  end

  def ticlet_cc
    cc_email.nil? ? [] : (cc_email[:tkt_cc] || cc_email[:cc_emails])
  end

  alias_method :ticket_cc, :ticlet_cc

  def cc_emails
    (cc_email || {})[:cc_emails]
  end

  def dropped_cc_emails
    (cc_email || {})[:dropped_cc_emails]
  end

  def cc_emails_hash
    return if cc_emails.blank?
    cc_users_hash
  end

  def ticket_sharers_hash
    UserBlueprint.render_as_hash(sharers_list, view: :sharer_fields, cc_emails: cc_emails)
  end

  def ticket_cc_emails
    cc_email[:cc_emails].join(',') if cc_email.present? && cc_email[:cc_emails].present?
  end
  
  def contact_name
    requester.name if requester
  end
  
  def last_interaction  
    notes.visible.newest_first.exclude_source("feedback").exclude_source("meta").exclude_source("forward_email").first.try(:body)
  end

  def fetch_latest_notes(count = TicketConstants::RECENT_NOTES_COUNT)
    notes.exclude_source('meta').last(count)
  end

  #To use liquid template...
  #Might be darn expensive db queries, need to revisit - shan.
  def to_liquid
    @helpdek_ticket_drop ||= ::Ticket::TicketDrop.new self    
  end

  def url_protocol
    if self.department && self.department.portal_url
      self.department.portal.ssl_enabled? ? 'https' : 'http'
    else
      account.url_protocol
    end
  end

  def description
    (ticket_body && ticket_body.description) || "" #I18n.t('not_given')
  end

  def description_html
    (ticket_body && ticket_body.description_html) || "" #"<div>#{I18n.t('not_given')}</div>"
  end

  def description_with_attachments(include_access_token: false, resolved_portal: nil)
    ticket_attachments = attachments + requested_item_attachments
    return description_html if ticket_attachments.empty?

    "#{description_html}\n\nTicket attachments:\n#{liquidize_attachments(ticket_attachments, include_access_token: include_access_token, resolved_portal: resolved_portal)}\n"
  end

  def liquidize_attachments(attachments, include_access_token: false, resolved_portal: nil)
    attachments.each.with_index.map do |a, i|
      url_hash = {
        host: resolved_portal&.host || portal_host,
        protocol: resolved_portal&.url_protocol || url_protocol
      }
      url_hash[:access_token] = access_token if include_access_token

      url = Rails.application.routes.url_helpers.helpdesk_attachment_url(a, url_hash)
      "#{i + 1}. <a href='#{url}'>#{a.content_file_name}</a>"
    end.join("<br />")
  end

  def agent_performed?(user)
     user.agent? && !agent_as_requester?(user.id)
   end

   def customer_performed?(user)
     user.customer? || agent_as_requester?(user.id)
  end
  def agent_as_requester?(user_id)
    requester_id == user_id && requester.agent?
  end

  def latest_public_comment
    notes.visible.public_notes.newest_first.first
  end

  def latest_private_comment
    notes.visible.private_notes.newest_first.first
  end

  def public_notes_without_meta
    public_notes.exclude_source('meta')
  end

  def public_notes_support_portal
    return notes.visible.where(private: false).or(notes.visible.where("(private = ? OR source = ?) AND JSON_CONTAINS(meta_info->'$.to_cc_bcc_ids', CAST(? AS JSON))", true, Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['forward_email'], User.current.id))

  end

  def public_notes_without_meta_count
    public_notes_support_portal.size
  end

  def conversation_without_meta_count
    notes.visible.exclude_source('meta').size
  end

  def liquidize_comment(comm, resolved_portal: nil)
    if comm
      c_descr = "#{comm.user ? comm.user.name : 'System'} : #{comm.body_html}"
      all_attachments = comm.all_attachments
      unless all_attachments.empty?
        c_descr = "#{c_descr}\n\nAttachments :\n#{liquidize_attachments(all_attachments, resolved_portal: resolved_portal)}\n"
      end
      c_descr
    end
  end
  #Liquid ends here
  
  def respond_to?(attribute, include_private=false)
    return false if respond_to_overrides(attribute)
    return true if super(attribute, include_private) || ticket_states.respond_to?(attribute)
    attribute = attribute.to_s.chomp('=').chomp('?')
    ActiveRecord::Associations::Preloader.new(records: Array(self), associations: {workspace: :flexifield_def_entries}).call
    # Excluding archived fields here to handle respond_to? from rule engine
    (fields_aliases.include?(attribute) || (all_ticket_field_names.include?(attribute))) && !Workspace.current_workspace(workspace_id).memoized_archived_ticket_fields.key?(attribute)
  end

  def method_missing(method, *args, &block)
    begin
      super
    rescue NoMethodError, NameError => e
      return ticket_states.send(method) if ticket_states.respond_to?(method)
      return custom_field_attribute(method, args) if fields_aliases.include?(method.to_s.chomp('=').chomp('?'))
      return custom_field_attribute(method, args) if global_field_values.with_indifferent_access.key?(method.to_s.chomp('=').chomp('?'))
      raise e
    end
  end

  def requester_name
    requester&.name || requester_info
  end

  def owner_id
    responder_id
  end

  def requester_summary
    requester_id ? { id: requester_id, name: requester.try(:name), email: requester.try(:email) } : nil
  end

  def responder_summary
    responder_id ? { id: responder_id, name: responder.try(:name), email: responder.try(:email) } : nil
  end

  def need_attention
    active? and ticket_states.need_attention
  end

  def created_by_name
    created_by_details&.deactivated_name
  end
  alias_method :created_by_user_name, :created_by_name

  def created_by
    created_by_details&.id
  end

  def send_to_esv2(force_count_write = true)
    super(force_count_write)
  end

  def es_force_count_write?
    true
  end

  def as_json(options = {}, deep=true)#TODO-RAILS3
    return super(options) unless options[:tailored_json].blank?
    options[:methods] = methods_for_as_json unless options.has_key?(:methods)
    unless options[:basic].blank? # basic prop is made sure to be set to true from controllers always.
      options[:only] = [:display_id,:subject,:deleted]
      json_hsh = super options
      return json_hsh
    end
    if deep
      options[:methods].push(:attachments)
      options[:methods].push(:notes)
      options[:include] = options[:include] || {}
      options[:include][:tags] = {:only => [:name]} if options[:include].is_a? Hash
    end
    options[:except] = excluded_methods
    json_hash = super options.merge(:root => 'helpdesk_ticket')
    json_hash['helpdesk_ticket']['custom_field'] = custom_field_via_cache
    json_hash
  end

  def as_blueprint(options = {})
    ::Ticket::TicketBlueprint.render_as_json(self, options)
  end

  def to_xml(options = {})
    options[:indent] ||= 2
    xml = options[:builder] ||= ::Builder::XmlMarkup.new(:indent => options[:indent])
    xml.instruct! unless options[:skip_instruct]

    unless options[:basic].blank? #to give only the basic properties[basic prop set from 
      return super(:builder =>xml,:skip_instruct => true,:only =>[:display_id,:subject,:deleted],
          :methods=>[:status_name, :requester_status_name, :priority_name, :department_name, :source_name, :requester_name,:responder_name])
    end
    ticket_attributes = [:notes,:attachments]
    ticket_attributes = {:attachments => {},:tags=> {:only => [:name]}}
    ticket_attributes = [] if options[:shallow]
    super(:builder => xml, :root => "helpdesk-ticket", :skip_instruct => true,:include => ticket_attributes, :except => [:account_id,:import_id], 
      :methods=>included_methods) do |xml|
      if account.agent_skills_configured?
        skill_name_value = skill_id.present? ? options[:preloaded_skills][skill_id]&.dig(:name) : nil
        xml.tag!('skill', skill_name_value)
      end
      if options[:recent_notes] # Fetching latest 500 Notes to optimise Account-Export
        recent_notes = fetch_latest_notes(options[:recent_notes])
        recent_notes.to_xml(builder: xml, skip_instruct: true)
      else
        self.notes.exclude_source('meta').find_in_batches(:batch_size => 300) do |notes|
            notes.to_xml(:builder => xml,:skip_instruct => true)
        end
      end
      xml.to_emails do
        self.to_emails.each do |emails|
          xml.tag!(:to_email,emails)
        end
      end
      xml.custom_field do
        Workspace.current_workspace(workspace_id).ticket_fields.all_custom_fields.each do |field|
          begin
            value = custom_field_value(field.name, :value_as_str)
            xml.tag!(field.name.gsub(/[^0-9A-Za-z_]/, ''), value) unless value.blank?

           if(field.field_type == "nested_field")
              field.nested_ticket_fields.each do |nested_field|
                nested_field_value = send(nested_field.name)
                xml.tag!(nested_field.name.gsub(/[^0-9A-Za-z_]/, ''), nested_field_value) unless nested_field_value.blank?
              end
           end

         rescue
           end 
        end
      end
     end
  end

  def portal
    WorkspaceStrategies::Helpers::Ticket.fetch('portal', self)
  end
  
  def portal_host(request_host = nil)
    if ::Account.current.multiple_portals_itsm_enabled?
      return request_host if request_host.present?
      workspace_based_portal = ::Email::PortalResolver.resolve(resolution_type: :workspace, workspace: workspace)
      return workspace_based_portal.host if workspace_based_portal.present?
    end
    portal.portal_url.presence || Account.current.full_domain
  end

  # dead code
  def solution_article_host article
    account.host
  end
  
  def portal_name
    account.portal_name
  end
  
  def support_path
    Rails.application.routes.url_helpers.support_tickets_path(:host => portal_url)
  end

  def helpdesk_url
    Rails.application.routes.url_helpers.helpdesk_ticket_url(self, host: Account.current.host, protocol: 'https')
  end

  def agent_name(no_agent: 'admin.skills.index.no_agent_label')
    responder&.name || I18n.t(no_agent)
  end

  def responder_title
    responder.nil? ? '' : responder.job_title
  end

  def requester_avatar
    requester&.avatar_url_with_expiry(:thumb) || ''
  end

  def responder_avatar
    responder&.avatar_url_with_expiry(:thumb) || ''
  end

  def workspace_name
    workspace.try(:name)
  end

  def workspace_state
    I18n.t("itil.workspace.state.#{workspace.state_name}")
  end

  def cc_email_hash
    if cc_email.blank?
      Helpdesk::Ticket.default_cc_hash
    elsif cc_email.is_a?(Array)     
      {:cc_emails => cc_email, :fwd_emails => [], :reply_cc => cc_email}
    else
      cc_email
    end
  end

  def current_cc_emails
    return [] unless cc_email
    unless cc_email.is_a?(Array)
      (cc_email[:reply_cc] || cc_email[:cc_emails] || [])
    else
      cc_email
    end
  end

  def reply_to_all_emails
    emails_hash = cc_email_hash
    return [] if emails_hash.nil?
    to_emails_array = []
    cc_emails_array = emails_hash[:cc_emails].blank? ? [] : emails_hash[:cc_emails]
    ticket_to_emails = (self.to_emails || []).collect {|e| e.tr('"','').strip}
    to_emails_array = (ticket_to_emails || []).clone

    reply_to_all_emails = (cc_emails_array + to_emails_array).map{|email| parse_email(email)[:email]}.compact.uniq

    account.support_emails.each do |support_email|
      reply_to_all_emails.delete_if {|to_email| (
        (trim_trailing_characters(parse_email_text(support_email)[:email])).casecmp(trim_trailing_characters(parse_email_text(to_email.strip)[:email])) == 0) ||
        (parse_email_with_domain(to_email.strip)[:domain] == account.full_domain)
      }
    end

    reply_to_all_emails
  end  

  def selected_reply_email
    account.pass_through_enabled? ? friendly_reply_email : account.default_friendly_email
  end

  def resolved_now?
    @model_changes.key?(:status) && ((resolved? && @model_changes[:status][0] != CLOSED) || 
            (closed? && @model_changes[:status][0] != RESOLVED))
  end

  def deleted_now?
    deleted? && @model_changes.key?(:deleted) && !@model_changes[:deleted][0]
  end

  def reopened_now?
    @model_changes.key?(:status) && (active? && 
                      RESOLVED_STATUSES.include?(@model_changes[:status][0]))
  end

  def closed_to_resolved_now?
    @model_changes.key?(:status) && resolved? && @model_changes[:status][0] == CLOSED
  end

  # Checks if the ticket is being restored from trash.
  #
  # This method returns true if the ticket has been marked as deleted and its
  # previous state was `true`(in trash), indicating that it can be restored to a non-deleted
  # state(restore from trash). Otherwise, it returns false.
  #
  # @return [Boolean] true if the ticket is being restored, false otherwise.
  def restored_now?
    deleted_changed? && deleted_was
  end

  def ticket_changes
    @model_changes
  end

  def additional_data
    ticket_additional_data
  end

  # To keep flexifield & @custom_field in sync

  def custom_field(fetch_type = nil)
    # throws error in retrieve_ff_values if flexifield is nil and custom_field is not set. Hence the check
    return nil unless @custom_field || flexifield
    @custom_field ||= fetch_custom_field_values(fetch_type)
  end

  def ticket_field_values=(value_hash)
    value_hash.each do |key, value|
      begin
        if key.to_s.eql?("tags")
          self[key] = value
        elsif key.to_s.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_select_dropdown'])
          self.multi_select_fields = { key => value }
        elsif key.to_s.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup'])
          self.lookup_fields = { key => value }
        else
          safe_send("#{key}=", value)
        end
      rescue
        Rails.logger.info "Ticket field is misisng"
      end
    end
  end

  def field_value(field_name, fetch_type = nil)
    is_custom_field = field_name.to_s.start_with?(*Import::CustomField::PREFIX_KEY_FIELDS.values) || flexifield.non_flexifields?(field_name)

    if is_custom_field
      value = custom_field_value(field_name, fetch_type)
      if value.nil? && fetch_type == :id && flexifield.non_filterable_tf?(field_name)
        safe_send(field_name)
      else
        value
      end
    else
      safe_send(field_name)
    end
  end

  def get_ff_value(field_name)
    non_filterable_field = all_non_filterable_fields[field_name]
    value = get_text_and_para_field_value(non_filterable_field.prefered_ff_col) if non_filterable_field
    value || flexifield.get_ff_value(field_name)
  end

  def retrieve_ff_values
    values = flexifield.retrieve_ff_values
    values.merge!(retrieve_text_and_para_field_values)
    values
  end

  def retrieve_ff_values_via_mapping
    values = flexifield.retrieve_ff_values_via_mapping
    values.merge!(retrieve_text_and_para_field_values(exclude_archived: true))
    values
  end

  def retrieve_ff_values_via_cache(apply_translation, unescape_html = false)
    values = flexifield.retrieve_ff_values_via_cache(apply_translation, unescape_html)
    values.merge!(retrieve_text_and_para_field_values(exclude_archived: true))
    values
  end

  def read_specific_ff_values_via_cache(apply_translation, unescape_html = false)
    values = flexifield_data.read_specific_ff_values_via_cache(apply_translation, unescape_html)
    values.merge!(retrieve_text_and_para_field_values(exclude_archived: true))
    values
  end

  def custom_content_fields
    content_field = {}
    account.ticket_fields.custom_content_fields.each do |custom_field|
        content_field[custom_field.name] = custom_field.field_options["content_details"]
    end
    return content_field
  end

  def ticket_custom_date_iso_fields
    date_fields = {}
    custom_field_values = active_custom_fields_values
    account.active_ticket_fields.custom_date_fields.each do |custom_field|
      field_name = custom_field.name[0..custom_field.name.rindex('_') - 1]
      date_fields["#{field_name}_iso_#{Account.current.id}"] = custom_field_values[custom_field.name]
    end
    return date_fields
  end

  def custom_field_via_mapping
    return nil unless @custom_field || flexifield
    @custom_field ||= begin
     values = retrieve_ff_values_via_mapping
     values.merge!(multi_select_data(:value))
     values
   end
  end

  def custom_number_field_name_hash
    @custom_number_field_name_hash ||= workspace.all_ticket_custom_fields.each_with_object({}) { |f, h| h[f.name] = true if f.field_type.eql?('custom_number') }
  end

  def custom_field_mapping(type_cast_num_to_str: false, unescape_ms_field_choice: true)
    # As it is uncertain that memoized value has ms_value and lookup_value in ember format.
    @custom_field_via_cache = nil
    @multi_select_values = nil
    custom_field_via_cache(ms_value: :ember_field, lookup_value: :ember_field, unescape_ms_field_choice: unescape_ms_field_choice)&.each_with_object({}) do |(key, val), custom_fields_hash|
      # Ember can not display morethan 16 digits integer number in the UI due to browser limitation so type casting int to string.
      val = val.to_s if val && type_cast_num_to_str && custom_number_field_name_hash[key]
      custom_fields_hash[Ticket::ApiTicketHelper.display_name(key, account_id)] = val
    end
  end

  def custom_field_via_cache(apply_translation: false, load_ms: true, table_view: false, unescape_html: false, ms_value: :value, lookup_value: :id, unescape_ms_field_choice: true, local_ws_context: true, selected_columns: [])
    return nil unless @custom_field_via_cache || (Current.ff_columns.present? && flexifield_data) || flexifield
    @custom_field_via_cache ||= begin
      values = local_ws_context ? custom_field_ff_values_from_cache(apply_translation, unescape_html) : {}
      if Thread.current[:api_validation].blank?
        values.merge!(active_ticket_multiselect_fields_data(fetch_type: ms_value, table_view: table_view, unescape_html: unescape_ms_field_choice, global_context: !local_ws_context)) if load_ms
        values.merge!(active_ticket_lookup_fields_data(lookup_value, !local_ws_context, list_view: table_view, selected_columns: selected_columns))
      end
      values.merge!(global_field_values)
      values
    end
  end

  def custom_field_via_cache_for_api(apply_translation = false)
    return nil unless @custom_field_via_cache_for_api || flexifield
    # Needs to be reset because it was previously set through the custom_field_via_mapping_with_category method in the Delegator callback.
    @non_filterable_values = nil
    @custom_field_via_cache_for_api ||= begin
      values = retrieve_ff_values_via_cache(apply_translation)
      values.merge!(active_ticket_multiselect_fields_data(fetch_type: :id))
      values.merge!(active_ticket_lookup_fields_data(:id))
      values.merge!(global_field_values)
      values
    end
  end

  def custom_field_via_mapping_with_category
    #return nil if custom_field_via_mapping.nil?
    return custom_field_via_cache_for_api unless account.features_included?(:default_category)
    category_mapping = [:category,:sub_category,:item_category].inject({}) {|h,column| h[column.to_s] = read_attribute(column); h }
    custom_field_via_cache_for_api ? custom_field_via_cache_for_api.merge(category_mapping) : category_mapping
  end

  # Return custom field with label for portal. By default returns only readonly property
  def custom_field_with_label(readonly = true)
    custom_fields = {}
    workspace.optimised_ticket_fields_scoper.custom_fields.customer_visible.each do |field|
      next if readonly && field.editable_in_portal  # If readonly is true, then return only properties that are not editable in portal
      custom_fields[field.name] = {label: (field.label_in_portal).html_safe, value: get_ff_value(field.name)}
    end
    custom_fields
  end

  def custom_field= custom_field_hash
    @custom_field = @custom_field_via_cache = @custom_field_via_cache_for_api = (new_record? ? custom_field_hash : nil)
    assign_ff_values custom_field_hash, self unless new_record?
  end

  def set_ff_value ff_alias, ff_value
    @custom_field = @custom_field_via_cache = @custom_field_via_cache_for_api = @non_filterable_values = nil
    assign_ff_values({ ff_alias => ff_value }, self)
  end
  # flexifield - custom_field syncing code ends here

  def resolution_status
    return "" unless RESOLVED_STATUSES.include?(status)
    # To Maintain uniformity in analytics we are passing only english lanuage value. Don't change it to user language specific value
    resolved_at.nil? ? "" : ((resolved_at < due_by) ? "Within SLA".freeze : "SLA Violated".freeze)
  end

  def first_response_status
    # To Maintain uniformity in analytics we are passing only english lanuage value. Don't change it to user language specific value
    first_response_time.nil? ? "" : ((first_response_time < frDueBy) ? "Within SLA".freeze : "SLA Violated".freeze)
  end

  def header_info_present?
    header_info.present? && header_info[:message_ids].present?
  end

  def included_methods
    @@included_methods ||= [:status_name, :requester_status_name, :priority_name, :source_name, :department_name, :requester_name,:responder_name, 
      :assoc_problem, :assoc_change, :assoc_change_cause, :description, :description_html]

  end

  def methods_for_as_json
    array = [:description, :description_html, :status_name, :requester_status_name, :priority_name, :source_name, :requester_name, 
      :responder_name, :to_emails, :department_name, :assoc_problem_id, :assoc_change_id, :assoc_change_cause_id]
    array.push(:assoc_asset_id) if account.features_included?(:cmdb)
    array.concat([:approval_status, :approval_status_name]) if self.service_request?
    array.concat([:urgency_name, :impact_name]) if account.urgency_impact_present?
    array.concat([:resolved_at, :resolution_time_bhrs]) if account.features_included?(:ticket_api_resolved_time)
    array.concat([:planned_start_date, :planned_end_date, :planned_effort]) if account.workload_management_enabled?
    array
  end

  def excluded_methods
    excluded_methods = [:account_id,:import_id]
    excluded_methods.concat(TicketConstants::URGENCY_IMPACT) unless account.urgency_impact_present? 
    excluded_methods.concat([:category, :sub_category, :item_category]) unless account.features_included?(:default_category)
    excluded_methods
  end

  def fields_aliases
    custom_field_aliases | workspace.memoized_non_filterable_ticket_fields_by_name.keys
  end

  # Used by API v2
  def self.filter_conditions(ticket_filter = nil, current_user = nil)
    {
      default: {
        conditions: { spam: false }
      },
      spam: {
        conditions: { spam: true }
      },
      deleted: {
        conditions: { deleted: true, helpdesk_schema_less_tickets: { boolean_tc02: false } },
        joins: :schema_less_ticket
      },
      new_and_my_open: {
        conditions: { status: OPEN,  responder_id: [nil, current_user.try(:id)], spam: false }
      },
      watching: {
          :conditions => {helpdesk_subscriptions: {user_id: current_user.id}, spam: false},
          :joins => :subscriptions
      },
      requester_id: {
        conditions: { requester_id: ticket_filter.try(:requester_id), spam: false }
      },
      updated_since: {
        conditions: ['helpdesk_tickets.updated_at >= ?', ticket_filter.try(:updated_since).try(:to_time).try(:utc)]
      },
      ticket_type: {
          conditions: { ticket_type: ticket_filter.try(:type) }
      },
      requested_for_id: {
        conditions: { itil_tickets: { requested_for: ticket_filter.try(:requested_for_id) } },
        joins: :itil_ticket
      }
    }
  end

    def tag_names= tag_names_in_param
      tag_names_in_param = sanitize_tags(tag_names_in_param)
      tag_changes = self.new_record? ? create_tags(tag_names_in_param,self) : update_tags(tag_names_in_param,true,self)
      process_tag_model_changes tag_changes
    end

    def process_tag_model_changes(tag_changes)
      @model_changes ||= {}
      tag_changes.each do |key, value|
        next if value.blank?
        @model_changes[key] ||= []
        @model_changes[key] |= value
      end
      @model_changes[:ticket_tags] = [Enrichment::Constant::DONT_CARE_VALUE, tags.map(&:name)]
    end

    def ticket_responders_attributes=(arr)
      added = []
      build_ticket_responders(arr[:group_ids], :group, added)
      build_ticket_responders(arr[:user_ids], :user, added)
      process_ticket_responder_changes(added: added)
    end

    def build_ticket_responders(ids, type, change_array)
      return if ids.blank?
      ids.each do |id|
        ticket_responder = ticket_responders.build(object_id: id, object_type: type)
        change_array.push({id: id, name: ((type == :group) ? ticket_responder.group&.name : ticket_responder.user&.name), type: type.to_s})
      end
    end

  def remove_responders(responder)
    removed = []
    if(responder.nil?)
      ticket_responders.each do |responder|
        responder.mark_for_destruction!
        removed.push({id: responder.object_id, name: ((responder.object_type == "group") ? responder.group.name : responder.user.name), type: responder.object_type.downcase})
      end
    else
      responder.mark_for_destruction!
      removed.push({id: responder.id, name: responder.name, type: responder.object_type.downcase})
    end
    process_ticket_responder_changes(removed: removed)
  end

    def process_ticket_responder_changes(added: [], removed: [])
      @model_changes ||= {}
      @model_changes[:ticket_responders] = {
        added: added,
        removed: removed
      }
    end

    def system_changes= args
      if args[:automation][:type] == Va::Config::SCENARIO_AUTOMATION
        @central_changes ||= {}
        @central_changes.update({
          scenario_executed: {
            id: args[:rule][:id],
            name: args[:rule][:name]
          }
        })
        @actor = Enrichment::Actor.new({
          type: args[:automation][:type]
        })
      else
        @actor = Enrichment::Actor.new({
          type: args[:automation][:type],
          id: 0,
          name: AUTOMATION_NAME_BY_TYPES[args[:automation][:type]]
        })
      end
      @central_changes ||= {}
      @central_changes[:system_changes] ||= []
      @central_changes[:system_changes].push(args[:rule])
    end

    def add_to_model_changes changes
      @model_changes ||= {}
      @model_changes.merge!(changes)
    end

    def show_group_prediction?
      return true unless responder_id
     
      group_id = ml_tfs_attributes.dig(:fields, "group_id")
      return true unless group_id
      
      AgentGroup.where(user_id: responder_id, group_id: group_id).exists?
    end

    def show_ml_tfs?
      return false if User.current&.business_agent?
      return @show_ml_tfs if defined?(@show_ml_tfs)
      @show_ml_tfs = ml_tfs_attributes.present? && ml_tfs_attributes[:show_predicted] && self.account.tfs_enabled?
    end

    def show_prediction?
      show_ml_tfs? && !ml_tfs_attributes.key?(:toggle_prediction)
    end

    def show_ml_tfs=(value)
      ml_tfs_attributes.delete(:toggle_prediction) unless value
      ml_tfs_attributes[:show_predicted] = value
    end

    def visible?
      !(deleted? || spam?)
    end

    def module_type
      @ticket_module_type ||= self.class.name.demodulize.downcase
    end

    def fd_tkt_id
      freshdesk_ticket&.remote_integratable_id
    end

    def freshdesk_ticket
      Account.current.freshdesk_account&.integrated_resources&.find_by(local_integratable_id: id)
    end

    def update_dependendancy_tables_and_service(requester_email)
      schema_less_ticket.update_column(:string_tc03, requester_email)
      push_to_central_v2
      update_es_index(true)
    end

  def requester_customizable_default_field_value(field_type)
    TicketConstants.ticket_customizable_choices('requester_choices', field_type).detect { |f| f.last == safe_send(field_type) }.first
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def workspace_id=(value)
    ActiveRecord::Base.transaction do
      nullify_workspace_data if !new_record? && value != workspace_id # todo: global field (disabled)choice will be handled later
      write_attribute(:workspace_id, value)
      populate_access_token if WorkspaceStrategies::Helpers::Ticket.fetch('update_access_token?', self) && !new_record? && value != workspace_id_was
      tag_uses.each { |tag_use| tag_use.workspace_id = value }
    end
  end

  # update attributes only support workspace, group, agent and custom_fields for now
  def migrate(attributes, callback = true, via_tools = false)
    ActiveRecord::Base.transaction do
      self.workspace_id = attributes[:workspace_id]
      self.group_id = attributes[:group_id]
      self.responder_id = attributes[:responder_id]
      pre_migration_callbacks unless callback
      model_changes = collect_model_changes_v2 unless callback
      if attributes[:custom_field].present?
        # to convert multiselect and lookup choices from values to ids as per target workspace
        cf_attributes = ParamsHelper.convert_values_to_ids(self, attributes[:custom_field])
        ParamsHelper.convert_lookup_values_to_ids(self, cf_attributes)
        assign_ff_values(cf_attributes, self, true, false)
      end
      update_field_associations(callback)
      callback ? save!(touch: false) : update_columns(changed.index_with { |attr| send(attr) }) if changed?
      post_migration_callbacks(model_changes, via_tools) unless callback
    end
  end

  def completed?
    RESOLVED_STATUSES.include?(status)
  end

  def calendar_sync_integration_enabled?(installed_app)
    Account.current.calendar_integration? && (installed_app.configs_allow_tickets && Account.current.workload_management_enabled?)
  end

  def archive_ticket?
    false
  end

  def conversation_with_sources_included(source: nil, page: nil, per_page: 5, user: User.current)
    note_scoper(user).visible.include_source(source).newest_first.paginate(page: page, per_page: per_page)
  end

  def default_properties_hash
    workspace.all_ticket_fields_from_cache.each_with_object({}) { |field, hsh| hsh[field.field_name] = safe_send(field.field_name) if field.is_default_field? }
  end

  def email_failure?
    header_info.present? && (header_info[:email_notification_failure] || header_info[:email_conversation_failure])
  end

  def email_notification_failure?
    header_info.present? && header_info[:email_notification_failure]
  end

  def requested_catalog_items_from_non_archived_ws
    requested_catalog_items.exclude_archived_ws({ join_table: :item, association_name: 'catalog_items' })
  end

  # This method returns hierarchy values ( 0 / 1 / 2) based on the 2 factors .
  #   1. The actual hierarchy value of the ticket
  #   2. The workspace its parent ticket belongs to.
  #
  #   Eg: in case if a ticket's parent belongs to archived workspace , then it should be considered as orphan_ticket - in this case it returns hierarchy as 0 instead of 1
  def formatted_hierarchy
    minor_ticket? ? 1 : orphan_ticket? ? 0 : 2
  end

  def association_type
    hierarchy = formatted_hierarchy
    return nil if hierarchy.zero?
    hierarchy.eql?(1) ? I18n.t('ticket_templates.child') : I18n.t('ticket_templates.parent')
  end

  def summary_meta_details
    summary_user = Account.current.all_users.find_by(id: summary_info[:updated_by])
    summary_details = { created_at: parse_date_info(summary_info[:created_at]), updated_at: parse_date_info(summary_info[:updated_at]), outdated: (summary_info[:outdated] || false) }
    summary_details.merge!(updated_by: UserBlueprint.render_as_hash(summary_user, view: :summary_with_suffix_name)) if summary_user.present?
    summary_details
  end

  def resolution_notes_details
    return if resolution_notes.blank? || resolution_notes.notes_html.blank?
    resolution_details = { notes_html: resolution_notes.notes_html, created_at:  resolution_notes.created_at, updated_at: resolution_notes.updated_at}
    resolution_details.merge!(user: UserBlueprint.render_as_hash(resolution_notes.user, view: :summary_with_suffix_name)) if resolution_notes.user
    resolution_details
  end

  def support_url
    recipient_host = User.current&.portal_host
    portal_host = WorkspaceStrategies::Helpers::Ticket.fetch('portal_host', self, recipient_host)
    Rails.application.routes.url_helpers.support_ticket_url(id: display_id, host: portal_host, protocol: 'https')
  end

  def shared?
    return false if User.current.blank?

    sharer_subscriptions.exists?(user_id: User.current.id)
  end

  def acknowledged_by_id=(user_id)
    if user_id.blank?
      unacknowledge
    else
      set_first_acknowledged_user(user_id)
      assign_acknowledged_user(user_id)
    end
  end

  def acknowledged_by=(user)
    self.acknowledged_by_id = user.id
  end

  def visible_survey_results
    if User.current.privilege?(:csat_response_view, self)
      survey_results
    else
      survey_results.none
    end
  end

  private

    def default_fup_limit
      3000
    end

    def custom_field_ff_values_from_cache(apply_translation, unescape_html)
      return read_specific_ff_values_via_cache(apply_translation, unescape_html) if Current.ff_columns.present?
      retrieve_ff_values_via_cache(apply_translation, unescape_html)
    end

    def send_agent_assigned_notification?
      doer_id = Thread.current[:observer_doer_id]
      previous_changes[:responder_id] && responder && responder_id != doer_id && responder != User.current
    end

    def cc_users_hash
      return cc_emails_in_db if external_emails.blank?
      cc_emails_in_db + external_emails.map { |email| { name: nil, email: email, external: true} }
    end

    def cc_emails_in_db
      UserBlueprint.render_as_hash(cc_users, view: :user_search)
    end

    def sharers_list
      account.users.where(id: sharer_subscriptions.map(&:user_id))
    end

    def cc_users
      account.users.where(email: cc_emails)
    end

    def external_emails
      @_external_emails ||= cc_emails - cc_users.map(&:email)
    end

    def nullify_workspace_data
      nullify_workspace_fields
      nullify_email_config
      nullify_department
    end

    def nullify_workspace_fields
      nullify_archd_field_values = true
      nullify_params = workspace.all_ticket_custom_fields.each_with_object({}) do |field, hsh|
        next if WorkspaceStrategies::Helpers::Ticket.fetch('skip_field_nullification?', field)
        hsh[field.name] = (field.is_a?(Helpdesk::TicketField) && field.all_multi_select_field?) ? [] : nil
      end
      assign_ff_values(nullify_params, self, nullify_archd_field_values)
    end

    def nullify_email_config
      assign_attributes({email_config_id: nil})
    end

    def nullify_department
      WorkspaceStrategies::Helpers::Ticket.fetch('nullify_department', self)
    end

    def all_ticket_field_names
      @all_ticket_field_names ||= workspace.all_ticket_custom_fields.collect(&:name)
    end

    def note_scoper(user)
      (user.agent? && accessible_in_helpdesk?(user)) ? notes : public_notes
    end

    def set_first_acknowledged_user(user_id)
      schema_less_ticket.acknowledged_by_id = user_id if schema_less_ticket.acknowledged_by_id.blank?
    end

    def assign_acknowledged_user(user_id)
      self.responder_id = user_id if responder_id.blank?
    end

    def destroy_survey_results
      SidekiqWorker.enqueue(Csat::TicketSrCleanupWorker, { current_user_id: User.current&.id, ticket_id: id, workspace_id: workspace_id, account_id: account_id, is_archived: archive_ticket? })
    end
end
