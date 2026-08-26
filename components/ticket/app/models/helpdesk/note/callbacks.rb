class Helpdesk::Note
  module Callbacks
     extend ActiveSupport::Concern

  included do
  before_create :validate_schema_less_note, :update_observer_events, :update_content_ids, :unless => :zendesk_import?
  before_save :update_category, :load_note_body, :ticket_cc_email_backup, :update_note_related_changes
  before_update :load_full_text

  after_create :update_parent, :add_activity, :fire_create_event, :unless =>  :zendesk_import?
  after_commit :store_translated_reply, if: :store_translation?
  after_commit :notify_dependents, on: :create, :unless =>  :zendesk_import?
  # Doing update note count before pushing to ticket_states queue
  # So that note count will be reflected if the rmq publish happens via ticket states queue
  after_commit :update_note_count_for_reports, on: [:create, :destroy], if: :human_note_for_ticket?
  after_commit :update_ticket_states, :notify_ticket_monitor, on: :create
  after_commit :update_response_suggestion, if: Proc.new { response_suggested.present? }
  after_commit :update_intent_response, if: Proc.new { response_suggestion_keys.present? }
  after_commit :update_ticket_summary_status, if: :non_summary_conversation?
  after_commit :clear_response_suggester_cache, on: :create
  after_commit :clear_generated_resolution_notes_cache

  #https://github.com/rails/rails/issues/988#issuecomment-31621550
  after_commit :update_es_index, on: [:create, :update], if: :human_note_for_ticket?

  after_commit :subscribe_event_create, on: :create, :if => :api_webhook_note_check  
  after_commit :remove_es_document, on: :destroy, unless: -> { meta? }
  after_commit :delete_forever, on: :destroy, if: -> { is_a?(::Helpdesk::Archived::Note) && !meta? }
  after_commit :remove_email_conversation_failure, on: :update, if: :deleted
  after_commit :remove_attachment_mappings!, if: -> { saved_change_to_deleted?(from: false, to: true) }
  after_commit :create_note_attachment_mappings, if: -> { saved_change_to_deleted?(from: true, to: false) }


  central_publishable central_target: :note, blueprint: ::Ticket::NoteBlueprint
  webhook_publishable blueprint: ::Ticket::NoteBlueprint, view: :api_index, on: [:create]

  after_update :update_associated_ticket

	# Callbacks will be executed in the order in which they have been included.
  # Included rabbitmq callbacks at the last
  end

  def remove_attachment_mappings!
    if Account.current.esm_doc_list_view_m1?
      attachments.reject { |attachment| attachment.attachable_type == 'Catalog::RequestedDocument' }
                 .map(&:delete_attachment_mapping)
    else
      attachments.map(&:delete_attachment_mapping)
    end
  end

  def create_note_attachment_mappings
    if Account.current.esm_doc_list_view_m1?
      attachments.reject { |attachment| attachment.attachable_type == 'Catalog::RequestedDocument' }
                 .map(&:create_attachment_mapping)
    else
      attachments.map(&:create_attachment_mapping)
    end
  end

  def load_full_text
    self.note_body.full_text ||= note_body.body unless note_body.body.blank? 
    self.note_body.full_text_html ||= note_body.body_html unless note_body.body_html.blank?

    return unless (note? && !private_note_reply) && !incoming  # for updating full_text content if body_html is edited

    set_full_text and return if quoted_text_flag # set full text content while editing note(private note reply) with quoted text

    note_body.full_text = note_body.body unless note_body.body.blank?
    note_body.full_text_html = note_body.body_html unless note_body.body_html.blank?
  end

  # Both activity and IRIS services are not using any model changes.
  def parse_model_changes(_model_changes)
    _model_changes.slice(:to_emails,:cc_emails,:bcc_emails,:from_email).each do |key, value|
      if (email = value.last).present?
        _model_changes[key] = [::Enrichment::Constant::DONT_CARE_VALUE,(email.kind_of?(Array) ? email : Array(email))]
      else
        _model_changes.delete(key)
      end
    end
    _model_changes.except(Helpdesk::SchemaLessNote.email_config_column, :account_id, :notable_id, :notable_type)
  end

  # Pushing the payload even in case of Import.
  # Use this method as a check point to determine whether to push payload to central or not.
  # return true - will push the payload to central V2
  # return false - will not push the payload to central V2
  def push_to_central_v2?
    !meta? # skip meta notes
  end

  def iris_users
    iris_users_hash = {}
    agent_notify_users = schema_less_note.try(:to_emails).to_a
    if agent_notify_users.present?
      emails_list = ::Itil::Notifier.parse_email_list(agent_notify_users)
      Sharding.run_on_replica do
        iris_users_hash[:agent_notifiers] = notable.account.users.where(email: emails_list).pluck(:id)
      end
    end
    iris_users_hash[:watchers] = notable.subscriptions.pluck(:user_id)
    iris_users_hash
  end

  def category_name
    category_token = ::Helpdesk::Note::Constants::CATEGORIES_BY_TOKEN[self.category]
    case category_token
      when :agent_private_response, :third_party_response
        "private".freeze unless ::Helpdesk::Note::Constants::SOURCES[self.source].eql?('forward_email'.freeze)
      when :meta_response
        "meta".freeze
      when :customer_response
        "customer_response".freeze
      else
        "public".freeze
    end
  end

  def delete_forever
    # note_destroy payload sent when archived_note is deleted_permanently
    params = collect_properties_v2
    central_params = params.merge(
      payload_type: 'note_destroy',
      parent_class_name: 'Helpdesk::Note'
    )
    push_to_central_v2(central_params)
  end

  protected
    def update_note_related_changes
      @model_changes ||= {}
      @model_changes.merge!(self.changes.to_hash)
      if schema_less_note
        @model_changes.merge!(schema_less_note.changes)
        # changes['cc_emails'] = [nil, {'cc_emails' => emails, 'dropped_cc_emails' => []}]
        @model_changes['cc_emails'][1] = @model_changes.dig('cc_emails', 1, 'cc_emails') if @model_changes.key?('cc_emails') && @model_changes['cc_emails'].is_a?(Array) && @model_changes['cc_emails'][1].is_a?(Hash)
      end
    end

  	def validate_schema_less_note
      return unless human_note_for_ticket?
      if email_conversation? || private_note_reply || document?
        if schema_less_note.to_emails.blank?
          schema_less_note.to_emails = notable.from_email 
          schema_less_note.from_email ||= (notable.reply_email_config || account.primary_email_config).reply_email
        end
        schema_less_note.to_emails = fetch_valid_emails(schema_less_note.to_emails)
        schema_less_note.bcc_emails = fetch_valid_emails(schema_less_note.bcc_emails)
      elsif note?
        schema_less_note.to_emails = fetch_valid_emails(schema_less_note.to_emails)
      end
      schema_less_note.cc_emails = format_cc_emails_hash
    end

    def update_content_ids
      if self.source == ::Helpdesk::Note::Constants::SOURCE_KEYS_BY_TOKEN["email"] or (self.source == ::Helpdesk::Note::Constants::SOURCE_KEYS_BY_TOKEN["note"] and self.incoming? )
      header = self.header_info
      return if inline_attachments.empty? or header.nil? or header[:content_ids].blank?
      inline_attachments.each_with_index do |attach, index| 
        content_id = header[:content_ids][attach.content_file_name+"#{index}"]
        self.note_body.body_html = self.note_body.body_html.sub("cid:#{content_id}\"", attach.image_tag_contents) if content_id
        self.note_body.full_text_html = self.note_body.full_text_html.sub("cid:#{content_id}\"", attach.image_tag_contents) if content_id
      end
      end
      # note_body.update_attribute(:body_html,self.note_body.body_html)
      # For rails 2.3.8 this was the only i found with which we can update an attribute without triggering any after or before callbacks
      #Helpdesk::Note.update_all("note_body.body_html= #{ActiveRecord::Base.connection.quote(body_html)}", ["id=? and account_id=?", id, account_id]) if body_html_changed?
    end

    def cc_emails_to_notify(ticket)
      valid_emails=fetch_valid_emails(ticket.cc_email[:reply_cc])
      if valid_emails.present?
          valid_emails.map! {|e| extract_email(e)} 
          #ignoring support emails and Kbase email
          ignore_emails_in_cc = ticket.account.all_email_configs.select("LOWER(reply_email) as reply_email, LOWER(to_email) as to_email").map{|e| [e.reply_email, e.to_email]}.flatten.compact.uniq + [ticket.account.kbase_email.downcase]
          valid_emails = valid_emails - ignore_emails_in_cc
      end
      return valid_emails
    end

    def update_parent #Maybe after_save?!
      return unless human_note_for_ticket?

      # for private note forward, fwd_emails will not be updated
      add_cc_email if (outbound_email? || document?) && !private_note_forward # for incoming emails, it is already handled in email controller

      # update pvt_cc_emails when fwd/reply to a private note
      add_private_note_cc_email if private_note_forward || private_note_reply

      # notable.responder ||= self.user unless private_note? # Added as a default observer rule
      # syntax to move code from delayed jobs to resque.
      #Resque::MyNotifier.deliver_reply( notable.id, self.id , {:include_cc => true})
      notable.updated_at = created_at
      if notable_cc_email_updated?(@prev_cc_email, notable.cc_email)
        Rails.logger.info "Previous cc: #{@prev_cc_email}, Current cc: #{notable.cc_email}"
        notable.cc_email_will_change!
      end
      #skip_automation accessor will be set during send and set as. As we are saving ticket as part of send and set we do not have save it here. CC will be set and saved in that method
      return if skip_automation || scenario_automation
      return if notable.save
          errors.add(:base, notable.errors.full_messages.to_sentence) && (raise ActiveRecord::Rollback)
    end

    def notify_dependents
      return unless human_note_for_ticket?
      if !user.system_user? && note_from_user?
        # Ticket re-opening, moved as an observer's default rule
        if notable.responder
          notify_assigned_agent
        end
        if notable.cc_email.present? && notable.cc_email[:reply_cc].present? && !private? && !feedback?
          valid_emails = cc_emails_to_notify notable
          Helpdesk::TicketNotifier.send_with_sidekiq(:notify_comment, notable, self,  notable.friendly_reply_email, {notify_emails: valid_emails}) if valid_emails.present?
        end
      else    
        e_notification = workspace.email_notifications.where(notification_type: ::EmailNotification::COMMENTED_BY_AGENT).first
        #notify the agents only for notes
        if (note? && !private_note_reply) && !to_emails.blank? && !incoming # replying to private note is handled similar to email conversation
          notify_agents_for_notes
        end
        #notify the customer if it is public note
        if note? && !private && e_notification.requester_notification?
        ::Helpdesk::TicketNotifier.send_with_sidekiq(:notify_by_email, ::EmailNotification::COMMENTED_BY_AGENT,
           notable, self)
        #handle the email conversion either fwd email or reply
        elsif email_conversation? || private_note_reply || document?
          send_reply_email unless translation_in_progress
	        agent_requester_behaviour_change_enabled = MemoizeUntil.min(:agent_requester_behaviour_change) { BaseRedis.smembers(Redis::RedisKeys::AGENT_REQUESTER_BEHAVIOUR_CHANGE) }.include?(Account.current.id.to_s)
          agent_requester = agent_requester_behaviour_change_enabled && user.agent? && notable.requesters_list.include?(user.id)
          notify_assigned_agent if agent_requester && email_conversation? && notable.responder
        end
      end
    end 

    def notify_assigned_agent
      e_notification = workspace.email_notifications.where(notification_type: ::EmailNotification::REPLIED_BY_REQUESTER).first
          Helpdesk::TicketNotifier.send_with_sidekiq(:notify_by_email, (::EmailNotification::REPLIED_BY_REQUESTER),
                                              notable, self) if e_notification.agent_notification?
    end

    def note_from_user?
      Rails.logger.info("note from user values - note_access: #{notable.accessible_in_helpdesk?(user)}")
      @note_from_user ||= !notable.accessible_in_helpdesk?(user)
      Rails.logger.info("note_from_user : #{@note_from_user}, agent: #{user.agent?}")
      @note_from_user
    end
 
		#overriden with itil
 		private

      def collect_model_changes
        begin
          super()
          if notable.instance_of?(Helpdesk::Ticket)
            if self.category == ::Helpdesk::Note::Constants::CATEGORIES[:meta_response]
              @central_changes = nil
              return
            end
            @central_changes.symbolize_keys!

            if @actor && ::Enrichment::Constant::AUTOMATION_NAME_BY_TYPES.include?(@actor.type)
              @central_changes[:misc_changes] ||= {}
              @central_changes[:misc_changes][:system_user_id] = Account.current.system_user_from_cache.id
              @central_changes[:misc_changes][:system_user_type] = @actor.name
            end

            if @central_changes.has_key?(:user_id) && (!User.current || [User.current.id,nil].exclude?(@central_changes[:user_id].last))
              actor_id = @central_changes[:user_id].last
              actor_name = self.user.name
              @actor = Enrichment::Actor.new({
                type: ::Enrichment::Constant::USER_TYPE,
                id: actor_id,
                name: actor_name
                })
            end            

            if transaction_include_any_action?([:create]) && !@central_changes.has_key?(:source)
              @central_changes[:source] = [nil,self.source]
            end
            if transaction_include_any_action?([:create]) && !@central_changes.has_key?(:private)
              @central_changes[:private] = [nil,self.private]
            end
            @central_changes[:to_emails] = [nil, to_emails] if transaction_include_any_action?([:create]) && !@central_changes.key?(:to_emails)
            if @central_changes.has_key?(:source)
              @central_changes[:type] = 'generate_document' if document?
              @central_changes[:type] = 'forward' if fwd_email? && !private_note_forward
              @central_changes[:type] = 'private_note_forward' if private_note_forward
              @central_changes[:type] = 'reply' if email?
              @central_changes[:type] = 'private_note_reply' if private_note_reply
              @central_changes[:type] = 'feedback' if feedback?
            end

            if self.deleted
              @central_changes = {}
              @central_changes[:deleted] = [false,true]
              @central_changes[:private] = [nil,self.private]
              @central_changes[:type] = 'forward' if fwd_email?
              @central_changes[:type] = 'reply' if email?
            end
          else
            @central_changes = nil
          end
        rescue => e
          NewRelic::Agent.notice_error(e)
          @central_changes = nil
        end
      end

			def notify_agents_for_notes
				e_notification = workspace.email_notifications.where(notification_type: ::Itil::EmailNotification::NOTE_ADDED_NOTIFICATION_FOR_TICKETS).first
        return unless e_notification.agent_notification?
        opts = { notify_emails: to_emails, current_user_name: user.try(:name) }
        opts[:skip_wf_agent_comment_email_failure] = true if (Thread.current[:workflow_trigger_events].to_h || {}).symbolize_keys.key?(:email_delivery_failed)
        ::Itil::Notifier.send_with_sidekiq(:notify_itil_comment, e_notification, notable, self, opts)
			end

    def add_activity
      return if !human_note_for_ticket? 
          
      if outbound_email?
        if private?
          path = private_note_forward ? 'note_fwd_path' : 'fwd_path'
          key = private_note_forward ? 'private_note_fwd' : 'private'
          notable.create_activity(user, "activities.tickets.conversation.out_email.#{key}.long",
                                  {'eval_args': {"#{path}": ["#{path}",
                                                      {'ticket_id': notable.display_id, 'comment_id': id}]}, 'to_emails': parse_to_comma_sep_emails(to_emails)},
                                  "activities.tickets.conversation.out_email.#{key}.short")
        else
          notable.create_activity(user, 'activities.tickets.conversation.out_email.long',
            {'eval_args' => {'reply_path' => ['reply_path', 
                                {'ticket_id' => notable.display_id, 'comment_id' => id}]}},
            'activities.tickets.conversation.out_email.short')
        end
      elsif inbound_email?
        notable.create_activity(user, 'activities.tickets.conversation.in_email.long', 
          {'eval_args' => {'email_response_path' => ['email_response_path', 
                                {'ticket_id' => notable.display_id, 'comment_id' => id}]}},
          'activities.tickets.conversation.in_email.short')
      elsif private_note_reply
          notable.create_activity(user, 'activities.tickets.conversation.out_email.private_note_reply.long',
                                  {'eval_args': {'note_reply_path': ['note_reply_path',
                                                      {'ticket_id': notable.display_id, 'comment_id': id}]}, 'to_emails': parse_to_comma_sep_emails(to_emails)},
                                  'activities.tickets.conversation.out_email.private_note_reply.short')
      else
        notable.create_activity(user, "activities.tickets.conversation.#{::Helpdesk::Note::Constants::ACTIVITIES_HASH.fetch(source, "note")}.long", 
          {'eval_args' => {"#{::Helpdesk::Note::Constants::ACTIVITIES_HASH.fetch(source, "comment")}_path" => ["#{::Helpdesk::Note::Constants::ACTIVITIES_HASH.fetch(source, "comment")}_path", 
                                {'ticket_id' => notable.display_id, 'comment_id' => id}]}},
          "activities.tickets.conversation.#{::Helpdesk::Note::Constants::ACTIVITIES_HASH.fetch(source, "note")}.short")
      end
    end

    def update_category
      schema_less_note.category = ::Helpdesk::Note::Constants::CATEGORIES[:meta_response]
      return unless non_system_user_note?

      if user.customer? && replied_by_third_party?
        schema_less_note.category = ::Helpdesk::Note::Constants::CATEGORIES[:third_party_response]
      elsif requester_response_author?
        schema_less_note.category = ::Helpdesk::Note::Constants::CATEGORIES[:customer_response]
      else
        schema_less_note.category = private? ? ::Helpdesk::Note::Constants::CATEGORIES[:agent_private_response] : 
          ::Helpdesk::Note::Constants::CATEGORIES[:agent_public_response]
      end
    end 

    def load_note_body
      build_note_body(:body => self.body, :body_html => self.body_html) unless note_body
    end

    def fire_create_event
      fire_event(:create) if !disable_observer && self.notable.integrated_resources.present?
    end

    def update_ticket_states
      # performing Helpdesk::Note#save_response_time inline if public note is requester's first note or user is agent
      # it will help us to publish updated first_response_time and fcr_violation values to central in note_create payload
      skip_response_calc = false
      if !private? && ((user.customer? && notable.inbound_count == 1) || user.agent?)
        save_response_time
        skip_response_calc = true
      end
      SidekiqWorker.enqueue(::Ticket::UpdateTicketStatesSidekiq, {id: id, model_changes: @model_changes, freshdesk_webhook: freshdesk_webhook?,
                            observer_doer_id: Thread.current[:observer_doer_id], skip_automation: skip_automation, skip_response_calc: skip_response_calc,
                            observer_type: Thread.current[:observer_type]}) unless zendesk_import?
    end

    def update_response_suggestion
      notable.schema_less_ticket.update_columns(text_tc04: notable.schema_less_ticket.text_tc04.deep_merge(response_suggestion_info: {generated: true}))
    end

  def update_intent_response
    schema_less_note.update_columns(text_nc02: schema_less_note.text_nc02.deep_merge(intent_response_info: response_suggestion_keys))
  end

    def store_translation?
      translation_in_progress
    end

    def store_translated_reply
      reply_options = { send_survey: send_survey, include_surveymonkey_link: include_surveymonkey_link }
      SidekiqWorker.enqueue(Ticket::ReplyTranslationWorker, { reply_id: id, options: reply_options, translated_body_html: translated_reply_content})
    end

    def non_summary_conversation?
      Account.current.ticket_summary_enabled? && !conversation_from_summary && non_system_user_note?
    end

    def update_ticket_summary_status
      return if notable.summary_info[:outdated].eql?(true)
      newrelic_begin_rescue do
        ticket_summary_key = ::Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_summary] % { account_id: account_id, ticket_display_id: notable.display_id }
        BaseRedis.remove_key(ticket_summary_key)
        updated_summary_info = notable.summary_info.merge(outdated: true)
        notable.schema_less_ticket.update_columns(text_tc04: notable.schema_less_ticket.text_tc04.deep_merge(summary_info: updated_summary_info))
      end
    end

    def notify_ticket_monitor
      return if meta?
      notable.subscriptions.each do |subscription|
        if subscription.user.id != user_id && !subscription.user.deactivated_agent?
            ::Helpdesk::WatcherNotifier.send_with_sidekiq(:notify_on_reply,
                                                  notable, subscription, self)
        end
      end
    end

    def ticket_cc_email_backup
      @prev_cc_email = notable.cc_email.dup unless notable.cc_email.nil?
    end
		
    # VA - Observer Rule 
    def update_observer_events
      return if user.nil? || meta? || feedback? || !(notable.instance_of? Helpdesk::Ticket)
      if (user.customer? && self.notable.requesters_list.include?(user.id)) || !note?
        changes = {}
        changes = {only_reply_sent: :sent} if !fwd_email?
        changes.merge!({reply_sent: :sent})
        self.note_observer_changes = changes
      else
        self.note_observer_changes = {:note_type => ::Helpdesk::Note::Constants::NOTE_TYPE[private]}
      end
      @model_changes.merge!(self.note_observer_changes)
    end

    def api_webhook_note_check
      (notable.instance_of? ::Helpdesk::Ticket) && !meta? && allow_api_webhook?
    end

    # for itil - to avoid system user notification
    def human_note?
      human_note_for_ticket?
    end

    def is_scenario_execution?
      return false if Thread.current[:private_note_count].nil? && Thread.current[:public_note_count].nil?
      self.private? ? Thread.current[:private_note_count] += 1 : Thread.current[:public_note_count] += 1
    end

    ##### ****** Methods related to reports starts here ******* #####
    # @FS - changed
    def update_note_count_for_reports
      return if is_scenario_execution? || notable.blank? || notable.frozen? || notable.schema_less_ticket.blank? # Added frozen check because when ticket is destoyed, note gets destroyed and notable will be frozen. So cant modify schema_less_ticket.
      action = model_transaction_action
      return if action == "update" # Dont reduce the count when the note is deleted from UI (Soft delete)
      # return if action == "destroy" && notable.archive # Dont reduce the count if destroy happens because its moved to archive
      note_category = reports_note_category
      if note_category && Helpdesk::SchemaLessTicket::COUNT_COLUMNS_FOR_REPORTS.include?(note_category)
        notable.schema_less_ticket.send("update_#{note_category}_count", action)
        notable.schema_less_ticket.save
      end
    end
    
    # This can be put in a separate module and can be included wherever needed.
    # This remains common for all active record transactions
    def model_transaction_action
      if transaction_include_any_action?([:create])
        action = "create"
      elsif transaction_include_any_action?([:update])
        action = "update"
      elsif destroyed?
        action = "destroy"
      end 
    end
    
    def reports_note_category
      case schema_less_note.category
      when ::Helpdesk::Note::Constants::CATEGORIES[:customer_response]
        "customer_reply"
      # Only agent added pvt notes, fwds and reply to fwd will be counted as pvt note
      when ::Helpdesk::Note::Constants::CATEGORIES[:agent_private_response]
        "private_note"
      when ::Helpdesk::Note::Constants::CATEGORIES[:agent_public_response]
        (note? ? "public_note" : "agent_reply")
      else
        # Rails.logger.debug "Undefined note category #{schema_less_note.category}"
      end
    end
    
    ######## ****** Methods related to reports ends here ******** #####
    def format_cc_emails_hash
      {   :cc_emails => fetch_valid_emails(schema_less_note.cc_emails_hash[:cc_emails]),
          :dropped_cc_emails => fetch_valid_emails(schema_less_note.cc_emails_hash[:dropped_cc_emails]) 
        }
    end

    def set_quoted_text_flag
      ## Handling quoted text for forward emails and reply emails  since quoted text for incoming emails
      ## are already handled in email_processing_methods and process_email classes        
      return unless (email_conversation? || private_note_reply) && !incoming
      start_index = note_body.body_html.index("<div class=\"freshdesk_quote\"") if note_body && note_body.body_html
      return unless start_index
      note_body.body_html = Helpdesk::HtmlSanitizer.clean(note_body.body_html[0, start_index])
      schema_less_note.quoted_text_flag = true
    end

  def set_full_text
    start_index = note_body.full_text_html.index('<div class="freshdesk_quote"')
    quoted_text_html = Helpdesk::HtmlSanitizer.clean(note_body.full_text_html[start_index..-1])
    note_body.full_text_html = note_body.body_html + quoted_text_html
    note_body.full_text = Helpdesk::HtmlSanitizer.plain(note_body.full_text_html).strip
  end

  def remove_email_conversation_failure
    return unless email_conversation_failure?
    return if account.outgoing_email_failures.where(failable_id: notable.notes.where(deleted: false).ids).exists?
    notable.header_info.delete(:email_conversation_failure)
    notable.schema_less_ticket.update_columns(header_info: notable.header_info)
  end

  def clear_response_suggester_cache
    if response_suggested.present?
      cached_user_ids = BaseRedis.smembers(format_redis_key(:response_suggester_user_ids))
      cached_user_ids.each { |user_id| $redis_others.del(format_redis_key(:response_suggester, user_id: user_id)) }
      BaseRedis.del(format_redis_key(:response_suggester_user_ids))
    end
    keys = ::Ticket::FreddyTicketConstants::INTENT_BASED_KEYS
    keys.each { |key| $redis_others.del(format_redis_key(key)) }
  end

  def clear_generated_resolution_notes_cache
    return unless notable.present? && notable.is_a?(Helpdesk::Ticket)

    BaseRedis.del(format_redis_key(:ticket_resolution_notes))
  end

  def format_redis_key(key, user_id: nil)
    ::Ticket::FreddyTicketConstants::REDIS_KEYS[key] % { account_id: Account.current.id, ticket_display_id: notable.display_id, user_id: user_id }
  end

  def get_parent_class_name
    notable.class.name
  end

  def get_parent_id
    notable_id
  end

    def update_associated_ticket
      notable.update(updated_at: updated_at)
    end
  end
end
