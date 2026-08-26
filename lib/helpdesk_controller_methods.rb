# encoding: utf-8
require "open-uri"

module HelpdeskControllerMethods
  include Helpdesk::NoteActions
  include CloudFilesHelper
  include Helpdesk::Permissible
  include BusinessRules::ExecControllerMethods

  DISPLAY_ID_CNAMES = ["Ticket".freeze, "Problem".freeze, "Change".freeze, "Release".freeze]
  CHANGE_PLANNING_ITEMS = %w[Itil::BackoutPlan Itil::ChangeImpact Itil::ChangePlan Itil::ChangeReason Itil::ChangeReview Itil::ChangeAnalysisPlan].deep_freeze
  
  def self.included(base)
    base.send :before_action, :build_item,          only: [:new, :create]
    base.send :before_action, :load_item,           only: [:show, :edit, :update ]
    base.send :before_action, :load_items, only: [:destroy, :restore]
    base.send :before_action, :add_to_history, only: [:show]
  end

  def create
    associate_attachments(@item, params)
    build_attachments @item, nscname
    if @item.save
      post_persist
    else
      create_error
    end
  end
  
  def post_persist #Need to check whether this should be called only inside create by Shan to do 
    #create_attachments 
    flash[:notice] = I18n.t(:"flash.general.#{params[:action]}.success", human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase)) unless params[:redirect_to]
    process_item #    
    options = {}
    options.merge!({:human=>true}) if(!params[:human].blank? && params[:human].to_s.eql?("true"))  #to avoid unneccesary queries to users
    #redirect_back_or_default redirect_url
    if @item.is_a?(Helpdesk::Ticket) && params[:action] == "create" && @item.restricted_in_helpdesk?(current_user)
      helpdesk_restricted_access_redirection(@item, 'flash.agent_as_requester.ticket_create')
    else
      respond_to do |format|
        format.html { redirect_to params[:redirect_to].present? ? params[:redirect_to].to_s : item_url }
        format.xml  { render :xml => @item.to_xml(options), :status => :created, :location => url_for(@item) }
        format.widget {render :action=>:create_ticket_status, :layout => "widgets/contacts"}
        format.js
        format.nmobile do
          render json: {success: true, item: @item , success_message: I18n.t(:'flash.general.create.success', human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase))}.to_json
        end
        format.json do
          render json: {status: true, item: @item, redirect: params[:redirect_to]&.to_s}.to_json(options) # Changed for ITIL
        end
      end
    end
  end

  def create_error
    respond_to do |format|
      format.html do
        flash[:no_fade_error] = @closure_rules_error_msg if @closure_rules_error_msg.present?
        params[:ticket_display_id] ? (redirect_to params[:redirect_to]&.to_s) : (render action: :new)
      end
      format.xml  { render xml: @item.errors }
      format.js   { render json: { errors: @item.errors } } #Added for ITIL
      format.widget { 
        flash[:error] = "Error in creating the ticket. Try again later."
        render action: :create_ticket_status, layout: "widgets/contacts"
      }
      format.nmobile { render json: { failure: true, errors: @item.errors.fd_json, closure_rules_errors: @closure_rules_error_msg } }
      format.all {# TODO-RAILS3 
        render body: " ", status: :not_acceptable
      }
      format.json {
        render json: { status: false, errors: @item.errors, closure_rules_errors: @closure_rules_error_msg }.to_json #Added for ITIL
      }
    end
  end

  def update
    if @item.update(params[nscname])
      post_persist
    else
      edit_error
    end
  end

  def edit_error
    render :action => :edit
  end

  def destroy
    @bulk_failed_items_hash = {unprivileged_tickets: @unprivileged_ids || []}
    @items.each do |item|
      begin
        validate_business_rules(:agent, :edit_form, {}, nil, parent_obj(item), true, item.class.name) if supported_obj?(item)
        if item.respond_to?(:deleted)
          item.update_attribute(:deleted, true)
          @restorable = true
        else
          item.destroy
        end
      @ticket_ids << item.id if @ticket_ids
      rescue => e
        NewRelic::Agent.notice_error(e)
      end
    end
    failed_items = @bulk_failed_items_hash.values.flatten
    if failed_items.present?
      flash[:bulk_failed_items_hash] = @bulk_failed_items_hash
    end
    options = params[:basic].blank? ? {:basic=>true} : params[:basic].to_s.eql?("true") ? {:basic => true} : {}
    respond_to do |expects|
      expects.html do
        process_destroy_message
        if after_destroy_url.eql?(:back)
          redirect_back(fallback_location: root_url)
        else
          redirect_to after_destroy_url
        end
      end
      expects.mobile{
        render :json => {:success => true}
      }
      expects.nmobile{
        render :json => {:success => true}
      }
      expects.json  { render :json => :deleted}
      expects.js do
        process_destroy_message
        after_destroy_js
      end
      #until we impl query based retrieve we show only limited data on deletion.
      expects.xml{ render :xml => @items.to_xml(options)}
    end

  end

  def restore
    @bulk_failed_items_hash = {unprivileged_tickets: @unprivileged_ids || []}
    restored_items = []
    @items.each do |item|
     restored_items << item if item.update_attribute(:deleted, false)
    end
    failed_items = @bulk_failed_items_hash.values.flatten
    if failed_items.present?
      flash[:bulk_failed_items_hash] = @bulk_failed_items_hash
    end
    flash_type = (failed_items.present? ? :no_fade_error : :notice)
    options = params[:basic].blank? ? {:basic=>true} : params[:basic].to_s.eql?("true") ? {:basic => true} : {}
    respond_to do |result|
      result.html{
        flash[flash_type] = render_to_string(
          partial: '/helpdesk/shared/flash/restore_notice', contacts: @items, locals: { scoper: scoper, bulk_failed_items_hash: @bulk_failed_items_hash, restored_items: restored_items, success_msg: 'mod_restore', failure_msg: 'failed_items_restore' }).html_safe
        if after_restore_url.eql?(:back)
          redirect_back(fallback_location: root_url)
        else
          redirect_to after_restore_url
        end
      }
      result.mobile { render :json => { :success => true }}
      result.nmobile { render :json => { :success => true }}
      result.xml {  render :xml => @items.to_xml(options) }
      result.json {  render :json => @items.to_json(options) }
      result.js {
        flash[flash_type] = render_to_string(
          partial: '/helpdesk/shared/flash/restore_notice', contacts: @items, locals: { scoper: scoper, bulk_failed_items_hash: @bulk_failed_items_hash, restored_items: restored_items, success_msg: 'mod_restore', failure_msg: 'failed_items_restore' }).html_safe
      }
    end
  end

  def store_dirty_tags item    
    if item.is_a?(Helpdesk::Ticket)   
      item.dirty_attributes[:tag_attributes] = {}   
      item.tags.each do |tag|   
      item.dirty_attributes[:tag_attributes].merge!(tag.id => tag.name)   
    end   
      item.tags = []    
    end   
  end   
     
  def restore_dirty_tags item     
    if item.is_a?(Helpdesk::Ticket)   
      unless item.deleted? or item.spam?    
        item.dirty_attributes[:tag_attributes].each do |key, value|   
          tag = current_account.tags.find_by(id: key)
          if tag    
            item.tags << tag    
          else    
            item.tags << current_account.tags.new(:name => value, :tag_uses_count => 1)   
          end   
      end   
      item.dirty_attributes[:tag_attributes] = {}   
    end   
     end   
  end

  def autocomplete #Ideally account scoping should go to autocomplete_scoper -Shan (POSSIBLE DEAD CODE)
    items = autocomplete_scoper.where(["#{autocomplete_field} like ? and account_id = ?", "%#{params[:v]}%", current_account]).limit(30)
    r = {:results => items.map {|i| {:id => autocomplete_id(i), :value => i.send(autocomplete_field)} } } 
    respond_to do |format|
     format.json { render :json => r.to_json }
    end
  end

