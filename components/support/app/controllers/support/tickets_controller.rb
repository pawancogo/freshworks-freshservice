class Support::TicketsController < SupportController
  #validates_captcha_of 'Helpdesk::Ticket', :only => [:create]
  helper SupportTicketControllerMethods
  include SupportTicketControllerMethods 
  include Support::TicketsHelper
  include ExportCsvUtil
  include ::Ticket::Mobile::Controllers
  include ConversationHelperMethods
  include SupportTicketApiMethods
  include Search::UserSearch
  include SupportCisMethods
  include Support::V2::ResponseRenderer
  include Itil::ApprovalHelperMethods
  include ArchivalConcern
  include StrongParams::Ticket
  include Support::Tickets::ShareTicketMethods
  include Support::Itam::CiValidationChecks
  include ::PortalSelector::ControllerMethods

  skip_before_action :verify_authenticity_token, unless: :verify_auth_token?

  before_action :validate_params, :validate_mandatory_fields, only: [:create]

  before_action :init_new_ticket, only: [:new, :apply_workspace]

  before_action only: [:new, :create] do |c|
    c.check_portal_scope :anonymous_tickets
  end

  before_action(only: [:get_requester_cis, :get_all_cis, :search_assets_mobile]) { |c| c.requires_feature :cmdb }

  before_action :clean_params, only: [:update]
  
  before_action :require_user, only: [:show, :index, :filter, :close, :update, :add_people, :get_requester_cis, :get_all_cis, :search_assets_mobile, :search_cc_emails]

  # Ticket object loading
  before_action :build_tickets, only: [:index, :filter]
  before_action :load_item, only: [:show, :update, :close, :add_people, :view_tab]
  before_action :check_user_permission, only: [:show]
  before_action :set_native_mobile, only: [:filter, :create, :close, :update, :show, :load_reply_to_all_emails]
  before_action :verify_ticket_permission, only: [:show, :update, :close, :add_people]
  before_action :set_date_filter, only: [:export_csv]

  before_action :check_ticket_permission, only: [:create]
  before_action :run_ci_validation_checks, only: [:create], if: :ci_validation_required?

  # check if load_reply_to_all_emails is a valid action
  before_action :load_reply_to_all_emails, only: :show, if: :is_native_mobile?
  before_action :whitelist_ticket_params, only: [:create, :update]
  before_action :check_query_access, only: [:search_cc_emails]
  before_action :set_portal_params, :build_ticket, only: [:create]
  before_action :validate_cc_emails_added, :validate_sharer_user_ids, only: [:add_people]
  before_action :validate_share_ticket_feature, only: [:portal_user_search]
  before_action(only: [:create]) do |c|
    c.validate_business_rules :requester, :new_form, params, :helpdesk_ticket
  end
  before_action(only: [:update]) do |c|
    c.validate_business_rules :requester, :edit_form, params, :helpdesk_ticket
  end
  before_action(only: [:close]) do |c|
    c.validate_business_rules :requester, :edit_form, {status: CLOSED}, nil
  end
  before_action(only: [:new, :apply_workspace], if: -> { !Account.current.multiple_portals_itsm_enabled? || ::Portal.current_or_main.atleast_one_accessible_ws_mapped? }) do |c|
    c.init_business_rules :new_form, :requester
  end
  before_action(only: [:show]) do |c|
    c.init_business_rules :edit_form, :requester
  end
  before_action :parent_ticket, :verify_parent_ticket_permission, :load_request, :valid_parent_child_association,  only: [:get_approver_details]

  def view_tab #Ticket show page related method, tab_type is the selected tab
    respond_to do |format|
      format.any(:html,:js) {
        render partial: "/itil/shared/tabs/view_#{params[:tab_type]}", locals: { support_v1: true }
      }
      format.nmobile{
        handle_view_tab_api(@ticket)
      }
    end
  end

  def show
    return access_denied unless can_access_support_ticket? && visible_ticket?

    init_business_rules_hidden_fields(@ticket, :requester) if @ticket.service_request?

    @visible_ticket_fields = current_portal.optimised_ticket_fields_scoper(scope: :customer_visible, workspace: @ticket.workspace)
    @agent_visible = @visible_ticket_fields.any? { |tf| tf[:field_type] == "default_agent" }
    # @editable_ticket_fields = current_portal.ticket_fields(:customer_editable).reject{ |f| !f.visible_in_view_form? }

    @page_title = "[##{@ticket.display_id}] #{@ticket.subject}"

    respond_to do |format|
      format.html do
        set_portal_page @ticket.onboarding? ? :employee_onboarding_tkt_view : :ticket_view
      end
       format.nmobile {        

        hash = {}
        hash.merge!(@item.to_mob_json(false,false,false))
        hash.merge!(current_user.as_json({:only=>[:id], :methods=>[:can_reply_ticket, :can_edit_ticket_properties, :can_delete_ticket, :manage_scenarios,
                                                        :can_view_time_entries, :can_edit_time_entries, :can_forward_ticket, :can_edit_conversation, :can_manage_tickets]}, true))
        hash.merge!(current_account.as_json(:only=> [:id], :methods=>[:timesheets_feature]))                            
        hash.merge!({:subscription => !@subscription.nil?})                                          
        hash.merge!({:last_reply => bind_last_reply(@ticket, @signature, false, true, true)})
        hash.merge!({:last_forward => bind_last_conv(@ticket, @signature, true)})
        hash.merge!({:ticket_properties => ticket_props})
        hash.merge!({:reply_template => parsed_reply_template(@ticket,@signature)})
        hash.merge!({ assets: fetch_linked_assets })
        hash['helpdesk_ticket'].merge!({ tags: @ticket.tags.map(&:name) })
        hash['helpdesk_ticket'].merge!({archived: @item.archive_ticket?}) if Account.current.ticket_archival?
        unless @ticket_notes[0].nil?
          note_json=@ticket_notes[0].to_mob_json
            ## This has to be changed to full text html in to_mob_json method by the next deployment cycle of mobile team 
          note_json["note"]["body_html"]=@ticket_notes[0].full_text_html
          hash.merge!(note_json) 
        end
        if @ticket.service_request?     
          requested_items = []
          @ticket.requested_catalog_items_from_non_archived_ws.includes([:requested_item_value]).each do |requested_item|
            requested_items << requested_item.to_mob_json["requested_item"]
          end       
           hash.merge!({:requested_items => requested_items})
        end

        render :json => hash
      }      
    end
  end
  
  def index    
    @page_title = t("helpdesk.tickets.views.#{@current_filter}") 

    respond_to do |format|
      format.html { set_portal_page :ticket_list }
    end
  end

  def new
    super
  end

  def top_view
     default_views = ::Ticket::TicketsFilter.customer_filters_view
     [].concat(default_views)
  end

  def filter
    @page_title = t("helpdesk.tickets.views.#{current_filter}")

    respond_to do |format|
      format.html { render :partial => "ticket_list" }
      format.js
      format.nmobile do 
        @items = @tickets
        tickets =  @items.map{ |tic| tic.to_mob_json_index["helpdesk_ticket"] }
        hash = {}
        hash.merge!({:ticket => tickets})
        hash.merge!(current_account.as_json(:only=>[:id],:methods=>[:portal_name]))
        hash.merge!(current_user.as_json({:only=>[:id], :methods=>[:display_name, :can_delete_ticket, :can_view_contacts, :can_delete_contact, :can_edit_ticket_properties, :can_view_solutions, :can_merge_or_split_tickets]}, true))
        hash.merge!({:summary => [] })
        hash.merge!({:top_view => top_view})
        render :json => hash
      end
    end
  end

  def update
    if @item.update_ticket_attributes(params[:helpdesk_ticket])
      respond_to do |format|
        format.html { 
          flash[:notice] = t(:'flash.general.update.success', human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase))
          redirect_to support_ticket_path(@item)
        }
        format.nmobile { 
          render json: { success: true , success_message: t(:'flash.general.update.success', human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase)), item: @item }.to_json
        }
      end
    end
  end  

  def configure_export
    return render_response(payload: export_fields_v2) if current_account.support_v2_enabled? || show_ws_fields?
    @csv_headers = export_fields(true, current_context: current_context)
    render :layout => false
  end
  
  def export_csv
    SidekiqWorker.enqueue(Export::RequesterTicketsExport, export_params)
    return render_support_v2 if current_account.support_v2_enabled?
    flash[:notice] = t("export_data.ticket_export.info")
    redirect_to support_tickets_path
   end

  def close
      if close_ticket
        respond_to do |format|
          format.html{
           flash[:notice] = I18n.t('ticket_close_success')
           redirect_back(fallback_location: root_path)
          }
          format.nmobile{ 
            render :json => { :success => true , :success_message => t("helpdesk.tickets.close_notice.ticket_has_been_cloased") }.to_json 
          }
        end
      else
        respond_to do |format|
          format.html{
            flash[:notice] = I18n.t('ticket_close_failure')
            redirect_back(fallback_location: root_path)
          }
          format.nmobile {  
            render :json => { :success => false }.to_json 
          }
        end
      end
    
  end

  def add_people
    add_cc
    msgs = flash_message_for_email_addition
    flash[:notice] = msgs.flatten.join("<br/>")
    redirect_to redirection_url(@ticket)
  end

  def search_cc_emails
    respond_to do |format|
      format.json {
        render json: { cc_emails: UserBlueprint.render_as_hash(search_users_from_es_v2(params[:query]), view: :user_search) }
      }
    end
  end

  def get_approver_details
    @app_json = {}
    if Account.current.approvals_writes_to_service? || @child_ticket.approvals.present?
      approvals = get_approver_details_for_sr(@child_ticket)
      status = @child_ticket.approval_status
      @app_json['status'] = Itil::Approval::APPROVAL_TOKEN_BY_KEY[status]
      @app_json['approvals'] = approvals
    end
    respond_to do |format|
      format.any(:html, :js) do
        render partial: "/support/tickets/approval_details_template"
      end
    end
  end

  # requesters and agents can be searched with this method.
  # Msp enabled accounts, department associated users can be searched.
  def portal_user_search
    respond_to do |format|
      format.json { render json: { results: UserBlueprint.render_as_hash(search_users_for_sharing, view: :summary) } }
    end
  end

  def apply_workspace
    @item = @ticket = current_account.tickets.new
    @item.build_tkt_and_othr_assns
    @item.workspace_id = params['helpdesk_ticket']['workspace_id']
    @params = params

    respond_to do |format|
      format.js do
        locals_param = { partial_locals: { params: apply_workspace_params }}
        render partial: '/support/tickets/apply_workspace', locals: locals_param, formats: [:rjs]
      end
    end
  end

  protected 

    def cname
      @cname ||= controller_name.singularize
    end

    def redirect_url
      params[:redirect_url].presence || (current_user ? support_ticket_url(@ticket) : root_path)
    end

    def check_user_permission
      return if !current_user || preview? || (current_user.agent? && !@ticket.accessible_in_helpdesk?(current_user))
      return redirect_to helpdesk_ticket_url(format: params[:format]) if agent_qualify_for_day_pass?
    end

    def verify_ticket_permission
      access_denied unless current_user.has_customer_ticket_permission?(@item)
    end

  private

  def allowed_permit_action?
    action_name.eql?('update')
  end

  def permit_cname
    :helpdesk_ticket
  end
  alias_method :nscname, :permit_cname

    def apply_workspace_params
      ws_params = params.dup
      custom_fields = ws_params['helpdesk_ticket'].delete('custom_field') || {}
      ws_params[:workspace_id] = ws_params['helpdesk_ticket']['workspace_id']
      ws_params['helpdesk_ticket'].merge!(custom_fields)
      @item.ticket_field_values = ws_params['helpdesk_ticket']
      return ws_params
    end

    def load_request
      @child_ticket ||= current_account.tickets.visible.find_by(id: params[:child_id]) || load_archived_ticket(params[:child_id], true)
    end

    def parent_ticket
      @parent_ticket = current_account.tickets.visible.find_by(display_id: params[:id]) || load_archived_ticket(params[:id])
    end

    def valid_parent_child_association
      return unless valid_parent?
      return unless @child_ticket.minor_ticket?
      access_denied unless @parent_ticket.id == @child_ticket.major_ticket_id || @parent_ticket.id == @child_ticket.major_archived_ticket&.id
    end

    def load_archived_ticket(tkt_id, fetch_by_ticket_id = false)
      return unless current_account.ticket_archival?
      archived_entry = fetch_by_ticket_id ? current_account.archived_tickets.from_non_archived_workspaces.find_by(ticket_id: tkt_id) : current_account.archived_tickets.from_non_archived_workspaces.find_by(display_id: tkt_id)
      Helpdesk::Archived::Ticket.get_sudo_archived_object(archived_entry) if archived_entry && load_archive_supported_actions.include?(action)
    end

    def valid_parent?
      return false if @parent_ticket.id == @child_ticket.id || !@parent_ticket.service_request?
      @parent_ticket.requested_catalog_items.first&.item&.package?
    end

    def verify_parent_ticket_permission
      access_denied unless current_user.has_customer_ticket_permission?(@parent_ticket)
    end
    # support_v2 - custom translate applied fields
    def export_fields_v2
      export_fields(true, current_context: current_context)
    end

    def render_support_v2
      request.format = :json # resetting for v2 export response
      render_response(payload: { flash_msg: I18n.t('export_data.ticket_export.info') })
    end

    def clean_params
      params[:helpdesk_ticket] && params[:helpdesk_ticket].keep_if{ |k,v| TicketConstants::SUPPORT_PROTECTED_ATTRIBUTES.exclude? k }
    end

    def public_request?
      current_user.nil?
    end

    def verify_auth_token?
      !is_native_mobile? && !public_request?
    end

    def redirection_url(ticket)
      support_ticket_path(ticket)
    end

    def check_ticket_permission
      if (!current_user) || (current_user && !current_user.agent?)
        unless can_create_ticket?(params[:helpdesk_ticket][:email])
          unless is_native_mobile?        
            flash[:error] = t("helpdesk.tickets.views.invalid_requester")
            set_portal_page :submit_ticket
            render :action => :new
          else 
            render :json => {failure: true, :errors =>{:error =>t("helpdesk.tickets.views.invalid_requester")}} and return 
          end
        end
      end
      if params[:cc_emails]        
        params[:cc_emails], dropped_cc_emails = fetch_permissible_cc(current_user, params[:cc_emails], current_account)
        params[:dropped_cc_emails] = dropped_cc_emails.join(",")
      end
    end

    def check_query_access
      return if department_user_query_privilege? || portal_requester_search
      render json: {failure: true, reason: :access_denied}, status: :forbidden
    end

    def portal_requester_search
      current_account.portal_config?(:portal_requester_search) && !current_account.msp_enabled?
    end

    def portal_params
      if main_portal?
        {
          portal_url: current_account.host,
          portal_name: current_account.portal_name,
          from_email: current_account.default_friendly_email
        }
      else
        {
          portal_url: current_portal.portal_url,
          portal_name: current_portal.portal_name,
          from_email: current_portal.friendly_email,
          protocol: current_portal.url_protocol
        }
      end
    end

    def export_workspace_fields
      params[:workspace_ids].size > 1 || params[:workspace_ids][0].to_i != Workspace::primary_workspace_display_id
    end

    def workspace_params_for_export
      if export_workspace_fields
        {
          workspace_ids: params[:workspace_ids],
          export_workspace_fields: true
        }
      else
        {
          workspace_ids: params[:workspace_ids],
          export_fields: params[:export_fields].values[0]
        }
      end
    end

    def export_params
      export_params = {
        start_date: params[:start_date],
        end_date: params[:end_date],
        ticket_state_filter: "created_at",
        export_fields: params[:export_fields],
        format: params[:format],
        merge_workspace: params[:merge_workspace],
        conditions: {
          department_id: (current_requested_by.to_i == ::Ticket::TicketsFilter::REQUESTED_BY_ALL ?  filter_users_list  : current_requested_by.to_i),
          filter: params[:filter_name] || current_filter # :all / :open_or_pending / :resolved_or_closed
        }
      }.merge(portal_params)
      export_params.merge!(workspace_params_for_export) if params[:esm_export]
      return export_params unless current_account.secret_groups_enabled? && Thread.current[:original_user_rec].present?
      original_user = Thread.current[:original_user_rec]
      export_params.merge!({original_user: original_user.id, original_user_unaccessible_group_ids: original_user_unaccessible_group(original_user)})
      export_params
    end

    def render_business_rule_error
      init_business_rules(:new_form, :requester) if @_action_name == "create"
      respond_to do |format|
        format.html {
          if @_action_name == "create"
            flash[:error] = @ticket.errors[:business_rules].first
            @ticket.errors.delete(:business_rules)
            set_portal_page :submit_ticket
            render :action => :new
          else
            flash[:error] = @br_err_msg
            redirect_to support_ticket_path(@item)
          end
        }
        format.nmobile { render json: { failure: true, errors: @ticket.errors.full_messages, business_rules_errors: @br_err_msg }.to_json }
        format.json { render json: { failure: true, errors: @ticket.errors.full_messages, business_rules_errors: @br_err_msg }.to_json }
      end
    end

    def fetch_linked_assets
      Asset::ConfigItemBlueprint.render_as_json(@ticket.config_items.exclude_archived_ws, view: :mobile_ticket_details)
    end

    def flash_message_for_email_addition
      message = []
      message << I18n.t('portal.added_emails_to_watchers', added_emails: added_emails.count) if added_emails.present?
      message << I18n.t('portal.removed_emails_from_watchers', removed_emails: removed_emails.count) if removed_emails.present?
      message = [message.join(' ')] if added_emails.present? && removed_emails.present?
      message << I18n.t('portal.added_sharers_to_ticket', email_count: sharer_emails_added.count) if sharer_emails_added.present?
      message << I18n.t('emails_dropped_message', emails: h(dropped_emails)) if dropped_emails.present?
      message
    end

    def validate_sharer_user_ids
      return true unless  share_tickets_in_portal? && params.dig(:helpdesk_ticket, :sharer_ids).present?
      sharer_ids = params[:helpdesk_ticket][:sharer_ids].split(',').map(&:strip).map(&:to_i)
      if current_account.users.where(id: sharer_ids).count != sharer_ids.length
        flash[:error] = I18n.t('portal.invalid_shared_users')
        redirect_to redirection_url(@ticket)
      elsif (sharer_ids.length + @ticket.sharer_subscriptions.count) > TicketConstants.max_email_count
        flash[:error] = I18n.t('portal.max_sharer_emails_added')
        redirect_to redirection_url(@ticket)
      elsif share_with_department_users?
        validate_share_users_department(sharer_ids)
      end
    end

  def render_add_people_error(error_type)
    flash[:error] = I18n.t("portal.#{error_type}")
    redirect_to redirection_url(@ticket)
  end

    def validate_cc_emails_added
      cc_emails = params.dig(:helpdesk_ticket, :cc_email, :cc_emails)
      return true if cc_emails.blank? || cc_emails.split(/,/).count <= TicketConstants.max_email_count
      flash[:error] = I18n.t('portal.max_cc_emails_added', max_count: TicketConstants.max_email_count)
      redirect_to redirection_url(@ticket)
    end

    def share_tickets_in_portal?
      current_account.features_included?(:requester_share_tickets)
    end

    def validate_share_ticket_feature
      require_user
      return if share_tickets_in_portal?
      render json: {failure: true, reason: :access_denied}, status: :forbidden
    end

    def validate_params
      return if params[:helpdesk_ticket].present?
      respond_to do |format|
        format.json { render json: { failure: true, reason: I18n.t('portal.invalid_ticket_params') }.to_json, status: :unprocessable_entity }
        format.html do
          redirect_to action: "new"
          flash[:error] = I18n.t('portal.invalid_ticket_params')
        end
      end
    end

    def current_context
      @current_context ||= if show_ws_fields?
        Account.current.workspaces_from_cache_by_display_ids.fetch(export_workspace_id.to_i, Workspace.primary_workspace_display_id)
      else
        Account.current
      end
    end

    def show_ws_fields?
      export_workspace_id
    end

    def export_workspace_id
      @_export_workspace_id ||= params[:workspace_id] || (Workspace.multi_workspace_mode? ? Workspace::GLOBAL_WORKSPACE_DISPLAY_ID : nil)
    end

    def original_user_unaccessible_group(original_user)
      original_user.unaccessible_group_ids_for_user_or_agent.presence || [0]
    end

  def validate_mandatory_fields
    return if mandatory_field_validator.valid?
    flash[:error] = I18n.t('closure_rules.ticket_errors.mandatory_fields')
    set_portal_page :submit_ticket
    render(action: :new)
  end

  def mandatory_field_validator
    ::Support::TicketMandatoryFieldValidator.new(params: params[:helpdesk_ticket])
  end

  def nscname
    'helpdesk_ticket'
  end
end
