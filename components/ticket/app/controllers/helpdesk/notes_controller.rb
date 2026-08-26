class Helpdesk::NotesController < ApplicationController
  
  before_action :load_parent_ticket_or_issue

  helper 'helpdesk/tickets'
  
  include HelpdeskControllerMethods
  include ParserUtil
  include Ticket::Activities
  include CloudFilesHelper
  include StrongParams::Ticket
  
  skip_before_action :build_item, only: [:create]
  skip_before_action :check_privilege, only: [:edit, :update]

  alias :build_note :build_item
  before_action :build_note_body_attributes, :build_note, only: [:create]
  before_action :whitelist_note_params, only: :update
  before_action :check_edit_privilege, only: [:edit, :update, :restore]
  before_action :verify_permission, only: [:create, :index, :edit, :update, :destroy, :restore]

  before_action :fetch_item_attachments, only: [:create], if: :is_forward_email?
  before_action :validate_fwd_to_email, :check_for_kbase_email, :set_default_source, only: [:create]
  before_action :set_native_mobile, only: [:index , :destroy , :restore]

  RECORDS_PER_PAGE = 30
  
  def index
    if params[:since_id].present?
      @notes = @parent.conversation_since(params[:since_id])
    elsif params[:before_id].present? or params[:offset].present?
      @notes = @parent.conversation_before(params[:before_id],is_native_mobile? ? :note_body : :note_lite_body,RECORDS_PER_PAGE,params[:offset])
    else
      @notes = @parent.conversation(params[:page])
    end
    
    if request.xhr?
      unless params[:v].blank? or params[:v] != '2'
        @ticket_notes = @notes.reverse
        @ticket_notes_total = @parent.conversation_count
        render :partial => "helpdesk/tickets/show/conversations"
      else
        render(:partial => "helpdesk/tickets/note", :collection => @notes, :as => "note")
       
      end
    else 
      options = {}
      options.merge!({:human=>true}) if(!params[:human].blank? && params[:human].to_s.eql?("true"))  #to avoid unneccesary queries to users
      respond_to do |format|
        format.xml do
         render :xml => @notes.to_xml(options) 
        end
        format.json do
          render :json => @notes.to_json(options)
        end
        format.nmobile do
          array = []
          @notes.each do |note|
             note_json=note.to_mob_json
          ## This has to be changed to full text html in to_mob_json method by the next deployment cycle of mobile team 
            note_json["note"]["body_html"]=note.full_text_html
            array << note_json
          end
          render :json => array
        end
      end
    end    
  end

  def create
    build_attachments(@item, :helpdesk_note, @attachments)
    @item.send_survey = params[:send_survey]
    @item.send_survey = params[:include_surveymonkey_link]
    
    unless params[:ticket_status].blank?
      @item.notable.status = params[:ticket_status]
      Thread.current[:notifications] = current_account.email_notifications
      Thread.current[:notifications][EmailNotification::TICKET_RESOLVED][:requester_notification] = false
    end

    @item.quoted_text = params[:quoted_text].present? && params[:quoted_text] == 'true'
    @item.include_surveymonkey_link = params[:include_surveymonkey_link]

    if @item.save_note

      begin
        create_article if email_reply?
      rescue Exception => e
        NewRelic::Agent.notice_error(e)
      end
  
      post_persist
  
    else
      create_error
    end
  ensure
    Thread.current[:notifications] = nil
  end
  
  def edit
    @item.build_note_body(:body_html => @item.body_html,
        :body => @item.body) unless @item.note_body
    render :partial => "edit_note"
  end

  def update
    associate_attachments(@item, params)
    build_attachments(@item, :helpdesk_note, @attachments)
    if @item.update_note_attributes(params[nscname])
      post_persist
      flash[:notice] = I18n.t(:'flash.general.update.success', :human_name => cname.humanize.downcase)
    else
      respond_to do |format|
        format.js   { flash[:error] = @item.errors.full_messages.to_sentence }
        format.json   { render :json => { :failure => true, :errors => @item.errors.full_messages.to_sentence }}
      end
    end
  end

  def agents_autocomplete
    @ticket = current_account.tickets.find_by(display_id: params[:ticket_id])
    respond_to do |format|
      format.html { render :layout => false }
    end
  end

  protected

    def is_forward_email?
      @item.fwd_email?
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
    
    def email_reply?
      @item.source.eql?(Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["email"])
    end
    
    def create_article
      if @kbase_email_exists
        body_html = params[:helpdesk_note][:note_body_attributes][:body_html]
        attachments = params[:helpdesk_note][:attachments]
        Helpdesk::KbaseArticles.create_article_from_note(current_account, current_user, @parent.subject, body_html, attachments)
      end
    end

    def process_item
      if @parent.is_a? Helpdesk::Ticket
        if @item.email_conversation?
           if @item.fwd_email?
            flash[:notice] = t(:'fwd_success_msg')
           elsif @item.to_emails.present? or @item.cc_emails.present? or @item.bcc_emails.present?
            flash[:notice] = t(:'flash.tickets.reply.success')
           end
        end
      end
      Thread.current[:notifications] = nil
    end

    def create_error(note_type = nil)
      respond_to do |format|
        format.js  {
          render template: 'helpdesk/notes/error', locals: { note_type: note_type}
        }
        format.html { redirect_to @parent }
        format.json { render json: { failure: true }.to_json }
      end
    end
  
  def validate_fwd_to_email
    if(@item.fwd_email? and fetch_valid_emails(params[:helpdesk_note][:to_emails]).blank?)
          flash[:error] = t('validate_fwd_to_email_msg')
          redirect_to item_url
    end
  end

  def check_for_kbase_email
    kbase_email = current_account.kbase_email
      if ((params[:helpdesk_note][:bcc_emails] && params[:helpdesk_note][:bcc_emails].include?(kbase_email)) || 
          (params[:helpdesk_note][:cc_emails] && params[:helpdesk_note][:cc_emails].include?(kbase_email)))
        @item.bcc_emails.delete(kbase_email)
        @item.cc_emails.delete(kbase_email)
        @kbase_email_exists = true
      end
  end

  def set_default_source
    @item.source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"] if params[:helpdesk_note][:source].blank?
  end

  def after_restore_url
    :back
  end

  def verify_permission
    if (@parent && @parent.is_a?(Helpdesk::Ticket)) || (@item && @item.notable.is_a?(Helpdesk::Ticket))
      ticket = @parent || @item.notable
      verify_ticket_permission(ticket)
    end
  end

  def invalid_field_error
    flash[:error] = t('validation.suspicious_activity')
    create_error
  end

  private

  def allowed_permit_action?
    action_name.in?(%w(create update))
  end

  def accessible_permit_keys
    fields = [:private, :source, :from_email, :body, :body_html, attachments: [:content, :resource, :description], note_body_attributes: [:body_html, :full_text_html, :id]]
    fields | emails_permit_key
  end

  def permit_params
    super
    remove_attachment_params
  end

  def check_edit_privilege
    allowed_to_edit = false
    if current_user.try(:agent?)
      if current_user.privilege?(:edit_note) || (current_user.privilege?(:edit_note_own) && current_user.owns_object?(@item))
          allowed_to_edit = true
      end
    end
    access_denied unless allowed_to_edit
  end

  def remove_attachment_params
    @attachments = params[nscname].delete(:attachments)
  end

  def whitelist_note_params
    permitted_hash = params[nscname].permit([:source, note_body_attributes: [:body_html, :id]])
    unpermitted_keys = params[nscname].keys - permitted_hash.keys
    invalid_field_error and return if unpermitted_keys.any?
    return unless params[nscname][:note_body_attributes]
    unpermitted_keys = params[nscname][:note_body_attributes].keys - permitted_hash[:note_body_attributes].keys
    invalid_field_error if unpermitted_keys.any?
  end
end