protected

  def scoper
    eval "Helpdesk::#{cname.classify}"
  end

  def cname
    @cname ||= controller_name.singularize
  end

  def nscname
    @nscname ||= controller_path.gsub('/', '_').singularize 
  end

  def autocomplete_scoper
    scoper
  end

  def autocomplete_field
    "name"
  end

  def autocomplete_id(item)
    item.to_param
  end

  def load_by_param(id)
    @temp_item = scoper.find_by(id: id.to_i)
  end

  def load_item
    @item = self.instance_variable_set('@' + cname, load_by_param(params[:id])) 
    #raise(ActiveRecord::RecordNotFound) if (@item.respond_to?('account_id=') && @item.account_id != current_account.id)
    #by Shan temp
    @item || raise(ActiveRecord::RecordNotFound)
  end

  # load items using single query. Added for ITIL
  def load_items
    symbol = params[:ids] ? :ids : :id
    @items = DISPLAY_ID_CNAMES.include?(cname.classify) ? scoper.find_all_by_param(params[symbol]) : scoper.where(id: params[symbol]).to_a
    self.instance_variable_set('@' + cname.pluralize, @items)
  end

  def load_multiple_items
    @items = (params[:ids] || Array.wrap(params[:id])).map { |id| load_by_param(id) }.select{ |r| r }
    self.instance_variable_set('@' + cname.pluralize, @items) 
  end

  def load_items_with_flexifields
    @items = scoper.where(display_id: params[:ids]).includes(flexifield: :flexifield_def) if params[:ids]
  end
 
  def build_item
    @item = self.instance_variable_set('@' + cname,
      scoper.is_a?(Class) ? scoper.new(params[nscname]) : scoper.build(params[nscname]))
    set_item_user
    
    @item
  end

  def set_item_user
    @item.account_id ||= current_account.id if (@item.respond_to?('account_id='))
    @item.user ||= current_user if (@item.respond_to?('user=') && !@item.user_id)
  end

  def process_item
    # Hook for controllers to add post create/update code
  end
  
  def process_destroy_message
    return if @br_err_msg.present?
    @bulk_failed_items_hash ||= {}
    flash_type = @restorable ? (@bulk_failed_items_hash.values.flatten.present? ? :no_fade_error : :no_fade_notice) : ( @bulk_failed_items_hash.values.flatten.present? ? :no_fade_error : :notice )
    flash[flash_type] = render_to_string(partial: '/helpdesk/shared/flash/delete_notice', locals: { scoper: scoper, bulk_failed_items_hash: @bulk_failed_items_hash, success_msg: 'mod_delete', failure_msg: 'failed_items_delete', undo_action: :restore, block_users_msg: nil }).html_safe
    # flash[flash_type] = render_to_string(:partial => '/helpdesk/shared/flash/delete_notice').html_safe
    # Hook for controllers to add their own message and redirect
  end

  def load_parent_ticket # possible dead code
    @parent = Helpdesk::Ticket.find_by_param(params[:ticket_id], current_account) 
    raise ActiveRecord::RecordNotFound unless @parent
  end

  def load_parent_ticket_or_issue
    @parent = Helpdesk::Ticket.find_by_param(params[:ticket_id], current_account) if params[:ticket_id]
    raise ActiveRecord::RecordNotFound unless @parent
  end

  def optionally_load_parent
    @parent = Helpdesk::Ticket.find_by_param(params[:ticket_id], current_account) 
  end

  def build_attachments(item, model_name, attachments = nil)
    attachment_builder(item, attachments || params[model_name][:attachments], params[:cloud_file_attachments] )
    build_shared_attachments item
  end

  def build_shared_attachments item
      (params[:shared_attachments] || []).each do |r|
        a=Helpdesk::Attachment.find(r)
        item.shared_attachments.build(:account_id => item.account_id,:attachment=>a )
      end

      unless params[:admin_canned_responses_response].nil?
      (params[:admin_canned_responses_response][:attachments]).each do |a|
        attachment_created=item.account.attachments.create(:content => a[:resource], :description => a[:description],:attachable_type=>"Account", :attachable_id=>current_account.id)
        item.shared_attachments.build(:attachment=>attachment_created )
      end
      end
 end

  def item_url 
    @item
  end

  def after_destroy_url
    :back
  end
  
  def after_destroy_js
    module_type = CommonConstants::ATTACH_MODULES
    render(:update) { |page| 
      @items.each { |i|
        if (i.is_a?Helpdesk::CloudFile and module_type.include?(i.droppable_type)) ||
            (i.is_a?Helpdesk::Attachment and module_type.include?(i.attachable_type))
          page << "jQuery('#sidePanel_edit #"+dom_id(i)+"').fadeOut()"
        end
        page.visual_effect('fade', dom_id(i)) } 
      if @cname == "note"
        page << "trigger_event('note_deleted', #{to_event_data(@items[0])});"
        page << "if(document.getElementById('cnt-reply-quoted')){"
        page.replace_html 'cnt-reply-quoted', h(quoted_text(@parent)) if @parent
        page << "}"
      end
      show_ajax_flash(page)
    }
  end
  
  def after_restore_url
    return :back if params[:redirect_back] or @items.size > 1 or @bulk_failed_items_hash.values.flatten.present?
    return @items.first if @items.size == 1
  end

  def add_to_history(item = false, cls = false)
    item ||= @item

    return unless item.respond_to? :nickname

    page = {
      :title => item.nickname, 
      :url => {
        :controller => params[:controller],
        :action => params[:action],
        :id => item.to_param,
      },
      :class => cls || cname
    }

    history = session[:helpdesk_history] || []

    if not history.include? page
      history.shift if history.size > 4
      history << page
      session[:helpdesk_history] = history
    end
  end 

  def fetch_item_attachments
    (@attachments || params[nscname][:attachments] || []).each do |a|
      begin
        if a[:resource].is_a?(String) and Integer(a[:resource]) # In case of forward, we are passing existing Attachment ID's to upload the file via URL's
          attachment_obj = current_account.attachments.find(a[:resource])
          a[:resource] = attachment_obj.resource
        end
        rescue => e
          NewRelic::Agent.notice_error(e)
      end
    end
  end

  def filter_params_ids
    query = Workspace::PermissibleQuery::Tickets.build(current_user)
    params[:ids] = current_account.tickets.where(display_id: ids).where(query).pluck(:display_id)
  end

  def filter_edit_privileged_param_ids
    params[:ids] = (params[:ids] || [params[:id]]).map(&:to_i)
    check_load_privilege(params[:ids], :edit_ticket_properties)
  end

  def filter_delete_privileged_param_ids
    params[:ids] = (params[:ids] || [params[:id]]).map(&:to_i)
    check_load_privilege(params[:ids], :delete_ticket)
  end

  def check_load_privilege(ids, privilege)
    query = Workspace::PermissibleQuery::Tickets.build(current_user, privilege)
    params[:ids] = current_account.tickets.where(display_id: ids).where(query).pluck(:display_id)
    @unprivileged_ids = ids - params[:ids]
  end

  def helpdesk_restricted_access_redirection(ticket, msg, add_portal_msg = true)
    view_on_portal_msg = I18n.t('flash.agent_as_requester.view_ticket_on_portal', support_ticket_link: support_ticket_url(ticket))
    redirect_msg =  "#{I18n.t(:"#{msg}")} #{view_on_portal_msg}".html_safe
    error_message = add_portal_msg ? redirect_msg : I18n.t(msg)
    flash[:notice] = error_message
    respond_to do |format|
        format.html {
          redirect_to helpdesk_tickets_url
        }
        format.xml  { render xml: { message: error_message } }
        format.widget { render body: error_message }
        format.nmobile {
          render json: { message: error_message, requester_portal: add_portal_msg }
        }
        format.json {
          render json: { message: error_message }
        }
    end
  end

  def scoper_user_filters
    current_account.ticket_filters.my_ticket_filters(current_user)
  end

  def render_business_rule_error
    respond_to do |expects|
      expects.html do
        flash[:error] = @br_err_msg
        render :back
      end
      expects.mobile { render json: { success: false, business_rules_errors: @br_err_msg } }
      expects.nmobile { render json: {success: false, business_rules_errors: @br_err_msg } }
      expects.json { render json: {success: false, business_rules_errors: @br_err_msg }.to_json }
      expects.js do
        flash[:error] = @br_err_msg
        render :back
      end
    end
  end

  def parent_obj(item)
    item.attachable if item.is_a? Helpdesk::Attachment
  end

  def supported_obj?(item)
    BusinessRules::Constants::SUPPORTED_ASSOCIATIONS.include?(item.class)
  end

  def redirect_to_support_portal?
    qualify_for_day_pass? && !current_user.day_pass_granted_on
  end
end
