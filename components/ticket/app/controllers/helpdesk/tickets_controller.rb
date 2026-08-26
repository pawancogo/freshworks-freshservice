class Helpdesk::TicketsController < ApplicationController 
  include ActionView::Helpers::TextHelper
  include ParserUtil
  include HelpdeskControllerMethods  
  include Ticket::TicketActions
  include Search::TicketSearch
  include ::Ticket::TicketField::TicketStatus
  include Ticket::AdjacentTickets
  include Ticket::Activities
  include Helpdesk::ToggleEmailNotification
  include ApplicationHelper
  include ::Ticket::Mobile::Controllers
  helper AutocompleteHelper
  helper Helpdesk::NotesHelper
  include TicketFieldsValidation
  include Itil::EmailCommands
  include ::Cmdb::AssetPermissionsConcern
  include CloudFilesHelper
  include ClosureRulesUtil
  include ClosureRulesErrorsHelper
  include ::Ticket::TicketListMethods
  include TpcrHelperMethods
  include ::Ticket::TicketCommonMethods
  include BusinessRules::Helper::TicketParamsHelper
  include ArchivalConcern
  include StrongParams::Ticket

  SUPPORTED_VIEW = [:all, :open, :overdue, :due_today, :on_hold, :new, :new_and_my_open, :my_groups_open]
  before_action :build_item, only: [:new, :apply_workspace]
  alias :build_ticket :build_item

  around_replica_for(actions: %i[user_ticket print])
  around_action :run_api_req_on_replica, only: [:show, :index]
  before_action :redirect_to_support_url, only: :show, if: :redirect_to_support_portal?
  before_action :redirect_to_ember_url, only: [:index, :show, :new], if: [:web_request?, -> { request.get? }], unless: [:api_call?, :is_native_mobile?, :sidepanel_format?, :customer?]
  skip_before_action :check_privilege, :verify_authenticity_token, only: [:show, :similar_tickets_details_modal]
  skip_before_action :load_items # to avoid individual queries

  before_action :load_cached_ticket_filters, :load_ticket_filter, :check_autorefresh_feature, :load_sort_order , only: [:index, :filter_options, :old_tickets, :recent_tickets]
  skip_before_action :load_cached_ticket_filters, :check_autorefresh_feature, :load_sort_order, if: lambda { |controller| controller.request.format.nmobile? }
  
  before_action :get_tag_name, :clear_filter, only: :index
  before_action :add_requester_filter, only: :index, if: :card_view?
  before_action :cache_filter_params, only: [:custom_search]
  before_action :disable_notification, if: :notification_not_required?
  after_action  :enable_notification, if: :notification_not_required?
  before_action :set_selected_tab
  before_action :filter_edit_privileged_param_ids, only: [:assign, :close_multiple, :spam, :pick_tickets, :unspam]
  before_action :filter_delete_privileged_param_ids, only: [:destroy, :restore]
  before_action :load_items_for_delete_restore, only: [:destroy, :restore]
  before_action :load_items, only: [:spam, :unspam, :assign,
    :pick_tickets ]
  before_action :load_items_for_closure, only: [:close_multiple]
  
  skip_before_action :load_item
  alias :load_ticket :load_item

  before_action :set_native_mobile, only: [:show, :load_reply_to_all_emails, :index, :recent_tickets, :old_tickets, :delete_forever, :change_due_by, :custom_search, :ticket_properties, :filter_options, :update, :create, :execute_scenario, :assign, :spam, :update_ticket_properties, :unspam, :destroy , :pick_tickets , :close_multiple , :restore , :close]

  before_action :verify_ticket_permission_by_id, only: [:component]

  before_action :accessible_workspace, only: [:update, :apply_template]

  before_action :load_ticket, only: [:show, :edit, :update, :execute_scenario, :close, :change_due_by, :print,
      :clear_draft, :save_draft, :draft_key, :quick_assign, :prevnext, :status, :update_ticket_properties, :move_workspace ]

  around_action :enqueue_bg_jobs_for_bulk_actions, only: [:close_multiple, :destroy]
  before_action :validate_ticket_params, :sanitize_ticket_params, only: [:create, :update]
  before_action :build_ticket_body_attributes, :build_ticket, :check_trial_customers_limit, only: [:create]
  before_action :validate_export_params, :set_date_filter , only: [:export_csv]
  before_action :check_ticket_status, only: [:update, :update_ticket_properties]
  before_action :handle_send_and_set, only: [:update_ticket_properties]
  before_action :validate_manual_dueby, only: :update
  before_action :set_default_filter , only: [:custom_search, :export_csv]

  before_action :verify_permission, only: [:show, :edit, :update, :execute_scenario, :close, :change_due_by, :print, :clear_draft, :save_draft,
    :draft_key, :quick_assign, :prevnext, :status, :update_ticket_properties, :activities, :unspam, :restore, :move_workspace]

  before_action :load_email_params, only: [:show, :reply_to_conv, :forward_conv]
  before_action :load_conversation_params, only: [:reply_to_conv, :forward_conv]

  before_action :load_reply_to_all_emails, only: [:show, :reply_to_conv],
    :unless => lambda { |controller| 
    controller.request.format.json? and controller.request.format.nmobile? }
  
  before_action :show_password_expiry_warning, only: [:index, :show]
  before_action :ci_assoc_via_api, :assign_requested_for, only: [:create, :update]
  after_action  :set_adjacent_list, only: [:index, :custom_search], unless: :api_call?

  before_action :fetch_item_attachments, only: [:create, :update]
  before_action :choice_id_mapping_for_api, only: [:create, :update], unless: :freshcaller_request?
  before_action :handle_set_status, only: [:update_ticket_properties]
  before_action :handle_group_assignment, only: [:update]
  before_action(only: [:create]) do |c|
    c.validate_business_rules :agent, :new_form, params, nscname
  end
  before_action(only: [:update, :update_ticket_properties]) do |c|
    c.validate_business_rules :agent, :edit_form, params, nscname
  end
  before_action(only: [:close]) do |c|
    c.validate_business_rules :agent, :edit_form, {status: CLOSED}, nil
  end
  before_action(only: [:quick_assign]) do |c|
    c.validate_business_rules :agent, :edit_form, {(params[:assign].eql?("agent".freeze) ? "responder_id".freeze : params[:assign]) => params[:value]}, nil
  end
  before_action(only: [:new, :apply_template, :apply_workspace]) do |c|
    c.init_business_rules :new_form, :agent
  end
  before_action(only: [:print]) do |c|
    c.init_business_rules :edit_form, :agent
  end
  before_action(only: [:print]) do |c|
    c.init_business_rules_hidden_fields(@ticket, :agent)
  end
  
  helper_method :show_ml_tfs?
  helper_method :response_from_es_filter?
  helper_method :ticket_fields_with_picklists

  rescue_from ActiveRecord::UnknownAttributeError , with: :bad_request

  # :nocov:
  def user_ticket
    Rails.logger.info 'bd_logs_for_no_coverage user_ticket method called in helpdesk/tickets_controller.rb'
    if params[:email].present?
      @user = current_account.user_emails.user_for_email(params[:email])
    elsif params[:external_id].present?
      @user = current_account.users.find_by(external_id: params[:external_id])
    end
    if !@user.nil?
      @tickets =  current_account.tickets.visible.requester_active(@user).paginate(:page => 
                    params[:page],:per_page => 30)
    else
      @tickets = []
    end
    respond_to do |format|
      format.xml do
        render :xml => @tickets.to_xml
      end
      format.json do
        render :json => @tickets.to_json
      end
    end
  end

  def move_workspace
    Rails.logger.info 'bd_logs_for_no_coverage move_workspace method called in helpdesk/tickets_controller.rb'
    if @item.blank?
      failed_items = params[:id]
    elsif !@item.update(params[nscname])
      failed_items = @item.display_id
    end
    respond_to do |format|
      format.json do
        response = failed_items.present? ? { status: false, errors: failed_items } : { status: true }
        render json: response.to_json
      end
    end
  end
  # :nocov:

  def apply_workspace
    @item = @ticket = current_account.tickets.new
    @item.build_tkt_and_othr_assns
    @all_attachments = @item.attachments
    @cloud_files = @item.cloud_files
    @item.ticket_field_values = params[nscname]
    respond_to do |format|
      format.js do
        if params[:page_format].eql?('sidepanel')
         ws_locals = { partial_name: 'itil/sidepanel/get_ticket_form', partial_locals: { } }
        else
         ws_locals = { partial_name: '/helpdesk/tickets/new', partial_locals: { hide_header: true } }
        end
        render partial: '/helpdesk/tickets/apply_workspace', locals: ws_locals, formats: :html
      end
    end
  end

  def build_item
    super
    @item.workspace_id = Workspace.mode_based_workspace_id if action.eql?(:new)
  end

  def index
    #For removing the cookie that maintains the latest custom_search response to be shown while hitting back button
    params[:html_format] = request.format.html?
    include_models = show_ml_tfs? ? nil : :schema_less_ticket
    if fetch_from_es?
      params[:search_preload_models] = []
      params[:search_preload_models] << include_models if include_models.present?
      params[:search_preload_models].concat(card_view_preload_models)
    end
    tkt = current_account.tickets.includes(include_models).permissible(current_user)
    unless is_native_mobile? || api_call?
      @items = card_view? ? fetch_matching_tickets(tkt) : []
    end
    if card_view? && flash[:bulk_failed_items_hash].present?
      @failed_item_hash = []
      flash[:bulk_failed_items_hash].each do |error_name,tkt_ids|
        failed_hash = { error_heading: t("js_translations.error_heading.#{error_name}"), 
          failed_items: fetch_failed_items(tkt_ids, tkt, :ticket_status) }
        @failed_item_hash.push(failed_hash) if failed_hash[:failed_items].present?
      end
    end

    respond_to do |format|  
      format.html  do
        #moving this condition inside to redirect to first page in case of close/resolve of only ticket in current page.
        #For api calls(json/xml), the redirection is ignored, to use as indication of last page.
        if card_view?  && !@items[0] && !params[:page].nil? && params[:page] != '1'
          params[:page] = '1'  
          @items = fetch_matching_tickets(tkt)
        end
        @filters_options = scoper_user_filters.map do |filter|
          {
            :id => filter[:id],
            # i18n fallback is provided to handle user created filters
            :name => I18n.t("helpdesk.tickets.views.#{filter[:name]}", default: filter[:name]),
            :default => false,
            :user_id => filter.accessible.user_id
          }
        end
        @current_options = @ticket_filter.query_hash.map { |i| { i['condition'] => i['value'] } }.inject({}) { |h, e|h.merge! e }
        unless pjax_request?
          # Bad code need to rethink. Pratheep
          @show_options = show_options
        end
        @current_view = @ticket_filter.id || @ticket_filter.name if is_custom_filter_ticket?
        @is_default_filter = (!is_num?(view_context.current_filter))
      end
      
      format.xml do
        render :xml => @response_errors.nil? ? @items.to_xml({:shallow => true}) : @response_errors.to_xml(:root => 'errors')
      end

      format.json do
        unless @response_errors.nil?
          render :json => {:errors => @response_errors}.to_json
        else
          array = []
          include_models = [:ticket_body, :schema_less_ticket, :department, { flexifield: :flexifield_def }, :cmdb_requests, :config_items, :itil_ticket]
          params[:search_preload_models].concat(include_models) if fetch_from_es?
          fetch_matching_tickets(tkt.preload(include_models)).each do |tic|
            array << tic.as_json({}, false)['helpdesk_ticket'.freeze]
          end
          render :json => array
        end
      end
      format.nmobile do 
        if(params[:fetch_mode].to_s.eql?("recent"))
          updated_time = DateTime.strptime(params[:latest_updated_at],'%s')
          tkt = tkt.latest_tickets(updated_time)
        end      
        @items = fetch_matching_tickets(tkt)
        unless @response_errors.nil?
          render :json => {:errors => @response_errors}.to_json
        else
           tickets, hash = Array.new, {}
           @items.each do |tic| 
            tickets <<  tic.to_mob_json_index['helpdesk_ticket']
           end
           hash.merge!({:ticket => tickets })
           hash.merge!(current_account.as_json(:only=>[:id],:methods=>[:portal_name]))
           hash.merge!(current_user.as_json({:only=>[:id], :methods=>[:display_name, :can_delete_ticket, :can_view_contacts, :can_delete_contact, :can_edit_ticket_properties, :can_view_solutions, :can_merge_or_split_tickets]}, true))
           hash.merge!({:summary => get_summary_count})
           hash.merge!({:top_view => top_view})
           render :json => hash
        end
      end
    end
  end
  
  def filter_options
    @current_options = @ticket_filter.query_hash.map { |i| { i["condition"] => i["value"] } }.inject({}) { |h, e| h.merge! e }
    @filters_options = scoper_user_filters.map { |i| {:id => i[:id], :name => i[:name], :default => false, :user_id => i.accessible.user_id} }
    ws_id = (current_user.workspaces.pluck(:display_id).include?(params[:workspace_id].to_i) && current_user.privileged_workspace_from_cache[:manage_tickets].include?(params[:workspace_id].to_i)) ? params[:workspace_id].to_i : @current_options['workspace_id'].to_i
    @curr_workspace = Account.current.workspaces_from_cache_by_display_ids.fetch(ws_id, Account.current.workspaces_from_cache_by_display_ids[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
    @show_options = show_options
    @is_default_filter = (!is_num?(view_context.current_filter))
    @current_view = @ticket_filter.id || @ticket_filter.name if is_custom_filter_ticket?
    respond_to do |format|
      format.html do
        render :partial => "helpdesk/shared/filter_options", :locals => { :current_filter => @ticket_filter }
      end
      format.nmobile do
       render json: { filter_options: get_filter_data }
      end
    end
  end

  def latest_ticket_count # Possible dead code
    index_filter =  current_account.ticket_filters.new(Helpdesk::Filters::CustomTicketFilter::MODEL_NAME).deserialize_from_params(params)       
    ticket_count =  current_account.tickets.permissible(current_user).latest_tickets(params[:latest_updated_at]).where(index_filter.sql_conditions).count(:id)

    respond_to do |format|
      format.html do
        render body: ticket_count
      end
    end
  end
  
  # :nocov:
  #used only in gmail gadget
  def user_tickets
    Rails.logger.info 'bd_logs_for_no_coverage user_tickets method called in helpdesk/tickets_controller.rb'
    @email = params[:email]
    user = current_account.user_emails.user_for_email(@email)
    @items = current_account.tickets.requester_active(user).visible.newest(10)
      .includes(:ticket_states, :ticket_status, :responder, :requester) unless user.nil?
    respond_to do |format|
      format.json do
        render :json => @items.to_json
      end
      format.widget do
        render "user_tickets_itil", :layout => "widgets/contacts"    
      end
    end
  end
  # :nocov:

  # def view_ticket  # dead code, not being used in gmail gadget. Method invocation has to be removed from jas and route.
  #   if params['format'] == 'widget'
  #     @ticket = current_account.tickets.find_by_display_id(params[:id]) # using find_by_id(instead of find) to avoid exception when the ticket with that id is not found.
  #     @item = @ticket
  #     if @ticket.blank?
  #       @item = @ticket = Helpdesk::Ticket.new
  #       @ticket.build_ticket_body
  #       render :new, :layout => "widgets/contacts"
  #     else
  #       if verify_permission
  #         @ticket_notes = @ticket.conversation
  #         @ticket_notes = @ticket_notes.take(3) if @ticket_notes.size > 3
  #         @ticket_notes = @ticket_notes.reverse
  #         @ticket_notes_total = @ticket.conversation_count
  #         render :layout => "widgets/contacts"
  #       else
  #         @no_auth = true
  #         render :layout => "widgets/contacts"
  #       end
  #     end
  #   end
  # end

  def custom_view_save
    # https://freshworks.freshrelease.com/ws/FS/tasks/FS-110947 - Currently we are not filtering user access properly, created bug
    filter = current_account.user_accesses.filter_accesses.find_by(accessible_id: view_context.current_filter)
    # Edit
    if params[:operation] and (params[:operation] == "edit") and !filter.nil?
      filter = filter.accessible
      render :partial => "helpdesk/tickets/customview/new",
             :locals => { :filter_name => filter.name, :visible_to => filter.accessible, :filter_id => filter.id, :operation => 'update_filter'}
    # New
    else
      render :partial => "helpdesk/tickets/customview/new", :locals => {:filter_id => nil, :operation => 'save_filter'}
    end
  end
  
  def custom_search
    params[:html_format] = true unless is_native_mobile? || params[:format].eql?("json")
    tkt = current_account.tickets.permissible(current_user)
    params[:search_preload_models] = card_view_preload_models
    @items = fetch_matching_tickets(tkt)
    @current_view  = params[:filter_name]
    respond_to do|format|
      format.js {
        if !@items[0] && !params[:page].nil? && params[:page] != '1'
          params[:page] = '1' 
          @items = fetch_matching_tickets(tkt)
        end
        render :partial => "custom_search"
      }
      format.nmobile {        
        render json: { results: @items.map(&:to_mob_json_index) }
      }
      format.json do
        render json: { tickets: @items.includes(:ticket_body, :flexifield, :schema_less_ticket, :department, itil_ticket: [:change_cause, :change, :problem]).map { |ticket| ticket.as_json({}, false) }}
      end
    end
  end
  
  def show
    @to_emails = @ticket.to_emails

    @draft = get_tickets_redis_key(draft_key)

    @subscription = current_user && @item.subscriptions.where(user_id: current_user.id).first

    @survey_result = @ticket.survey_results.recently_rated.first

    @page_title = "[##{@ticket.display_id}] #{@ticket.subject}"
     
    respond_to do |format|
      format.html  {
          @ticket_notes = @ticket_notes.reverse
          @ticket_notes_total = @ticket.conversation_count
      }
      format.atom
      format.xml  { 
        render :xml => @item.to_xml  
      }
      format.json {
        hash = @item.as_json
        hash['helpdesk_ticket'].merge!({archived: @item.archive_ticket?}) if Account.current.ticket_archival?
        render json: hash
      }
      format.js
      format.nmobile {
        hash = {}
        if !params[:prop_only]
          hash.merge!(@item.to_mob_json(false,false))
          hash.merge!(current_user.as_json({:only=>[:id], :methods=>[:can_reply_ticket, :can_edit_ticket_properties, :can_delete_ticket, :manage_scenarios,
                                                          :can_view_time_entries, :can_edit_time_entries, :can_forward_ticket, :can_edit_conversation, :can_manage_tickets]}, true))
          hash.merge!(current_account.as_json(:only=> [:id], :methods=>[:timesheets_feature]))                            
          hash.merge!({:subscription => !@subscription.nil?})                                          
          hash.merge!({:reply_emails => @reply_emails})
          hash.merge!({:to_cc_emails => @to_cc_emails})
          hash.merge!({:bcc_drop_box_email => bcc_drop_box_email})
          hash.merge!({:last_reply => bind_last_reply(@ticket, @signature, false, true, true)})
          hash.merge!({:last_forward => bind_last_conv(@ticket, @signature, true)})
          hash.merge!({:reply_template => parsed_reply_template(@ticket,nil)})
          hash['helpdesk_ticket'].merge!({ tags: @ticket.tags.map(&:name) })
          hash['helpdesk_ticket'].merge!({archived: @item.archive_ticket?}) if Account.current.ticket_archival?
          unless @ticket_notes[0].nil?
            ## This has to be changed to full text html in to_mob_json method by the next deployment cycle of mobile team 
            note_json=@ticket_notes[0].to_mob_json
            note_json["note"]["body_html"]=@ticket_notes[0].full_text_html
            hash.merge!(note_json) 
          end
        end
        hash.merge!({:ticket_properties => ticket_props})
        render :json => hash
      }
    end
  end

  # :nocov:
  # Previously this method was used inside the show API.
  # But after removal of mobile format in show, this method is not used.
  def addApprovalDetails
    Rails.logger.info 'bd_logs_for_no_coverage addApprovalDetails method called in helpdesk/tickets_controller.rb'
    app_json={}
    @approval = @ticket.approvals.requested_approvals.where(["member_id = ? OR delegatee_id = ?", current_user.id, current_user.id]).first
    if (@approval.nil?) 
      app_json['approval_status']=-1
    else
      app_json['approval_status']=@approval.approval_status
      if (current_user.id == @approval.member_id)
        app_json['token']=@approval.generate_jwt_token
      elsif (current_user.id == @approval.delegatee_id)
        app_json['token']=@approval.generate_jwt_token(true)
      end
    end
    app_json
  end
  # :nocov:
  
  def prevnext
    @previous_ticket = find_adjacent(:prev)
    @next_ticket = find_adjacent(:next)
  end

  def update
    #old_timer_count = @item.time_sheets.timer_active.size -  we will enable this later
    build_attachments(@item, :helpdesk_ticket, @attachments)
    params[nscname][:tag_names] = params[:helpdesk][:tags].split(',') unless params[:helpdesk].blank? or params[:helpdesk][:tags].nil?
    associate_attachments(@item, params)
    if @item.update_ticket_attributes(params[nscname])
      respond_to do |format|
        format.html { 
          flash[:notice] = t(:'flash.general.update.success', human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase))
          redirect_to item_url 
        }
        format.nmobile do
          render :json => { :success => true, :item => @item }.to_json 
        end
        format.xml { 
          render :xml => @item.to_xml({:basic => true})
        }
        format.json { 
          render :json => request.xhr? ? { :success => true }.to_json  : @item.to_json({:basic => true}) 
        }
      end
    else
      respond_to do |format|
        format.html { 
          flash[:notice] = t(:'flash.general.update.failure', human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase))
          redirect_to item_url }
        format.json {
          result = {:errors=>@item.errors.full_messages }
          render :json => result.to_json
        }
        format.nmobile do
          render :json => { :failure => true, :errors => @item.errors.full_messages }.to_json 
        end
        format.xml {
          render :xml =>@item.errors
        }
      end
    end
  end

  def update_ticket_properties
    params[nscname][:tag_names] = params[:helpdesk][:tags].split(',') unless params[:helpdesk].blank? or params[:helpdesk][:tags].nil?
    collect_fields_to_push_to_ml
    if @item.update_ticket_attributes(params[nscname])
      push_to_ml
      if(params[:redirect] && "true".eql?(params[:redirect]))
        flash[:no_fade_notice] = render_to_string(:partial => '/helpdesk/tickets/close_notice', :formats => [:html], :handlers => [:erb] ).html_safe
      end
      verify_update_properties_permission
      respond_to do |format|
        format.html { 
          flash[:notice] = t(:'flash.general.update.success', human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase))
          redirect_to item_url 
        }
        format.nmobile do
          render json: { success: true , success_message: t(:'flash.general.update.success', human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase)), item: @item }.to_json
        end
        format.xml { 
          render :xml => @item.to_xml({:basic => true})
        }
        format.json { 
          if request.xhr?
            response_body = { priority: @item.priority, tags: @item.tags.map(&:name), responder_id: @item.responder_id, success: true, reload: !privilege?(:edit_ticket_properties, @item), redirect: (params[:redirect] && "true".eql?(params[:redirect])), workspace_id: @item.workspace_id}
            response_body.merge!({
              schedule_id: @item.group&.ocs_schedule_id,
              acknowledged_by_id: @item.acknowledged_by_id,
              acknowledged_at: @item.acknowledged_at&.utc
            }) if @item.oncall_ticket?
            response_body[:planned_effort] = @item.planned_effort if current_account.workload_management_enabled? && @item.planned_effort
            render json: response_body.to_json
          else
            render json: @item.to_json({ basic: true })
          end
        }
      end
    else
      respond_to do |format|
        format.html {  
          closure_rules_errors = construct_closure_rules_error(@item,:toastr_with_links)
          flash[:notice] = t(:'flash.general.update.failure', human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase))
          flash[:no_fade_error] = closure_rules_errors if closure_rules_errors.present?
          redirect_to item_url
        }
        format.nmobile do
          closure_rules_errors = construct_closure_rules_error(@item,:mobile)
          render :json => { failure: true, errors: @item.errors.full_messages ,closure_rules_errors: closure_rules_errors }.to_json 
        end
        format.json { 
          closure_rules_errors = construct_closure_rules_error(@item,:toastr_with_links)
          render :json => { failure: true, errors: @item.errors.full_messages ,closure_rules_errors: closure_rules_errors}.to_json 
        }
        format.xml {
          render :xml =>@item.errors
        }
      end
    end
  end

  # :nocov:
  def assign
    Rails.logger.info 'bd_logs_for_no_coverage assign method called in helpdesk/tickets_controller.rb'
    user = params[:responder_id] ? current_account.users.technicians.find(params[:responder_id]) : current_user 
    bulk_failed_items_hash = {invalid_agent_group_items: [], unprivileged_tickets: @unprivileged_ids, invalid_business_rules_tkts: []}
    assign_ticket user, bulk_failed_items_hash
    failed_tickets = bulk_failed_items_hash.values.flatten
    err_msg = choose_error_string(bulk_failed_items_hash, failed_tickets, "failed_items_assign")
    
    set_failed_items_flash(@items.length, err_msg, bulk_failed_items_hash, user.name)

    respond_to do |format|
      format.html {
        if user === current_user && @items.size == 1
          unless bulk_failed_items_hash.values.flatten.size == 1
            redirect_to helpdesk_ticket_path(@items.first)
          else
            redirect_back(fallback_location: root_path)
          end
        else
          redirect_back(fallback_location: root_path)
        end
      }
      format.xml { render :xml => @items.to_xml({:basic=>true}) }
      format.json { render :json => @items.to_json({:basic=>true}) }
    end

  end

  def close_multiple
    Rails.logger.info 'bd_logs_for_no_coverage close_multiple method called in helpdesk/tickets_controller.rb'
    bulk_failed_items_hash = { invalid_mandatory_fields_tkts: [], invalid_closure_rules_tkts: [], unprivileged_tickets: @unprivileged_ids, invalid_business_rules_tkts: [] }
    status_id = CLOSED
    @items.each do |item|
      begin
        next if item.status.eql?(status_id)
        validate_business_rules(:agent, :edit_form, {status: status_id}, nil, item, false, nil, {render: false})
        bulk_failed_items_hash[:unprivileged_tickets] << item.display_id and next unless current_user.privilege?(:edit_ticket_properties, item)
        item.status = status_id
        mandatory_passed = mandatory_fields_validation(item)
        business_rules_err_flag = item.errors[:business_rules].present?
        if mandatory_passed && !business_rules_err_flag && item.save
            @ticket_ids << item.id if @ticket_ids
        else
          if item.errors[:closure_rules].present?
            bulk_failed_items_hash[:invalid_closure_rules_tkts] << item.display_id
          elsif !mandatory_passed
            bulk_failed_items_hash[:invalid_mandatory_fields_tkts] << item.display_id
          elsif business_rules_err_flag
            bulk_failed_items_hash[:invalid_business_rules_tkts] << item.display_id
          end
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
      end
    end
    respond_to do |format|    
      format.html {
        err_msg = choose_error_string(bulk_failed_items_hash, bulk_failed_items_hash.values.flatten, "failed_tickets_close")
        set_failed_items_flash(@items.length, err_msg, bulk_failed_items_hash)
        redirect_to helpdesk_tickets_path
      }
      format.nmobile do
        failed_tickets = bulk_failed_items_hash.values.flatten
        response_hash = {success: failed_tickets.empty?, success_message: Sanitize.clean(render_to_string(partial: '/helpdesk/tickets/failed_tickets_flash',
                                                      formats: [:html], locals: {updated_items_count: (@items.length - failed_tickets.length), bulk_failed_items_hash: bulk_failed_items_hash, scoper: scoper, msg: "failed_tickets_close", user: nil })).squish }
        response_hash[:failed_tickets] = failed_tickets  if failed_tickets.present?
        render json: response_hash.to_json
      end
      #format.mobile response is temporary, this will be changed in the next mobile app version release
      format.xml {  render :xml =>@items.to_xml({:basic=>true}) }
      format.json {  render :json =>@items.to_json({:basic=>true}) }

    end
  end
  # :nocov:
 
  def pick_tickets
    bulk_failed_items_hash = {invalid_agent_group_items: [], unprivileged_tickets: @unprivileged_ids, invalid_business_rules_tkts: []}
    assign_ticket current_user, bulk_failed_items_hash
    failed_tickets = bulk_failed_items_hash.values.flatten
    err_msg = choose_error_string(bulk_failed_items_hash, failed_tickets, "failed_pick_items")
    set_failed_items_flash(@items.length, err_msg, bulk_failed_items_hash)

    respond_to do |format|
      format.html { redirect_back(fallback_location: root_path) }
      format.xml { render :xml => @items.to_xml({:basic=>true}) }
      format.nmobile do
        response_hash = { success: bulk_failed_items_hash.values.flatten.empty?, success_message: Sanitize.clean(render_to_string(partial: '/helpdesk/tickets/failed_tickets_flash',
                                                      formats: [:html], locals: { updated_items_count: (@items.length - bulk_failed_items_hash.values.flatten.length), bulk_failed_items_hash: bulk_failed_items_hash, scoper: scoper, msg: "failed_tickets_bulk_update", user: current_user.name })).squish }
        response_hash[:invalid_agent_group_items] = bulk_failed_items_hash[:invalid_agent_group_items] if bulk_failed_items_hash[:invalid_agent_group_items].present?
        response_hash[:unprivileged_tickets] =  bulk_failed_items_hash[:unprivileged_tickets] if bulk_failed_items_hash[:unprivileged_tickets].present?
        render json: response_hash.to_json
      end
      
      format.json { render :json=>@items.to_json({:basic=>true}) }
    end
  end

  def execute_scenario
    va_rule = current_account.scn_automations.find(params[:scenario_id])
    if va_rule.visible_to_me?
      scenario_params = convert_scenario_actions_to_param(va_rule, @item)
      validate_business_rules(:agent, :edit_form, scenario_params, nil, @item, false, nil, {render: false}) if scenario_params.present?
      render_br_error_scenario_automation and return if @item.errors[:business_rules].any?
      va_rule.trigger_scenario(@item, current_user, :inline)
      @item.skip_closure_rules = true
      @item.save
      # enqueuing since trigger_actions will be excluding all the async operations like add_task and add_comment
      unless va_rule.async_actions_set.empty?
        SidekiqWorker.enqueue(Admin::ScenarioExecution, {account_id: current_account.id, ticket_id: @item.id,
                                                       user_id: current_user.id, scenario_id: params[:scenario_id],
                                                         async_actions: va_rule.async_actions_set.to_a})
      end
      @item.create_activity(current_user, 'activities.tickets.execute_scenario.long',
                            { 'scenario_name' => va_rule.name }, 'activities.tickets.execute_scenario.short')
      @va_rule_executed = va_rule
      respond_to do |format|
        format.html {
          flash[:notice] = render_to_string(partial: '/helpdesk/tickets/execute_scenario_notice',
                                                    locals: { actions_executed: scenario_activities, rule_name: va_rule.name }).html_safe
          redirect_back(fallback_location: root_path)
        }
        format.nmobile do
          render json: {success: true, id: @item.id, actions_executed: scenario_activities, rule_name: va_rule.name , success_message: t("activities.tag.execute_scenario", rule_name: va_rule.name) }.to_json
        end
        format.json { render :json => @item }
        format.js {
          flash[:notice] = render_to_string(partial: '/helpdesk/tickets/execute_scenario_notice',
                                                    locals: { actions_executed: scenario_activities, rule_name: va_rule.name }).html_safe
        }
      end
    else
      flash[:warning] = I18n.t("admin.automations.failure")
      respond_to do |format|
        format.html {
          redirect_to @item
        }
        format.js
        format.nmobile do
          render :json => { :failure => true,
                            :rule_name => I18n.t("admin.automations.failure") }.to_json
        end
      end
    end
  end
  
  # :nocov:
  def spam
    Rails.logger.info 'bd_logs_for_no_coverage spam method called in helpdesk/tickets_controller.rb'
    req_list = []
    bulk_failed_items_hash = {unprivileged_tickets: @unprivileged_ids}
    @items.each do |item|
      item.spam = true 
      req = item.requester
      req_list << req.id if req.is_real_customer?
      item.save
    end
    flash_type = :no_fade_notice
    failed_items = bulk_failed_items_hash.values.flatten
    if failed_items.present?
      flash[:bulk_failed_items_hash] = bulk_failed_items_hash.present? && bulk_failed_items_hash
      flash_type = :no_fade_error
    end
    @restorable = true
    block_users_msg_needed = req_list.present? && privilege?(:delete_contact)
    flash[flash_type] = render_to_string(partial: '/helpdesk/shared/flash/delete_notice', formats: [:html], locals: { scoper: scoper, bulk_failed_items_hash: bulk_failed_items_hash, success_msg: 'mod_spam', failure_msg: 'failed_item_spam', undo_action: :unspam, block_users_msg: block_users_msg_needed, msg: flash_content('block_users'), users_list: req_list })
    respond_to do |format|
      format.html { redirect_to redirect_url  }
      format.js
      format.nmobile do
        response_hash = { success: failed_items.empty?, success_message: Sanitize.clean(render_to_string(partial: '/helpdesk/shared/flash/delete_notice', formats:[:html], locals: { scoper: scoper, bulk_failed_items_hash: bulk_failed_items_hash,
                          success_msg: 'mod_spam', failure_msg: 'failed_item_spam', undo_action: :unspam, block_users_msg: block_users_msg_needed, msg: flash_content('block_users'), users_list: req_list })).squish }
        response_hash[:unprivileged_tickets] =  bulk_failed_items_hash[:unprivileged_tickets] if bulk_failed_items_hash[:unprivileged_tickets].present?
        render json: response_hash.to_json
      end
    end
  end

  def unspam
    Rails.logger.info 'bd_logs_for_no_coverage unspam method called in helpdesk/tickets_controller.rb'
    restored_tickets= 0
    bulk_failed_items_hash = {unprivileged_tickets: @unprivileged_ids}
    @items.each do |item|
      item.spam = false
      restored_tickets += 1 if item.save
      #mark_requester_deleted(item,false)
    end
    flash_type = :notice
    failed_items = bulk_failed_items_hash.values.flatten
    if failed_items.present?
      flash[:bulk_failed_items_hash] = bulk_failed_items_hash.present? && bulk_failed_items_hash
      flash_type = :no_fade_error
    end
    flash[flash_type] = render_to_string(partial: '/helpdesk/shared/flash/restore_notice', formats: [:html], contacts: @items, locals: { scoper: scoper, bulk_failed_items_hash: bulk_failed_items_hash, restored_items: restored_tickets, success_msg: 'mod_unspam', failure_msg: 'failed_item_unspam' })
    respond_to do |format|
      format.html { (@items.size == 1 && @failed_items.blank?) ? redirect_to(helpdesk_ticket_path(@items.first)) : redirect_back(fallback_location: root_url) }
      format.js
      format.nmobile do
        response_hash = { success: failed_items.empty?, success_message: Sanitize.clean(render_to_string(partial: '/helpdesk/shared/flash/restore_notice', formats: [:html], contacts: @items, locals: { scoper: scoper, bulk_failed_items_hash: bulk_failed_items_hash,
                         restored_items: restored_tickets, success_msg: 'mod_unspam', failure_msg: 'failed_item_unspam' })).squish }
        response_hash[:unprivileged_tickets] =  bulk_failed_items_hash[:unprivileged_tickets] if bulk_failed_items_hash[:unprivileged_tickets].present?
        render json: response_hash.to_json
      end
    end
  end
  # :nocov:

  def delete_forever
    ids = (params[:ids] || [params[:id]]).map(&:to_i) # to_i is used to avoid sql injection
    condition_clause = <<-SQL
    UPDATE helpdesk_schema_less_tickets st
    INNER JOIN helpdesk_tickets ON st.ticket_id = helpdesk_tickets.id AND st.account_id = ?
    SET st.#{Helpdesk::SchemaLessTicket.trashed_column} = 1
    WHERE helpdesk_tickets.display_id IN (?) AND helpdesk_tickets.deleted = 1 AND helpdesk_tickets.account_id = ?
    SQL
    sanitized_sql = ActiveRecord::Base.sanitize_sql_array([get_condtional_clause(condition_clause), current_account.id, ids, current_account.id])
    ActiveRecord::Base.connection.execute(sanitized_sql)
    SidekiqWorker.enqueue(Workers::ClearAllTrash, { account_id: current_account.id })
    flash[:notice] = render_to_string(inline: t("flash.tickets.delete_forever.success"))
    respond_to do |format|
      format.html { redirect_back(fallback_location: root_path) }
      format.nmobile { render json: { success: true, success_message: render_to_string(inline: t("flash.tickets.delete_forever.success")) } }
    end
  end

  def empty_trash
    condition_clause = "update helpdesk_schema_less_tickets
     st inner join helpdesk_tickets  on st.ticket_id= helpdesk_tickets.id and st.account_id=#{current_account.id}
       set st.#{Helpdesk::SchemaLessTicket.trashed_column} = 1 
       where helpdesk_tickets.deleted=1 and helpdesk_tickets.account_id=#{current_account.id}"
    ActiveRecord::Base.connection.execute(get_condtional_clause(condition_clause))
    SidekiqWorker.enqueue(Workers::ClearAllTrash, {:account_id => current_account.id} )
    flash[:notice] = t(:'flash.tickets.empty_trash.success')
    redirect_back(fallback_location: root_path)
  end

  def empty_spam # Possible dead code
    Helpdesk::Ticket.where(spam: true).destroy_all
    flash[:notice] = t(:'flash.tickets.empty_spam.success')
    redirect_back(fallback_location: root_path)
  end
  
  def change_due_by        
    due_date = get_due_by_time   
    update_success = true 
    unless @item.update({:due_by => due_date, :manual_dueby => true})      
      update_success = false
      flash[:error] = @item.errors.messages[:base]
      @item.reload
    end
    respond_to do |format|
      format.any(:html,:js) {
        render :partial => "/helpdesk/tickets/show/due_by", :object => @item.due_by
      }
      format.nmobile {
          render :json => {:success => update_success, :msg => @item.errors.full_messages }
      }

    end
  end  
  
  def get_due_by_time
    due_date_option = params[:due_date_options]
    due_by_time = params[:due_by_date_time] 

    case due_date_option.to_sym()
    when :today
      Time.zone.now.end_of_day
    when :tomorrow
      Time.zone.now.tomorrow.end_of_day
    when :thisweek
      Time.zone.now.end_of_week
    when :nextweek
      Time.zone.now.next_week.end_of_week
    else
      Time.parse(due_by_time).to_fs(:db)
    end
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def quick_assign
    flag = true
    closure_rules_flag = true
    return unless allowed_quick_assign_fields.include?(params[:assign])
      unless params[:assign].eql?('agent'.freeze)
        @item.safe_send("#{params[:assign]}=", params[:value])
        if params[:assign].eql?('status') && RESOLVED_STATUSES.include?(params[:value].to_i)
          flag = mandatory_fields_validation(@item)
          closure_rules_validation(@item)
          @item.skip_closure_rules = true
          closure_rules_flag = @item.errors.blank?
        end
      else
        @item.responder = nil
        @item.responder = current_account.users.find(params[:value]) unless params[:value] == "-"
      end
      if flag && closure_rules_flag
        @item.save
        response_hash = { success: true }
      else
        response_hash = { success: false }
        if is_native_mobile?
          error_msg = construct_closure_rules_error(@item, :mobile)
          response_hash[:closure_rules_errors] = error_msg
          unless flag
            mandatory_error_hash = Hash.new
            mandatory_error_hash["error_type"] = "mandatory_fields"
            mandatory_error_hash["error_value"] = t("closure_rules.ticket_errors.mandatory_fields")
            response_hash[:mandatory_fields_error] = mandatory_error_hash
          else
            response_hash[:mandatory_fields_error] = nil
          end
        else
          @item.errors.add(:closure_rules, {"mandatory_fields" => t("closure_rules.ticket_errors.mandatory_fields")}) unless flag
          failed_ticket_flash = construct_closure_rules_error(@item, :toastr_without_links)
          response_hash[:failed_ticket_flash] = failed_ticket_flash
        end
      end
      render json: response_hash
  end

  def edit
    redirect_to @ticket
  end

  def new
    @item.build_ticket_body
    @item.workspace_id = Workspace.mode_based_workspace_id
    if params['format'].eql?('widget')
      render :layout => 'widgets/contacts'
    elsif params['format'].eql?('sidepanel')
      render :partial => 'itil/sidepanel/get_ticket_form', formats: :html
    end
  end
 
  def create
    cc_emails = fetch_valid_emails(params[:cc_emails])
    #Using .dup as otherwise its stored in reference format(&id0001 & *id001).
    @item.cc_email = {:cc_emails => cc_emails, :fwd_emails => [], :reply_cc => cc_emails.dup, :tkt_cc => cc_emails.dup}
    @item.source = Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:phone] if @item.source == 0
    @item.status = CLOSED if save_and_close?
    @item.display_id = params[:helpdesk_ticket][:display_id]
    @item.email = params[:helpdesk_ticket][:email]
    @item.group = current_account.groups.find_by(id: params[:helpdesk_ticket][:group_id]) if params[:helpdesk_ticket][:group_id].present?

    build_attachments(@item, :helpdesk_ticket, @attachments)
    associate_attachments(@item, params)
    @item.tag_names = params[:helpdesk][:tags].split(',') unless params[:helpdesk].blank? or params[:helpdesk][:tags].blank?
    persist_states_for_api
    if @item.save_ticket
      post_persist
      notify_cc_people cc_emails unless cc_emails.blank? 
    else
      if @item.errors[:closure_rules].present?
        @closure_rules_error_msg = t("closure_rules.ticket_errors.create_ticket")
        @item.errors.delete(:closure_rules)
      end
      create_error
    end
  end

  ## API to import resolved and closed ticket details
  def persist_states_for_api
    if params[:format].eql?('json')
      @item.ticket_states = Helpdesk::TicketState.new
      
      # Overriding created_at in case of ticket import
      states_created_at  = convert_to_time(params[:helpdesk_ticket][:created_at])
      @item.ticket_states.created_at = states_created_at if !states_created_at.nil?
      
      if params.key?(:resolved_at) or params.key?(:closed_at)
        resolved_at = convert_to_time(params[:resolved_at])
        closed_at = convert_to_time(params[:closed_at])

        if @item.status == RESOLVED and !resolved_at.nil?
          @item.ticket_states.resolved_at = resolved_at
        elsif @item.status == CLOSED and !closed_at.nil?
          @item.ticket_states.resolved_at = @item.ticket_states.closed_at = closed_at
        end
      end
      
    end
  end

  def convert_to_time(time_string)
    time = nil

    # Store previous TZ:
    old_tz = Time.zone
    Time.zone = "UTC"

    begin
      # Parse time with default TZ set as UTC:
      time = time_string.nil? ? nil : Time.parse(time_string)
    rescue ArgumentError
      puts "Time format mismatch. Start time and end time should be like #{Time.now.to_formatted_s(:db)}"
    ensure
      # Reset to previous TZ:
      Time.zone = old_tz
    end
    time
  end

  def close
    status_id = CLOSED
    #@old_timer_count = @item.time_sheets.timer_active.size - will enable this later..not a good solution
    if @item.update(:status => status_id)
      respond_to do |format|
        format.html { 
          flash[:no_fade_notice] = render_to_string(:partial => '/helpdesk/tickets/close_notice')
          redirect_to redirect_url  
        }
          format.nmobile {  render json: { success: true, success_message: t("helpdesk.tickets.close_notice.ticket_has_been_cloased") }.to_json }
       end
    else
      flash[:error] = t("helpdesk.flash.closing_the_ticket_failed")
      respond_to do |format|
        format.html { closure_rules_errors = construct_closure_rules_error(@item,:toastr_with_links)
                      flash[:no_fade_error] = closure_rules_errors if closure_rules_errors.present?
                      redirect_back(fallback_location: root_path)  }
        format.nmobile {  render json: { success: false, closure_rules_errors: construct_closure_rules_error(@item, :mobile) }.to_json }
      end
    end
  end
 
  def get_solution_detail
    sol_desc = current_account.solution_articles.find(params[:id])
    render body: sol_desc.description || ""
  end

  def latest_note
    ticket = current_account.tickets.permissible(current_user).find_by(display_id: params[:id])
    if ticket.nil?
      render body: t("flash.general.access_denied")
    else
      render :partial => "/helpdesk/shared/ticket_overlay", :locals => {:ticket => ticket}
    end
  end

  def save_draft
    count = 0
    tries = 3
    begin
      params[:draft_data] = Helpdesk::HtmlSanitizer.clean(params[:draft_data])
      set_tickets_redis_key(draft_key, params[:draft_data])
    rescue Exception => e
      NewRelic::Agent.notice_error(e,{:key => draft_key, 
        :value => params[:draft_data],
        :description => "Redis issue",
        :count => count})
      if count<tries
          count += 1
          retry
      end
    end
    head :ok
  end

  def clear_draft
    remove_tickets_redis_key(draft_key)
    head :ok
  end

  # def activities
  #   return activity_json if request.format == "application/json"
  #   if params[:since_id].present?
  #     activity_records = @item.activities.activity_since(params[:since_id])
  #   elsif params[:before_id].present?
  #     activity_records = @item.activities.activity_before(params[:before_id])
  #   else
  #     activity_records = @item.activities.newest_first.first(3)
  #   end

  #   @activities = stacked_activities(activity_records.reverse)
  #   @total_activities =  @item.activities_count
  #   if params[:since_id].present? or params[:before_id].present?
  #     render :partial => "helpdesk/tickets/show/activity.html.erb", :collection => @activities
  #   else
  #     render :layout => false
  #   end
  # end

  def status
    render partial: 'helpdesk/tickets/show/status', locals: {ticket: @ticket}
  end

  # :nocov:
  def summary
    Rails.logger.info 'bd_logs_for_no_coverage summary method called in helpdesk/tickets_controller.rb'
    view_name = params[:view_name] || "new_and_my_open"
    count = {:error => "Unsupported view name"}
    if SUPPORTED_VIEW.include? view_name.to_sym
      count = {:view_count => filter_count(view_name.to_sym)}
    end
    respond_to do |format|
      format.json{ 
        render :json => count.to_json       
      }
      format.xml {
        render :xml => count.to_xml(:root => :count)
      }
      format.any {
       render_404
      }
    end
  end

  def fetch_all_children
    Rails.logger.info 'bd_logs_for_no_coverage fetch_all_children method called in helpdesk/tickets_controller.rb'
    parent_ticket = current_account.tickets.find_by_param(params[:id], current_account)
    child_tickets = parent_ticket.minor_tickets.select("helpdesk_tickets.id, display_id, subject, status, priority, group_id, 
      requester_id, responder_id, source, urgency, impact") if parent_ticket.major_ticket?
    render json: (child_tickets || []).to_json({:tailored_json => true})
  end
  
  def apply_template
    Rails.logger.info 'bd_logs_for_no_coverage apply_template method called in helpdesk/tickets_controller.rb'
    respond_to do |format|
      format.js { 
        
        @item = @ticket = current_account.tickets.new
        @item.build_tkt_and_othr_assns
        @template  = current_account.ticket_templates.find_by(id: params[:template_id])
        @template  = nil unless @template and @template.visible_to_me?

        if @template.present?
          @all_attachments = @template.attachments
          @cloud_files = @template.cloud_files
          @cmdb_requests = @template.cmdb_requests
          @item.ticket_field_values = @template.template_data
          @item.ticket_body.description_html = @template.data_description_html
        else
          flash[:notice] = t('ticket_templates.not_available')
        end
        render :partial => "/helpdesk/tickets/apply_template" }
      format.json {
        render :json => { ticket_properties: ticket_props, ticket_attachments: @all_attachments } 
      }
      format.nmobile {
        render :json => { ticket_properties: ticket_props, ticket_attachments: @all_attachments }
      }
   end
  end

  def similar_tickets_details_modal
    Rails.logger.info 'bd_logs_for_no_coverage similar_tickets_details_modal method called in helpdesk/tickets_controller.rb'
    render partial: 'helpdesk/tickets/components/similar_tickets_details_modal'
  end
# :nocov:

def ticket_properties
  apply_template
end

  protected
  
    def item_url
      return new_helpdesk_ticket_path if params[:save_and_create]
      return helpdesk_tickets_path if save_and_close?
      @item
    end
  
    def after_destroy_url
      redirect_url
    end
  
    def redirect_url
      helpdesk_tickets_path
    end

    def process_item
       @item.spam = false
       flash[:notice] = render_to_string(:partial => '/helpdesk/tickets/save_and_close_notice') if save_and_close?
    end

    def assign_ticket(user, bulk_failed_items_hash)
      agent_groups = user.groups.where(agent_groups: { observer: false }).pluck(:id)
      @items.each do |item|
        validate_business_rules(:agent, :edit_form, {"responder_id": user.id}, nil, item, false, nil, {render: false})
        bulk_failed_items_hash[:invalid_business_rules_tkts] << item.display_id and next if item.errors[:business_rules].present?
        if item.group_id.nil? || agent_groups.include?(item.group_id)
          item.responder = user
          #item.train(:ham) #Temporarily commented out by Shan
          item.save
        else
          bulk_failed_items_hash[:invalid_agent_group_items] << item.display_id
        end
      end
    end

    def choose_layout 
      return PRINT_LAYOUT if action_name == PRINT_LAYOUT
      super
    end

    # :nocov:
    # no usage of this method
    def get_updated_ticket_count
      Rails.logger.info 'bd_logs_for_no_coverage get_updated_ticket_count method called in helpdesk/tickets_controller.rb'
      t('ticket_verb', :count => @items.length)
    end
  # :nocov:

  def load_email_params
    @signature = current_user.agent.signature_value || ""
    @ticket ||= current_account.tickets.find_by(display_id: params[:id])
    @email_config = @ticket.workspace.primary_email_config
    @reply_emails = @ticket.workspace.from_emails
    @selected_reply_email = @ticket.workspace.personalized_email_replies_enabled? ? @ticket.friendly_reply_email_personalize(current_user.name) : @ticket.selected_reply_email
  end

  def load_conversation_params
    @conv_id = params[:note_id]
    @note = @ticket.notes.visible.find_by(id: @conv_id) unless @conv_id.nil?
  end

  def load_reply_to_all_emails
    default_notes_count = "nmobile".eql?(params[:format])? 1 : 3
    includes_arr = [:survey_result, :user, :attachments, :schema_less_note, :cloud_files, is_native_mobile? ? :note_body : :note_lite_body]
    includes_arr << :phone_call if params[:action].to_sym == :show && current_account.freshcaller_linked?
    @ticket_notes = @ticket.conversation(nil,default_notes_count,includes_arr)
    reply_to_all_emails
  end

  def load_by_param(id)
    current_account.tickets.find_by_param(id,current_account)
  end

  private

  def allowed_permit_action?
    [:create, :update, :update_ticket_properties, :apply_workspace].include?(action_name.to_sym)
  end

  def accessible_except_keys
    :type
  end

    def customer? # Handles show call for cases without user_session and from customer portal
      current_user.nil? || current_user.customer?
    end

    def collect_fields_to_push_to_ml
      return unless @item.show_ml_tfs?
      @item.show_ml_tfs= false
      @fields_hash = Config.ml_tfs_config[:fields].each_with_object({}) { |key,obj| 
        obj[key] = params[:helpdesk_ticket][key] 
      }
      @fields_hash[:predicted] = @item.ml_tfs_attributes[:fields]
      @fields_hash[:id] = @item.id
    end

    def push_to_ml
      SidekiqWorker.enqueue(Ml::TicketFieldSuggester::Feedback, @fields_hash) if @fields_hash
    end

    def choice_id_mapping_for_api
      # for ticket api v1. multiselect fields value to id conversion
      return unless request.format.json?
      custom_fields = params[:helpdesk_ticket].dig(:custom_field) || {}
      return unless custom_fields.present?
      ParamsHelper.convert_values_to_ids(@item, custom_fields)
      @item.custom_field = (@item.custom_field || {}).merge!(custom_fields) if action_name.to_sym == :create
    end

    def freshcaller_request?
      params[:internal_api_call].eql?("true".freeze)
    end

    def load_items_for_delete_restore
      symbol = params[:ids] ? :ids : :id
      includes =  [ { :flexifield => [:flexifield_def] },
                        :ticket_states,
                        {:group => [:business_calendar] },
                        :requester,
                        :itil_ticket,
                        :schema_less_ticket,
                        :integrated_resources,
                        :responder
                        ]
      includes += [:cmdb_requests]  if params[:action].to_sym.eql? :destroy
      @items = scoper.includes(includes).find_all_by_param(params[symbol]) 
      self.instance_variable_set('@' + cname.pluralize, @items)
    end

    def load_items_for_closure
      @items = scoper.where(display_id: params[:ids]).includes([
        { flexifield: :flexifield_def }, { schema_less_ticket: :sla_policy },
        :ticket_states, :ticket_status, :requester,
        :responder, :itil_ticket, { group: :business_calendar },
        :email_config, :subscriptions, :integrated_resources, :running_time_sheets,
      ]) if params[:ids]
    end
    
    def run_api_req_on_replica
      if api_call? 
        run_on_replica { yield }
      else
        yield
      end
    end
    
    def check_trial_customers_limit
      SpamWatcher::Analyser.limit_tracker(current_account, params)
    end

    def ci_assoc_via_api
      return unless params[:associate_ci].present? && current_account.ham_enabled?
      val_arr = params[:associate_ci].to_h.map { |k, v| "#{k} => #{v}" }
      attached_asset = associate_ci(@item,val_arr)
      render :json => { :success => false, :errors => "Either you do not have access to the item or it does not exist"  } if attached_asset.nil?  
    end
    
    def reply_to_all_emails
      if @ticket_notes.blank?
        @to_cc_emails = @ticket.reply_to_all_emails
      else
        @to_cc_emails = @ticket.current_cc_emails
      end
    end

    def allowed_quick_assign_fields
      %w(agent status priority)
    end

    def build_ticket_body_attributes
      if params[:helpdesk_ticket][:description] || params[:helpdesk_ticket][:description_html]
        unless params[:helpdesk_ticket].has_key?(:ticket_body_attributes)
          ticket_body_hash = {:ticket_body_attributes => { :description => params[:helpdesk_ticket][:description],
                                  :description_html => params[:helpdesk_ticket][:description_html] }} 
          params[:helpdesk_ticket].merge!(permit_hash(ticket_body_hash)).tap do |t|
            t.delete(:description) if t[:description]
            t.delete(:description_html) if t[:description_html]
          end 
        end 
      end
    end

    def validate_ticket_params
      return unless request.format.json?
      return unless params[:helpdesk_ticket].nil? || ( params[:helpdesk_ticket][:email].nil? && params[:helpdesk_ticket][:requester_id].nil? && params[:action].to_sym == :create)
      respond_to do |format|
        format.json { render json: { invalid_params: true }.to_json, status: :bad_request and return }
      end
    end

    def sanitize_ticket_params
      @attachments = params[:helpdesk_ticket].delete(:attachments)
    end

    def verify_permission
      if @items.present?
        @item ||= @items.first
      end
      verified = true
      return verified if @item.nil?
      unless current_user && current_user.has_ticket_permission?(@item) && !@item.trashed
        verified = false
        flash[:notice] = t("flash.general.access_denied") 
        if request.xhr?
          render json: { access_denied: true }
        else
          respond_to do |format|
            format.html { redirect_to helpdesk_tickets_url }
            format.json { access_denied }
          end
        end
      end
      verified
    end

    def load_ticket
      return access_denied unless current_user
      fetch_ticket
      @ticket || raise(ActiveRecord::RecordNotFound)
      load_or_show_error
    end

    def fetch_ticket
      @ticket = @item = load_by_param(params[:id]) || load_archived_ticket(params[:id])
    end

    def load_archive_supported_actions
      [:show]
    end

    def load_archived_ticket(id)
      fetch_archived_entity(id, true, true)
    end

    def load_or_show_error
      unless current_user.agent?
        return redirect_to support_ticket_url(@ticket)
      else
        return helpdesk_restricted_access_redirection(@ticket, 'flash.agent_as_requester.ticket_show') if @ticket.restricted_in_helpdesk?(current_user)
        return helpdesk_restricted_access_redirection(@ticket, 'flash.general.access_denied', false) if (!current_user.has_ticket_permission?(@ticket) || @ticket.trashed)
      end
    end

    def verify_update_properties_permission
      if @ticket.restricted_in_helpdesk?(current_user)
        flash[:notice] = "#{I18n.t('flash.agent_as_requester.ticket_show')} #{I18n.t('flash.agent_as_requester.view_ticket_on_portal', support_ticket_link: support_ticket_url(@ticket))}".html_safe
        params[:redirect] = "true" if request.xhr?
      elsif (current_user.nil? || !current_user.has_ticket_permission?(@ticket) || @ticket.trashed)
        flash[:notice] = t('flash.general.access_denied')
        params[:redirect] = "true" if request.xhr?
      end
    end

    def verify_ticket_permission_by_id
      ticket = current_account.tickets.find_by(id: params[:id])
      verify_ticket_permission(ticket, true)
    end
 
  def save_and_close?
    !params[:save_and_close].blank?
  end

  def check_ticket_status
    respond_to do |format|
      format.html{
        if params["helpdesk_ticket"]["status"].blank?
          flash[:error] = t("change_deleted_status_msg")
          redirect_to item_url
        end
      }
      format.any(:xml, :nmobile, :json) do
        params["helpdesk_ticket"]["status"] ||= @item.status
      end
    end
  end

  def handle_send_and_set
    @item.send_and_set = params[:send_and_set].present?
  end

  def handle_set_status
    status_val = params.delete(:set_status)
    params['helpdesk_ticket']['status'] = status_val if status_val.present?
  end

  def handle_group_assignment
    return unless api_call? and params[nscname][:group_id].present?
    @item.group = current_account.groups.find_by(id: params[nscname][:group_id])
    params[nscname].delete(:group_id)
  end

  def draft_key
    HELPDESK_REPLY_DRAFTS % { :account_id => current_account.id, :user_id => current_user.id, 
      :ticket_id => @ticket.id}
  end
  
  def set_selected_tab
    @selected_tab = :tickets
  end

  def validate_manual_dueby
    if(@item.manual_dueby && params[nscname].key?(:due_by) && params[nscname].key?(:frDueBy))
      unless validate_date(params[nscname][:due_by]) && validate_date(params[nscname][:frDueBy])
        respond_to do |format|
          format.json { 
            render :json => { :update_failure => true, :errors => I18n.t('date_invalid') }.to_json and return
          }
          format.xml {
            render :xml => { :update_failure => true, :errors => I18n.t('date_invalid') }.to_xml and return
          }
          format.html { render body: I18n.t('date_invalid') and return }
        end
      end
    else
      params[nscname].extract!(:due_by, :frDueBy)
    end
  end

  def validate_date(date_string)
    begin
      date = Date.parse(date_string)
    rescue
      return false
    end
  end 

  def load_sort_order
    allowed_sort_fields = ::Ticket::TicketsFilter.sort_fields_options.map { |sort_field| sort_field[1] }
    params[:wf_order] = allowed_sort_fields.include?(view_context.current_wf_order) ? view_context.current_wf_order : ::Ticket::TicketsFilter::DEFAULT_SORT
    params[:wf_order_type] = ::Ticket::TicketsFilter::SORT_ORDER_FIELDS_BY_KEY.fetch(view_context.current_wf_order_type, ::Ticket::TicketsFilter::DEFAULT_SORT_ORDER)
  end

  def flash_content(msg)
    msp_content_change(msg)
  end

  def assign_requested_for
    return unless TicketConstants.request_ticket_type?(params[:helpdesk_ticket][:ticket_type])
    requested_for = current_account.users.find_by(id: params[:requested_for_id]) if params[:requested_for_id].present?
    requested_for ||= User.get_user_with_email(params[:requested_for_email]) if params[:requested_for_email].present?
    @item.service_requested_for = requested_for if requested_for
  end

  def scenario_activities
    RuleEngine::Action.activities
  end

  def show_ml_tfs?
     return false if current_user&.business_agent?
     Helpdesk::Filters::CustomTicketFilter::HIDE_ML_PREDICTION.include?(params[:filter_name])
  end

  def ticket_filter
     view_context.current_filter
  end

  def get_condtional_clause(condition_clause)
    condition_clause += " and #{ Workspace::PermissibleQuery::Tickets.build(current_user, :delete_ticket) }"
    condition_clause
  end

  def render_business_rule_error
    respond_to do |format|
      format.html do
        @item.errors.delete(:business_rules)
        flash[:no_fade_error] = @br_err_msg
        if (@action || @_action_name.to_sym) == :update
          redirect_to item_url
        else
          redirect_to action: :new
        end
      end
      format.nmobile { render json: {failure: true, errors: @item.errors.full_messages, business_rule_errors: @br_err_msg}.to_json }
      format.js  { render json: {errors: @item.errors, business_rules_errors: @br_err_msg} }
      format.json { render json: {failure: true, errors: @item.errors.full_messages, business_rule_errors: @br_err_msg}.to_json }
    end
  end

  def render_br_error_scenario_automation
    br_err_msg = @item.errors[:business_rules].first
    flash[:no_fade_error] = br_err_msg
    respond_to do |format|
      format.js { render :execute_scenario, formats: [:rjs] }
      format.nmobile { render json: { success: false, success_message: br_err_msg }.to_json }
      format.json { render json: { success: false, success_message: br_err_msg }.to_json }
    end
  end

  def choose_error_string(failed_tickets_hash, total_failed_tickets, default_msg)
    if failed_tickets_hash[:invalid_business_rules_tkts].any?
      if total_failed_tickets.length == failed_tickets_hash[:invalid_business_rules_tkts].length
        default_msg = "#{default_msg}_br"
      end
    end
    default_msg
  end

  def sidepanel_format?
    params[:format].eql?('sidepanel')
  end

  def redirect_to_ember_url
    redirect_to Ticket::PathHelper.ember_path(params)
  end

  def accessible_workspace
    return if params.dig(nscname, :workspace_id).blank?
    privilege = params[:action].eql?('update') ? :edit_ticket_properties : :manage_tickets
    accessible_ws = User.current.user_workspaces(privilege)
    return access_denied if accessible_ws.pluck(:display_id).exclude?(params.dig(nscname, :workspace_id).to_i)
  end

  def redirect_to_support_url
    return if !current_user.has_customer_ticket_permission?(fetch_ticket)
    redirect_to support_ticket_url(params[:id])
  end

  def accessible_permit_keys
    [:workspace_id] | super
  end
end
