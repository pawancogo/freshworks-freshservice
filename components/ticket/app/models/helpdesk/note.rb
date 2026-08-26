class Helpdesk::Note < ApplicationRecord
  self.primary_key= :id

  include ParserUtil
  include BusinessRulesObserver
  # include Va::Observer::Util - included in below module
  include Va::Observer::TicketObserverUtil
  include Va::Observer::CommonWorkflowUtil
  include Search::ElasticSearchIndex
  include Mobile::Actions::Note
  include Helpdesk::Services::Note
  include ApiWebhooks::Methods
  include BusinessHoursCalculation
  include Enrichment::Constant
  include ServiceBot::Notifications::Note
  include Helpdesk::QuotedTextNoteHelper
  include Helpdesk::ConversationStoreNote

  self.table_name =  :helpdesk_notes

  concerned_with :associations, :constants, :callbacks, :rabbitmq, :itil

  include ::Helpdesk::Note::Associations
  include ::Helpdesk::Note::Constants

  include ::UtilityConcerns::CentralService
  include ItilWebhook::WebhookCentralConcern
  include Redis::OthersRedis
  
  include ::Helpdesk::Note::Callbacks

  include ::RabbitMq::Publisher

  include ::Helpdesk::Note::Rabbitmq
  include ::Helpdesk::Note::Itil
  
  include ::InfraConcerns::BigBrother
  def _bb_user_id
    user_id
  end

  def _bb_extras
    ",p=#{notable_id}"
  end

  attr_accessor :nscname, :disable_observer, :send_survey, :include_surveymonkey_link, :quoted_text, :skip_automation,
    :scenario_automation, :note_observer_changes, :ms_note, :private_note_reply, :private_note_forward, :response_suggested, :acknowledgement_generated, :more_info_generated, :followup_generated, :confirm_resolution_generated, :translated_reply_content, :translation_in_progress

  delegate :workspace, :workspace_id, to: :notable

  has_many :shared_attachments, as: :shared_attachable, class_name: 'Helpdesk::SharedAttachment', dependent: :destroy

  has_many :attachments_sharable, -> { where("helpdesk_attachments.account_id=helpdesk_shared_attachments.account_id") }, 
    through: :shared_attachments, source: :attachment

  has_one :requested_document, class_name: 'Catalog::RequestedDocument', dependent: :nullify

  store_accessor :meta_info, :requested_document_id

  def requested_document
    if Account.current&.esm_doc_list_view_m1?
      # fall back to association (backward compatibility)
      find_requested_document_via_meta_info || super
    else
      super
    end
  end

  scope :newest_first, -> { order("created_at DESC,id DESC") }

  scope :public_notes, -> { where(private: false) }
  scope :private_notes, -> { where(private: true) }
  scope :freshest, lambda { |account|
    where(deleted: false, account_id: account) 
    .order("helpdesk_notes.created_at DESC")
  }
  scope :since, lambda { |last_note_id|
    where(["helpdesk_notes.id > ? ", last_note_id])
    .order("helpdesk_notes.created_at DESC")
  }
  
  scope :before, lambda { |first_note_id|
    where(["helpdesk_notes.id < ? ", first_note_id])
    .order("helpdesk_notes.created_at DESC")
  }
  
  scope :for_quoted_text, lambda { |first_note_id|
    where(["source != ? AND helpdesk_notes.id < ? ",SOURCE_KEYS_BY_TOKEN["forward_email"], first_note_id])
    .order("helpdesk_notes.created_at DESC").limit(4)
  }

  scope :by_reference_id, ->(reference_id, order_type) {
    where("id #{(order_type == 'desc') ? '<=' : '>='} ?", reference_id)
  }

  CATEGORIES.keys.each { |c| 
    scope c.to_s.pluralize, -> { 
      joins('INNER JOIN helpdesk_schema_less_notes on helpdesk_schema_less_notes.note_id ='\
        ' helpdesk_notes.id and helpdesk_notes.account_id = helpdesk_schema_less_notes.account_id')
      .where(helpdesk_schema_less_notes: {int_nc01: CATEGORIES[c]})
    }
  }

  scope :created_between, lambda { |start_time, end_time| 
    where(['helpdesk_notes.created_at >= ? and helpdesk_notes.created_at <= ?', start_time, end_time])
  }
  
  scope :exclude_source, lambda { |s| 
    where(['source <> ?', SOURCE_KEYS_BY_TOKEN[s]]) 
  }

  scope :include_source, lambda { |source_tokens|
    where(['source IN(?)', SOURCE_KEYS_BY_TOKEN.slice(*source_tokens).values])
  }

  scope :active_requested_document, -> { where([" catalog_requested_documents.active = true and source = #{Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['document']} "]).joins(:requested_document) }

  scope :non_system_user_notes, -> { exclude_source('meta').where.not(user_id: Account.current.system_user_from_cache.id) }

  scope :conversations_for_summary, lambda {
    non_system_user_notes
    .joins('INNER JOIN helpdesk_schema_less_notes on helpdesk_schema_less_notes.note_id = helpdesk_notes.id and helpdesk_notes.account_id = helpdesk_schema_less_notes.account_id')
    .where(helpdesk_schema_less_notes: {boolean_nc05: false}, helpdesk_notes: {deleted: false})
    .order('helpdesk_notes.created_at DESC, helpdesk_notes.id DESC')
  }

  scope :find_note_with_import_id, lambda { |import_id|
    non_system_user_notes
    .joins('INNER JOIN helpdesk_schema_less_notes on helpdesk_schema_less_notes.account_id ='\
        ' helpdesk_notes.account_id and helpdesk_notes.id = helpdesk_schema_less_notes.note_id')
    .where(helpdesk_schema_less_notes: {long_nc02: import_id})
  }

  validates_presence_of :source, :notable_id, :user_id
  validates_numericality_of :source
  validates_inclusion_of :source, in: 0..SOURCES.size-1

  # callbacks
  before_save :add_users_to_meta, if: -> { schema_less_note.to_emails_changed? || schema_less_note.bcc_emails_changed? || schema_less_note.cc_emails_changed? }

  # class method instead of named scope to apply CSAT privileges
  def self.visible(obj = nil)
    if User.current&.privilege?(:csat_response_view, obj)
      where(deleted: false)
    else
      where(deleted: false).where(['source <> ?', SOURCE_KEYS_BY_TOKEN['feedback']])
    end
  end

  [:detected_lang, :translated_lang].each do |lang_type|
    define_method "update_#{lang_type}" do |value|
      schema_less_note.send("#{lang_type}=", value)
      schema_less_note.save
    end
  end

  def as_blueprint(view:, options: {})
    ::Ticket::NoteBlueprint.render_as_json(self, view: view, options: options)
  end

  def all_attachments
    shared_attachments = attachments_sharable
    individual_attachments = self.attachments
    document_attachment = requested_document&.direct_attachment || requested_document&.draft_attachments&.last
    document_attachments = document_attachment ? [document_attachment] : []
    shared_attachments + individual_attachments + document_attachments
  end

  # We added a new source, contextual_collab_note, and its actions should mirror those of notes with the source note. If any note with contextual_collab_note source calls note?, it will return true.
  %w(status email note feedback meta document contextual_collab_note).each do |src|
    define_method "#{src}?" do
      if src.eql?('note')
        source == SOURCE_KEYS_BY_TOKEN[src] || source == SOURCE_KEYS_BY_TOKEN['contextual_collab_note']
      else
        source == SOURCE_KEYS_BY_TOKEN[src]
      end
    end
  end

  def translated_body_html
    return unless conv_store_id

    response = ConversationStore::Service.call(
        action: :fetch_message,
        conv_id: notable.conv_store_id,
        msg_id: conv_store_id,
      )
    response.body.dig('message_body')
  end

  def translated_body
    Nokogiri::HTML(translated_body_html).text
  end

  def private_note?
    source.in?([SOURCE_KEYS_BY_TOKEN["note"], SOURCE_KEYS_BY_TOKEN['contextual_collab_note']]) && private
  end
  
  def public_note?
    source.in?([SOURCE_KEYS_BY_TOKEN["note"], SOURCE_KEYS_BY_TOKEN['contextual_collab_note']]) && !private
  end

  def import_id
    schema_less_note.long_nc02
  end

  def imported_note?
    schema_less_note.long_nc02.present?
  end

  def phone_note?
    source == SOURCE_KEYS_BY_TOKEN["phone"]
  end
  
  def inbound_email?
    email? && incoming
  end
  
  def outbound_email?
    email_conversation? && !incoming
  end 
  
  def fwd_email?
    source == SOURCE_KEYS_BY_TOKEN["forward_email"]
  end

  def email_conversation?
    email? or fwd_email?
  end
  
  def can_split?
    self.incoming and self.notable
  end

  def as_json(options = {})
    return super(options) unless options[:tailored_json].blank?
    options[:methods] = Array.new if options[:methods].nil?
    options[:methods].concat(methods_for_as_json)
    options[:methods].push(:user_name, :source_name) unless options[:human].blank?
    options[:except] = [:account_id,:notable_id,:notable_type]
    super options
  end

  def methods_for_as_json
    [:body, :body_html, :attachments, :support_email]
  end

  def source_name
    SOURCES[source]
  end

  def notify_emails
    return to_emails if user_id == User.current.id
    emails = to_emails
    note_user_emails = [user.email]
    note_user_email = user.name ? "#{user.name} <#{user.email}>" : user.email
    note_user_emails.push(note_user_email) if user.name
    common_email = emails & note_user_emails
    emails = emails | [note_user_email] if common_email.empty?
    emails
  end

  def reply_email_config
    email_config || notable.reply_email_config
  end
  
  def to_liquid
    # { 
    #   "commenter" => user,
    #   "body"      => liquidize_body,
    #   "body_text" => body
    # }
    Helpdesk::NoteDrop.new self
  end

  def support_email
    hash = parse_email_text(self.from_email)
    hash[:email]
  end
  
  def to_xml(options = {})
     options[:indent] ||= 2
      xml = options[:builder] ||= ::Builder::XmlMarkup.new(:indent => options[:indent])
      xml.instruct! unless options[:skip_instruct]
      super(:builder => xml, :root => "helpdesk-note", :skip_instruct => true, :include =>:attachments, :methods => included_methods,
                          :except => [:account_id,:notable_id,:notable_type]) do |xml|
        unless options[:human].blank?
          xml.tag!(:source_name,self.source_name)
          xml.tag!(:user_name,user.name)
        end
      end
   end

  def self.quoted_text_conv_count
    Account.current.increase_quoted_text_conv_count? ? 5 : 3
  end

  # True when the note should be treated as the requester/customer side for inbound/FCR metrics
  # and categorization: public conversation only, and either a portal customer or ticket
  # requester / requested-for (including licensed agents).
  def requester_response_author?
    !private? && (user.customer? || notable.requesters_list.include?(user_id))
  end

  def save_response_time
    return unless human_note_for_ticket? && !user.system_user? && !feedback?

    ticket_state = notable.ticket_states
    if requester_response_author?
      ticket_state.requester_responded_at = created_at unless(replied_by_third_party? or consecutive_customer_response?)
      ticket_state.inbound_count = notable.notes.visible.customer_responses.count + 1
    elsif !private
      update_note_level_resp_time(ticket_state)
      update_agent_level_resp_time(ticket_state)
      ticket_state.set_avg_agent_response_time_by_bhrs
      ticket_state.set_avg_response_time
      ticket_state.agent_responded_at = created_at
      ticket_state.set_first_response_time(created_at)
    end
    ticket_state.save
  end

  def trigger_observer model_changes
    @model_changes = model_changes.symbolize_keys unless model_changes.nil?
    filter_observer_events if user_present?
    enqueue_workflow_job
  end

  def response_suggestion_keys
    {
      acknowledgement_generated: acknowledgement_generated,
      more_info_generated: more_info_generated,
      followup_generated: followup_generated,
      confirm_resolution_generated: confirm_resolution_generated
    }.compact
  end

  def update_note_level_resp_time(ticket_state)
    resp_time_bhrs = nil
    if ticket_state.first_response_time.nil?
      resp_time = created_at - notable.created_at
      BusinessCalendar.execute(notable.group, notable) do
        resp_time_bhrs = Time.zone.parse(notable.created_at.to_s).
                            business_time_until(Time.zone.parse(created_at.to_s), notable.business_hour)
      end
      update_reports_hash
    else
      customer_resp = notable.notes.visible.customer_responses.
        created_between(ticket_state.agent_responded_at,created_at)
        .select("helpdesk_notes.id,helpdesk_notes.created_at")
        .order("helpdesk_notes.created_at ASC").first
      unless customer_resp.blank?
        resp_time = created_at - customer_resp.created_at
        BusinessCalendar.execute(notable.group, notable) do
          resp_time_bhrs = Time.zone.parse(customer_resp.created_at.to_s).
                            business_time_until(Time.zone.parse(created_at.to_s), notable.business_hour)
        end
      end
    end
    schema_less_note.update(:response_time_in_seconds => resp_time,
      :response_time_by_bhrs => resp_time_bhrs) unless resp_time.blank?
  end

  # Time between previous agent public response (or ticket creation) and this agent response.
  # Stored in int_nc04 per note; used for XLA avg agent response time calculation.
  def update_agent_level_resp_time(ticket_state)
    from_time = ticket_state.agent_responded_at || notable.created_at

    agent_resp_bhrs = nil
    BusinessCalendar.execute(notable.group, notable) do
      agent_resp_bhrs = Time.zone.parse(from_time.to_s)
                          .business_time_until(Time.zone.parse(created_at.to_s), notable.business_hour)
    end

    schema_less_note.update(agent_resp_time_by_bhrs: agent_resp_bhrs) unless agent_resp_bhrs.nil?
  end

  def kind
    return "private_note" if private_note?
    return "public_note" if public_note?
    return "forward" if fwd_email?
    return "phone_note" if phone_note?
    "reply"
  end

  def liquidize_body(resolved_portal: nil)
    all_attachments.empty? ? body_html :
      "#{body_html}\n\nAttachments :\n#{notable.liquidize_attachments(all_attachments, resolved_portal: resolved_portal)}\n"
  end

  def body
    body_content = note_body&.body
    if feedback? && Account.current&.csat_survey_serv?
      return I18n.t('not_given') if body_content.blank?
      return Nokogiri::HTML(body_content.to_s).text if body_content.match?(::Csat::Constants::HTML_TAG_PATTERN)
      return body_content
    end
    body_content || I18n.t('not_given')
  end

  def body_html
    if feedback?
      return note_body&.body_html if (survey_result&.survey&.migrated_survey? || note_body&.body_html.present?) && !body.eql?(I18n.t('not_given'))

      return "<div>#{I18n.t('support.tickets.ticket_survey.requester_feedback', requester_name: survey_result&.surveyable&.requester_name || I18n.t('module_names.Requester'))}</div>"
    end
    (note_body && note_body.body_html) || "<div>#{I18n.t('not_given')}</div>"
  end

  def full_text
    (note_body && note_body.full_text) || I18n.t('not_given')
  end

  def full_text_html
    (note_body && note_body.full_text_html) || "<div>#{I18n.t('not_given')}</div>"
  end

  def to_esv2_json
    as_json({
      root: false,
      tailored_json: true,
      methods: [ :body ],
      only: [ :deleted, :private, :account_id, :created_at, :updated_at ]
      }).merge(attachments: attachments.map(&:content_file_name)).to_json
  end

  def system_changes= args
    @actor ||= Enrichment::Actor.new({
      type: args[:automation][:type],
      id: 0,
      name: Enrichment::Constant::AUTOMATION_NAME_BY_TYPES[args[:automation][:type]]
    })
    @central_changes ||= {}
    @central_changes[:system_changes] ||= []
    @central_changes[:system_changes].push(args[:rule])
  end

  # The below 2 methods are used only for to_json
  def user_name
    human_note_for_ticket? ? (user.name || user_info) : "-"
  end

  def user_info
    user.get_info if user
  end

  def user_avatar
    user.avatar_url_with_expiry(:thumb, nil, 300)
  end

  def phone_call_data
    { call_id: phone_call.remote_integratable_id }.merge(phone_call.config_data) if phone_call
  end

  def dropped_cc_emails
    cc_emails_hash[:dropped_cc_emails]
  end

  def email_conversation_failure?
    header_info.present? && header_info[:email_conversation_failure]
  end

  def to_cc_bcc_emails
    to_emails = Array(self.to_emails).map { |e| extract_email(e) }
    cc_emails = Array(self.cc_emails).map { |e| extract_email(e) }
    bcc_emails = Array(self.bcc_emails).map { |e| extract_email(e) }
    [to_emails, cc_emails, bcc_emails]
  end

  def push_archived_central_payload
    params = collect_properties_v2
    # handle note_archived payload
    central_params = params.merge(
      central_properties: (params[:central_properties].merge(archived: false)),
      payload_type: 'note_archived',
      central_operation: 'destroy'
    )
    push_to_central_v2(central_params)
  end

  def send_reply_notification(options)
    Helpdesk::TicketNotifier.send_with_sidekiq(:reply, notable, self, {
              include_cc: cc_emails.present?,
              send_survey: options[:send_survey].to_i == 1,
              quoted_text:  quoted_text,
              include_surveymonkey_link: options[:include_surveymonkey_link].to_i == 1,
              include_survey_for_reply: true })
  end

  def requester_can_download_private_note?
    meta_info&.dig('to_cc_bcc_ids')&.include?(User.current.id)
  end

  def link_document(document)
    return unless Account.current&.esm_doc_list_view_m1?
    return if document.nil?
    self.meta_info ||= {}
    self.meta_info['requested_document_id'] = document.id
  end

  def find_requested_document_via_meta_info
    return nil if requested_document_id.blank?
    @_requested_document_via_meta_info ||= Catalog::RequestedDocument.find_by(id: requested_document_id, account_id: account_id)
  end

  def serialize_requested_document(is_private_api: false)
    return {} unless Account.current&.esm_doc_list_view_m1?

    document = requested_document
    if document.present?
      view_to_use = is_private_api ? :note_conversation_api : :note_conversation_public_attachments
      RequestedDocumentBlueprint.render_as_hash(document, view: view_to_use).merge(deleted: false)
    elsif requested_document_id.present?
      { id: requested_document_id, deleted: true }
    else
      {}
    end
  end

  protected

    def included_methods
      [:support_email, :body, :body_html]
    end

    def send_reply_email
      if fwd_email?
        Helpdesk::TicketNotifier.send_with_sidekiq(:forward, notable, self ) unless only_kbase?
      elsif to_emails.present? or cc_emails.present? or bcc_emails.present? and (!private || private_note_reply || document?)
        Helpdesk::TicketNotifier.send_with_sidekiq(:reply, notable, self, {include_cc: cc_emails.present?,
                send_survey:  ((!send_survey.blank? && send_survey.to_i == 1) ? true : false),
                quoted_text:  quoted_text,
                include_surveymonkey_link: (include_surveymonkey_link.present? && include_surveymonkey_link.to_i == 1),
                include_survey_for_reply: !private_note_reply.present? })
      end
    end

    def add_cc_email
      cc_email_hash_value = notable.cc_email_hash.nil? ? Helpdesk::Ticket.default_cc_hash : notable.cc_email_hash
      if fwd_email?
        fwd_emails = self.to_emails | self.cc_emails | self.bcc_emails | cc_email_hash_value[:fwd_emails]
        fwd_emails.delete_if {|email| (email == notable.requester.email)}
        cc_email_hash_value[:fwd_emails]  = fwd_emails
      else
        cc_email_hash_value[:reply_cc] = self.cc_emails.reject {|email| (email == notable.requester.email)}
        tkt_cc_emails = self.cc_emails | cc_email_hash_value[:cc_emails]
        cc_emails = tkt_cc_emails.map { |email| parse_email(email)[:email] }.compact.uniq
        cc_emails.delete_if {|email| (email == notable.requester.email)}
        cc_email_hash_value[:cc_emails] = cc_emails
      end
      SpamWatcher::Analyser.global_cc_restriction(cc_email_hash_value, account) if SpamWatcher::Analyser.analyse_account(account)
      notable.cc_email = cc_email_hash_value
    end

    def add_private_note_cc_email
      cc_email_hash_value = notable.cc_email_hash.nil? ? Helpdesk::Ticket.default_cc_hash : notable.cc_email_hash
      note_cc_emails = to_emails | cc_emails | bcc_emails | (cc_email_hash_value[:pvt_cc_emails] || [])
      note_cc_emails.delete_if { |email| (parse_email(email)[:email] == notable.requester.email) }
      cc_email_hash_value[:pvt_cc_emails] = note_cc_emails
      notable.cc_email = cc_email_hash_value
    end

  private
    def human_note_for_ticket?
      defined?(@human_note) ? @human_note : @human_note = (self.notable.is_a? Helpdesk::Ticket) && user && (source != SOURCE_KEYS_BY_TOKEN['meta'])
    end

    def non_system_user_note?
      human_note_for_ticket? && !user.system_user?
    end

    # Replied by third pary to the forwarded email
    # Use this method only after checking human_note_for_ticket? and user.customer?
    def replied_by_third_party? 
      private_note? and incoming and notable.included_in_fwd_emails?(user.email)
    end

    def consecutive_customer_response?
      notable.ticket_states.consecutive_customer_response?
    end

    def notable_cc_email_updated?(old_cc, new_cc)
      return !old_cc.eql?(new_cc) if old_cc.nil?
      [:cc_emails, :fwd_emails].any? { |f| 
                                       old_cc[f].present? && !(old_cc[f].uniq.sort.eql?(new_cc[f].uniq.sort))
                                     }
    end

    def method_missing(method, *args, &block)
      begin
        super
      rescue NoMethodError => e
        NewRelic::Agent.notice_error(e, {method_name: method})
        nil
      end
    end
    
    def only_kbase?
      (self.to_emails | self.cc_emails | self.bcc_emails).compact == [self.account.kbase_email]
    end

    # @FS - reports specific hook
    # This method has to be removed once the latest FD code is pulled-in (as of Sep 2016)
    def update_reports_hash
      notable.schema_less_ticket.set_first_response_id(id)
    rescue => e
      HelpdeskReports::Logger.log("update_reports_hash failed inside ticket-callbacks", e)
    end

    def add_users_to_meta
      user_emails = to_cc_bcc_emails.flatten.uniq
      user_ids = account.users.where(email: user_emails).ids

      self.meta_info ||= {}
      self.meta_info["to_cc_bcc_ids"] = user_ids
    end
end
