class Helpdesk::ConversationsController < ApplicationController
  
  helper  Helpdesk::TicketsHelper#TODO-RAILS3
  
  before_action :load_parent_ticket_or_issue
  
  include HelpdeskControllerMethods
  include ParserUtil
  include Conversations::Email
  include Ticket::Activities
  include Helpdesk::Permissible
  include Redis::RedisKeys
  include Redis::TicketsRedis
  include CloudFilesHelper
  helper Helpdesk::NotesHelper
  include ClosureRulesUtil
  include ClosureRulesErrorsHelper
  include BusinessRules::ExecControllerMethods
  include StrongParams::Ticket
  
  before_action :check_attachment_accessibility, only: [:forward], if: :attachment_present?
  before_action :build_note_body_attributes, :build_conversation, except: [:full_text]
  before_action :validate_fwd_to_email, :set_private_note_forward, only: [:forward]
  before_action :check_for_kbase_email, only: [:reply, :forward]
  before_action :validate_config_emails, only: [:reply, :forward], if: :web_request?
  before_action :set_quoted_text, only: :reply
  before_action :set_default_source, :set_native_mobile, except: [:full_text]
  before_action :set_ticket_status, except: :forward
  before_action :load_item, only: [:full_text]
  before_action :fetch_item_attachments, if: :is_forward_email?, except: [:full_text]
  before_action :verify_permission, only: [:reply, :forward, :note, :full_text, :send_and_set_as]
  before_action :check_add_notes_to_related, :set_private_note_reply, only: :reply
  before_action :permit_ticket_params, :set_correct_status_br, :set_private_note_reply, only: :send_and_set_as
  before_action(only: [:send_and_set_as]) do |c|
    c.validate_business_rules :agent, :edit_form, params, :helpdesk_ticket, @parent
  end

  TICKET_REDIRECT_MAPPINGS = {
    "helpdesk_ticket_index" => "/helpdesk/tickets"
  }

  ALLOWED_PARAMS = %w(private source from_email email_config_id user_id created_at updated_at private_note_reply private_note_forward).freeze
    
  def reply
    create_attachments
    @item.send_survey = params[:send_survey]
    @item.include_surveymonkey_link = params[:include_surveymonkey_link]
    associate_attachments(@item, params)
    if @item.save_note
      add_notes_to_related if add_notes_to_related?
      clear_saved_draft
      note_to_kbase
      flash[:notice] = t(:'flash.tickets.reply.success')
      process_and_redirect
    else
      flash[:error] = @item.errors.full_messages.to_sentence 
      create_error(:reply)
    end
  end

  def send_and_set_as
    note_changes = params[:helpdesk_note]
    ticket_changes = params[:helpdesk_ticket]
    is_reply = (params['actual_action'].eql?('reply'.freeze))
    if is_reply
      return access_denied unless privilege?(:reply_ticket)
      check_for_kbase_email
      set_quoted_text
      create_attachments
      @item.send_survey = params[:send_survey]
      check_add_notes_to_related
      @item.include_surveymonkey_link = params[:include_surveymonkey_link]
    else
      build_attachments(@item, :helpdesk_note, @attachments)
    end
    @item.skip_automation = true if privilege?(:edit_ticket_properties)
    associate_attachments(@item, params)
    @parent.status = ticket_changes[:status]
    closure_rules_validation(@parent)
    @parent.skip_closure_rules = true 
    if @parent.errors.blank? && @item.save_note
      if privilege?(:edit_ticket_properties)
        params[:helpdesk_ticket][:tag_names] = params[:helpdesk][:tags].split(',') unless params[:helpdesk].blank? or params[:helpdesk][:tags].nil?
        @parent.note_observer_changes = @item.note_observer_changes
        @parent.send_and_set = true 
        @parent.update_ticket_attributes(ticket_changes)
      end
      if is_reply
        clear_saved_draft
        add_notes_to_related if add_notes_to_related?
        note_to_kbase
      end
      flash[:notice] = is_reply ? t(:'flash.tickets.reply.success') : t(:"flash.general.create.success", :human_name => cname.humanize.downcase)
      @send_and_set_tkt_obj = { :priority => @parent.priority, :success => true, :redirect => (params[:redirect] && "true".eql?(params[:redirect]))}.to_json
      process_and_redirect
    else
      flash[:error] = @item.errors.full_messages.to_sentence if @item.errors.present?
      respond_to do |format|
        format.js { 
          closure_rules_errors = construct_closure_rules_error(@parent,:toastr_with_links)
          flash[:no_fade_error] = closure_rules_errors if closure_rules_errors.present?
          render template: "helpdesk/notes/error", locals: { note_type: is_reply ? :reply : :note}
          }
        format.html { 
          closure_rules_errors = construct_closure_rules_error(@parent,:toastr_with_links)
          flash[:no_fade_error] = closure_rules_errors if closure_rules_errors.present?
          redirect_to @parent 
          }
        format.nmobile {
           render :json => { server_response: false , closure_rules_errors: construct_closure_rules_error(@parent,:mobile)} 
          }
      end
    end
  end
  
  def forward
    build_attachments(@item, :helpdesk_note, @attachments)
    @item.source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["forward_email"] # added as fix for Mobile IOS app Forward. 
    associate_attachments(@item, params)
    if @item.save_note
      note_to_kbase
      flash[:notice] = t(:'fwd_success_msg')
      process_and_redirect
    else
      flash[:error] = @item.errors.full_messages.to_sentence 
      create_error(:fwd)
    end
  end

  def note
    build_attachments(@item, :helpdesk_note, @attachments)
    associate_attachments(@item, params)
    if @item.save_note
      flash_message "success"
      process_and_redirect
    else
      flash[:error] = @item.errors.full_messages.to_sentence 
      create_error(:note)
    end
  end

  def full_text
    render body: @item.full_text_html.to_s.html_safe
  end

  protected

    def verify_permission
      verify_ticket_permission(@parent)
    end

    def create_attachments
      if add_notes_to_related? 
        create_shared_attachments 
      else 
        build_attachments(@item, :helpdesk_note, @attachments)
      end
    end

    def build_note_body_attributes
      if params[:helpdesk_note][:body] || params[:helpdesk_note][:body_html]
        unless params[:helpdesk_note].has_key?(:note_body_attributes)
          note_body_hash = {:note_body_attributes => { :body => params[:helpdesk_note][:body],
                                  :body_html => params[:helpdesk_note][:body_html] }} 
          params[:helpdesk_note].merge!(permit_hash(note_body_hash)).tap do |t|
            t.delete(:body) if t[:body]
            t.delete(:body_html) if t[:body_html]
          end 
        end 
      end
    end
    
    def build_conversation
      logger.debug "testing the caller class:: #{nscname} and cname::#{cname}"
      @attachments = params[nscname].delete(:attachments)
      @item = instance_variable_set('@' + cname, scoper.build(params[nscname]))
      # TODO-RAILS3 need think another better way
      @item.notable = @parent
      set_item_user
      @item
    end

    def cname
      @cname = "note"
    end

    def nscname
      @nscname = "helpdesk_note"
    end

    def scoper
      @parent.notes
    end

    def item_url
      if @parent.is_a?(Helpdesk::Ticket) && !params[:page].nil?
        helpdesk_ticket_path({:id=> @parent.display_id, :page =>  params[:page]})
      else
        @parent
      end
    end
    
    def set_default_source
      @item.source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"] if params[:helpdesk_note][:source].blank?
    end

    # possible dead code
    def after_restore_url
      :back
    end

    def process_and_redirect
      Thread.current[:notifications] = current_account.email_notifications
      options = {}
      options.merge!({:human=>true}) if(!params[:human].blank? && params[:human].to_s.eql?("true"))  #to avoid unneccesary queries to users
      url_redirect = params[:redirect_to].present? ? TICKET_REDIRECT_MAPPINGS[params[:redirect_to]] : item_url
      
    respond_to do |format|
        format.html { redirect_to url_redirect }
        format.xml  { render :xml => @item.to_xml(options), :status => :created, :location => url_for(@item) }
        format.json { render :json => @item.to_json(options) }
        format.js { 
          render template: "helpdesk/notes/create"
        }
        format.nmobile {
            render :json => {:server_response => true}.to_json
        }
      end
      
      ensure
        Thread.current[:notifications] = nil
    end

    def create_error(note_type = nil)
      respond_to do |format|
        format.js {
          render template: "helpdesk/notes/error", locals: { note_type: note_type}
        }
        format.html { redirect_to @parent }
        format.json { render json: { server_response: false , error: @item.errors.full_messages.to_sentence } }
        format.nmobile { render :json => { :server_response => false } }
      end
    end
    
    private

    def permit_ticket_params
      permit_keys = ::Ticket::ApiTicketConstants::UPDATE_TICKET_PROPERTIES_FIELDS | [:ticket_type, custom_field: custom_fields_permit_keys(module_path: 'helpdesk_ticket')]
      params[:helpdesk_ticket] = params[:helpdesk_ticket].permit(*permit_keys)
    end

    def allowed_permit_action?
      [:reply, :forward, :note, :send_and_set_as].include?(action_name.to_sym)
    end

    def accessible_permit_keys
      fields = ALLOWED_PARAMS | [:body, :body_html, :conv_id, attachments: [:content, :resource, :description], note_body_attributes: [:body, :body_html, :full_text, :full_text_html]]
      fields | emails_permit_key
    end

      def is_forward_email?
        @item.fwd_email?
      end

      def set_private_note_reply
        @item.private_note_reply = true if params[:helpdesk_note][:private_note_reply].present?
      end
      
      def set_private_note_forward
        @item.private_note_forward = true if params[:helpdesk_note][:private_note_forward].present?
      end

      def set_quoted_text
        @item.quoted_text = params[:quoted_text].present? && params[:quoted_text] == 'true'
      end
      
      def set_ticket_status
        if privilege?(:edit_ticket_properties) && !params[:ticket_status].blank?
          @item.notable.status = params[:ticket_status]
          Thread.current[:notifications] = current_account.email_notifications
          Thread.current[:notifications][EmailNotification::TICKET_RESOLVED][:requester_notification] = false
        end
      end

      def clear_saved_draft
        remove_tickets_redis_key(HELPDESK_REPLY_DRAFTS % { 
                                    :account_id => current_account.id, 
                                    :user_id => current_user.id, 
                                    :ticket_id => @item.notable_id
                                })
      end

      def flash_message(status)
        flash[:notice] = I18n.t(:"flash.general.create.#{status}", human_name: cname.humanize.downcase)
      end

      def note_to_kbase
        begin
          create_article if @publish_solution
        rescue Exception => e
          NewRelic::Agent.notice_error(e)
        end
      end

      def create_shared_attachments
        (params[:shared_attachments] || []).each do |r|
          @item.shared_attachments.build(account_id: @item.account_id, attachment: Helpdesk::Attachment.find(r))
        end

        (params[:cloud_file_attachments] || []).each do |attachment_json|
          @item.cloud_files.build(build_cloud_files(attachment_json))
        end

        (@attachments || []).each do |a|
          attachment_created = @item.account.attachments.create(content: a[:resource], description: a[:description],
            attachable_type: "Account", attachable_id: @item.account_id)
          @item.shared_attachments.build(attachment: attachment_created)
        end
      end

      def add_notes_to_related
        SidekiqWorker.enqueue(AddNoteToRelatedTickets, {account_id: @item.account_id, note_id: @item.id })
      end

      def check_add_notes_to_related
        @add_notes_to_related_tickets = params[:add_notes_to_related_tickets][:value] if params[:add_notes_to_related_tickets]
      end

      def add_notes_to_related?
        (@add_notes_to_related_tickets || "0").to_bool
      end

      def render_business_rule_error
        is_reply = (params['actual_action'].eql?('reply'.freeze))
        respond_to do |format|
          format.html do
            @item.errors.delete(:business_rules)
            flash[:no_fade_error] = @br_err_msg
            redirect_to @parent
          end
          format.js do
            flash[:no_fade_error] = @br_err_msg
            render template: "helpdesk/notes/error", locals: { note_type: is_reply ? :reply : :note}
          end
          format.nmobile { render json: { server_response: false , business_rules_errors: @br_err_msg } }
        end
      end

      def check_attachment_accessibility
        return unless (@attachment_ids - get_associated_attachments).present?
        flash[:error] = t('validation.suspicious_activity')
        create_error
      end

      def attachment_present?
        @attachment_ids = params[:helpdesk_note][:attachments]&.collect { |x| x["resource"].to_i }
        @attachment_ids.present?
      end

      def get_associated_attachments
        if params[:helpdesk_note][:conv_id].present? # note forward
          get_note_attachments
        else # whole ticket forward
          @parent.attachments.ids
        end
      end

      def get_note_attachments
        l_note = @parent.notes.find(params[:helpdesk_note][:conv_id].to_i)
        result = l_note.attachments.ids
        result.concat l_note.shared_attachments.pluck(:attachment_id)
      end

      def set_correct_status_br
        # Options for the status dropdown could have been changed in the UI by a Business Rule and hence the status from the send and
        # set button might be missing in the dropdown. We set the correct status to handle this scenario.

        params[:helpdesk_ticket][:status] = params[:send_and_set_for_br] if params[:send_and_set_for_br].present?
      end
end
