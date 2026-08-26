class Public::ApprovalsController < ApplicationController
  include Itil::ApprovalHelperMethods
  include PublicUrlControllerHelper
  skip_before_action :check_privilege
  before_action :set_current_account_as_tenant
  before_action :load_approval, except: [:bulk_update, :index]
  before_action :set_native_mobile, only: [:index, :show, :update, :bulk_update]
  before_action :validate_module, only: [:index]
  before_action :check_force_authn_redis_key, only: [ :update ]
  before_action :set_original_user_from_session, only: [ :update ]
  before_action :check_visibility, only: [:show, :update]
  before_action :set_current_workspace, only: [ :update ]
  helper_method :for_approval_public_page

  ARCHIVED_LOAD_LEGO_OBJECT = [:show]

  def index        
    result = {}
    per_page = (params[:per_page].blank? || params[:per_page].to_i > 20) ? 20 : params[:per_page]

    if(params[:type]=="ticket") # Supported in mobile version below 3.0 need to be removed once user migrated                 
      requested_approvals = current_account.approvals.all_approvals(current_user.id).requested_approvals
                                .includes([{:approvable => [:requester,:requested_catalog_items => [:item]]},:member])
                                .where({approvable_type:'Helpdesk::Ticket'}).order('updated_at desc')
                                .paginate(:page => params[:page], :per_page => per_page)
      result["approvals"] = requested_approvals.map(&:to_mob_json_list)
    else      
      types = params[:types] #Eg: tickets, itil_changes
      approvable_types = types.map{|type| approvable_type_for_module(type) }      
      #Get Request approvals for given approvable types
      requested_approvals = current_account.approvals.all_approvals(current_user.id).requested_approvals
                                .includes([:member]).where(approvable_type: approvable_types)
                                .order('updated_at desc')
                                .paginate(:page => params[:page],:per_page => per_page)
      
      #Get separate list of approvables based on types
      types.each do |type|
        approvable_items_json = mobile_approvable_list_json(requested_approvals,type)
        result["approvable_#{type}"] = approvable_items_json        
      end      
      result["approvals"] = requested_approvals.map(&:to_mob_json_index)
    end
            
    render_response result
  end

  def update
    error_message = update_public_approval
    set_module_instance_vars
    if error_message.blank?
      current_user&.remove_force_authn_redis_key(session.id) if current_account.force_authn_for_public_url?
      respond_to do |format|
        format.js { render partial: 'update' }
        format.nmobile { render json: { success: true, approval: @item.to_mob_json_update['approval'] } }
      end
    else
      respond_to do |format|
        format.js {}
        format.nmobile { render json: { success: false, errors: error_message } }
      end
    end
  end

  def bulk_update         
    tokens = params[:tokens] 
    updated_approvals, failed_approval_ids, expired_tokens = [],[],[]
    tokens.each do |token|
      item, is_delegatee, _payload = load_approval_from_payload({ value: token })
      if item  
        unless (is_member_or_delegatee_deleted(item,is_delegatee) || is_parent_closed_or_spam(item.approvable))
          set_approval_status_and_remark(item,is_delegatee,params[:itil_approval][:approval_status],params[:itil_approval][:remark]) 
          item.save ? updated_approvals << item  : failed_approval_ids << item.id
        else 
          failed_approval_ids << item.id
        end      
      else 
        expired_tokens << token
      end      
    end
    respond_to do |format|        
      format.nmobile { 
          approvals_array = []
          updated_approvals.each do |approval|
            approvals_array << approval.to_mob_json_update
          end
          render :json => { :success => true ,:updated_approvals => approvals_array, 
                            :failed_approval_ids => failed_approval_ids, 
                            :expired_tokens => expired_tokens                             
                          }
       }
    end
  end  

  def show
    #Finding first element temporarily as additional services are not supported for initial cut
    get_approver_response_details(@parent) unless current_account.approvals_writes_to_service?
    set_module_instance_vars
    @helpdesk_po_cost = nil
    @current_view = :public_view
    @requested_items = current_account.requested_catalog_items
                           .includes([{:item => :portal_visible_fields}, :requested_item_value])
                           .where({:service_request_id => @parent.related_ticket_ids}).order(:id) if @is_ticket
    # if params[:do_not_redirect_to_approvable] is sent by mobile platform the public approval page is returned
    if skip_approvable_page_redirect?
      redirect_to_mobile_public_approval_page
    elsif !(current_user && render_item_show?)
      redirect_to_public_approval_page
    else
      redirect_to_approvable_page
    end
  end

private

  def skip_approvable_page_redirect?
    is_native_mobile? && params[:do_not_redirect_to_approvable] && params[:do_not_redirect_to_approvable].to_bool
  end

  def redirect_to_approvable_page
    respond_to do |format|
      format.any(:html, :js) do
        if @is_ticket
          redirect_to helpdesk_ticket_path(@parent)
        elsif @is_change
          redirect_to itil_change_path(@parent)
        elsif @is_purchase_order
          redirect_to '/a/purchase_orders/' + @parent.display_id.to_s
        end
      end
      format.nmobile do
        render json: {approvable_type: @item.approvable_type, aprovable_display_id: @item.approvable.display_id }
      end
    end
  end

  def redirect_to_public_approval_page
    respond_to do |format|
      @response = get_visible_fields
      format.any(:html, :js) {}
      format.nmobile do
        render json: @item.to_mob_json_public
      end
    end
  end

  def redirect_to_mobile_public_approval_page
    respond_to do |format|
      format.nmobile do
        render json: get_mobile_approval_response
      end
    end
  end

  def get_mobile_approval_response
    approval = @item.to_mob_public_approval_json
    approvable = get_visible_fields
    get_subject_and_description.each { |hash| approvable[:default_fields].append(hash) }
    approval['approval']['approvable'].merge!(approvable)
    approval['approval']['approvable']['attachments'] = approval['approval']['approvable'].delete('collect_attachments') if approval['approval']['approvable']['collect_attachments']
    approval
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def load_approval
    responded_approvals = params[:action]&.to_sym.eql?(:show)
    if params[:value]
      @item, @is_delegatee, payload = load_approval_from_payload(params, responded_approvals)
      @is_workspace_approval = workspace_approval_from_token?(params[:value])
      approval_status = Itil::Approval::APPROVAL_TOKEN_BY_KEY[current_approval_status(@item, payload).to_i]
    else
      @item = current_account.approvals.find_by(token: params[:id]) if params[:id]
      approval_status = @item&.approval_status
    end
    render_404 and return if @token_decode_error
    params[:workspace_id] = @item&.approvable&.workspace_id.presence
    if current_user && @item.try(:id) && current_account.public_url_restricted? && !@item.can_be_approved_by?(current_user)
      access_denied and return if @item.approvable.is_a?(ApprovalModuleMapping)
      token_expired("#{@item.approvable.class.name.demodulize.downcase}_not_specific_agent") and return
    end
    invalid_approval = responded_approvals ? approval_status.eql?(Itil::Approval::APPROVAL_NAMES_BY_TOKEN[:cancelled]) : (approval_status.in? Itil::Approval::COMPLETED_APPROVAL_STATUS)
    token_expired(approval_status) and return if invalid_approval
    #item will be nil when approval is already peer responded and not in the latest level
    token_expired('pending_approval') and return unless @item.try(:id)
    @parent = @item.approvable
    token_expired(Itil::Approval::APPROVAL_NAMES_BY_TOKEN[:cancelled]) and return if @parent.workspace_id.present? && current_account.archived_ws_ids_from_cache.include?(@parent.workspace_id)
    return unless ARCHIVED_LOAD_LEGO_OBJECT.include?(action) && Account.current.ticket_archival? && @parent.is_a?(Helpdesk::ArchivedDB::Ticket)
    @parent = Helpdesk::Archived::Ticket.load_archived_associations(@parent.display_id)
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def token_expired(reason)
    respond_to do |format|
      format.html do
        render partial: "token_expired", locals: { reason: reason, is_workspace_approval: @is_workspace_approval }
      end
      format.any(:mobile, :json) do
        translation_key = @is_workspace_approval ? "itil.approvals.workspace_cancelled" : "itil.approvals.ticket_#{reason}"
        render json: { failure: true, reason: t(translation_key)}
      end
    end
  end

  def check_force_authn_redis_key
    return unless current_account.force_authn_for_public_url?
    val = current_user&.check_force_authn_redis_key(session.id)
    expected_val = "#{Itil::Approval::APPROVALS_PATH_BY_CLASS[@parent.class.name]}#{@parent.display_id}"
    render json: {expired_key: true} if val != expected_val
  end

  def load_approval_from_payload(params, responded_approvals = false)
    if current_account.approvals_writes_to_service?
      approvals_resp = Approval::ApprovalActionService.call(params: { token: params[:value], responded_approvals: responded_approvals }, options: {client_type: :private}, action: :view_public_approval)
      (@token_decode_error = true) and return if approvals_resp.code == 404
      item = approvals_resp.success? ? Approval::Record::Base.call(response: approvals_resp.response[:approval], meta_info: Hash(approvals_resp.response[:meta])) : nil
      is_delegatee = item&.delegatee_id.present?
    else
      payload = Itil::Approval.decode_jwt_token(params[:value])
      (@token_decode_error = true) and return unless payload
      item, is_delegatee = load_approval_record(payload, responded_approvals)
    end
    return item, is_delegatee, payload
  end

  def load_approval_record(payload, responded_approvals = false)
    approval_id = payload[0][0]
    is_delegatee = payload[0][1]
    approvable_type = payload[0][3]
    approvals_scope = responded_approvals ? :active_approvals : :requested_and_peer_responded
    item = load_approval_by_approvable_type(approvals_scope, approval_id, approvable_type)
    unless responded_approvals
      item = item.approvable.latest_approvals.by_service_id_or_id(id: item.id).first ? item : nil if item
      item = ((item.updated_at.to_i == payload[0][2]) ? item : nil) if item && !(item.approval_peer_responded? || item.approval_requested?)
    end
    return item, is_delegatee
  end

  def load_approval_by_approvable_type(approvals_scope, approval_id, approvable_type)
    all_approvals = retrieve_approvals_for_public_page(approvals_scope)
    approvable_type.blank? ? all_approvals.find_by(id: approval_id) : all_approvals.where(approvable_type: approvable_type).by_service_id_or_id(id: approval_id).first
  end

  def retrieve_approvals_for_public_page(approvals_scope)
    all_approvals = Account.current.approvals
    all_approvals = all_approvals.send(approvals_scope) if approvals_scope
    all_approvals
  end

  def update_public_approval
    @item = current_account.approvals.find_by(id: @item.product_id) if @item.is_a?(Approval::Record::Base) && %w(Pom::PurchaseOrder ApprovalModuleMapping).include?(@item.approvable_type)
    if @item.is_a?(Approval::Record::Base)
      error_message = update_in_approvals_service
    else
      set_approval_status_and_remark(@item, @is_delegatee, params[:itil_approval][:approval_status], params[:itil_approval][:remark])
      error_message = @item.errors.full_messages unless @item.save
    end
    error_message
  end

  def update_in_approvals_service
    req_body = { token: params[:value], is_delegatee: @is_delegatee, approval_status: params[:itil_approval][:approval_status], remark: params[:itil_approval][:remark] }
    approvals_resp = Approval::ApprovalActionService.call(params: req_body, action: :update_public_approval)
    if approvals_resp.success?
      @item = Approval::Record::Base.call(response: approvals_resp.response[:approval])
      error_message = nil
    else
      error_message = approvals_resp.response[:errors]
    end
    error_message
  end

  def set_approval_status_and_remark(item, is_delegatee, approval_status, remark)
    item.remark ||= []
    item.approval_status = approval_status
    item.remark << [approval_status.to_i, "#{RailsFullSanitizer.sanitize(remark)}", Time.zone.now.to_i]
    item.remark.last << { delegatee_id: item.delegatee_id } if is_delegatee || (current_user && (current_user.id == item.delegatee_id))
  end

  def is_member_or_delegatee_deleted(item,is_delegatee)
      return ((item.member.deleted? && !is_delegatee) || (is_delegatee && item.delegatee && item.delegatee.deleted?))
  end
 
  def is_parent_closed_or_spam(parent)
      parent.closed? || (parent.is_a?(Helpdesk::Ticket) && parent.spam)
  end

  def render_item_show?
    @item.can_be_approved_by?(current_user) && check_agent_permission?
  end

  def check_agent_permission?
    ((current_user.agent? && !qualify_for_day_pass?) || check_for_available_passes) && ((@is_ticket && current_user.has_ticket_permission?(@parent)) || (@is_change && current_user.has_change_permission?(@parent)) || purchase_order_privilege?)
  end

  def purchase_order_privilege?
    return false unless @is_purchase_order
    privilege?(:view_purchase_orders, @parent)
  end

  def approvable_type_for_module type 
    case type
    when "tickets"
      return "Helpdesk::Ticket"
    when "itil_changes"
      return "Itil::Change"
    end
  end

  def mobile_approvable_list_json requested_approvals,type
    # Get Approvable IDs based on Module (Eg: ticket_ids, change_ids)
    module_ids = requested_approvals.select{|approval| approval.approvable_type == approvable_type_for_module(type)}.map{|module_approval| module_approval.approvable_id  }
    # Get Approvable objets based on approvable Ids (Eg: ticket_list, change_list)
    approvable_items = current_account.send(type).includes(appovable_list_inclusions(type)).where(id: module_ids)

    #Convert Approvable objects into Json
    approvable_items.map(&:to_mob_json_approval_list)
  end

  def appovable_list_inclusions(type)
    if type == 'tickets'
      [:requester, requested_catalog_items: :item]
    elsif type == 'itil_changes'
      [:requester]
    else
      []
    end
  end

  def render_response result
    respond_to do |format|
      format.nmobile{        
       render :json => result
      }
    end
  end

  def set_current_account_as_tenant
    ActsAsTenant.current_tenant = current_account
  end

  def validate_module
    if params[:types].is_a?(Array)
      if (params[:types] - Itil::Approval::APPROVALS_TYPE).any?
        respond_to do |format|
          format.any(:nmobile, :json) { render json: { error: 'type_unavailable' } }
        end
      end
    else
      unprocessable_entity
    end
  end

  # access denied if Account has restricted group enabled and try to access restricted group ticket.
  def check_visibility
    return unless (current_account.secret_groups_enabled? && @parent.is_a?(Helpdesk::Ticket) && @parent.group_id.present? && @parent.group.restricted) || @parent.is_a?(ApprovalModuleMapping)
    if @parent.is_a?(ApprovalModuleMapping)
      access_denied unless current_user.present? && @item.can_be_approved_by?(current_user)
    else
      access_denied unless current_user.present? && member_approval_exists?
    end
  end

  def member_approval_exists?
    current_account.approvals_writes_to_service? ? member_approval_from_microservice_exists? : @parent.approvals.where(member_id: current_user.id).exists?
  end

  def member_approval_from_microservice_exists?
    req_body = {
      scopes: [
        {
          name: 'conditions_by_and_operator',
          arguments: {
            conditions: [
              { attribute_name: 'approvable_id', value: @parent.id, symbol: 'eq' },
              { attribute_name: 'approvable_type', value: @parent.class.to_s, symbol: 'eq' }
            ]
          }
        },
        {
          name: 'conditions_by_or_operator',
          arguments: {
            conditions: [
              { attribute_name: 'member_id', value: current_user.id, symbol: 'eq' },
              { attribute_name: 'delegatee_id', value: current_user.id, symbol: 'eq' }
            ]
          }
        }
      ]
    }
    approvals_resp = ::Approval::ApprovalActionService.call(params: req_body, action: :filter_single_approval)
    approvals_resp.success? && approvals_resp.response[:approval].present?
  end

  def get_approvers_visible_fields
    blueprint_obj, field_obj, @all_fields = if @parent.is_a?(Helpdesk::Ticket)
      [::Ticket::TicketBlueprint, Helpdesk::TicketField, @parent.workspace.active_ticket_fields_from_cache]
    else
      [Change::ChangeBlueprint, Itil::ChangeField, @parent.workspace.change_fields_from_cache]
    end
    excluded_section_field_ids = build_excluded_section_field_ids
    default_visible_fields = []
    custom_visible_fields = @all_fields.each_with_object([]) do |fld, arr|
      next unless fld.field_options&.deep_symbolize_keys&.dig(:meta, :visible_in_approvals_page)
      next if excluded_section_field_ids.include?(fld.id)
      fld.is_default_field? ? (default_visible_fields << fld.name.to_sym) : (arr << custom_visible_field_data(fld))
    end
    {
      default_fields: approvers_visible_default_field(blueprint_obj.render_as_hash(@parent, view: :approval_public_page, select_fields: default_visible_fields)),
      custom_fields: custom_visible_fields,
      show_attachments: field_obj.show_attachments_in_approvals_page?
    }
  end

  def build_excluded_section_field_ids
    return Set.new unless @parent.is_a?(Helpdesk::Ticket) && current_account.features_included?(:dynamic_sections)
    parent_field_ids = @all_fields.filter_map { |f| f.id if f.has_section? }
    return Set.new if parent_field_ids.empty?
    parent_fields_with_sections = section_parent_fields_with_sections(parent_field_ids)
    custom_fields = @parent.custom_field(:value_as_str)
    excluded_ids = Set.new
    parent_fields_with_sections.each do |parent_field|
      excluded_ids.merge(excluded_section_child_ids_for_parent(parent_field, custom_fields))
    end
    excluded_ids
  end

  def section_parent_fields_with_sections(parent_field_ids)
    Account.current.ticket_fields_only
      .where(id: parent_field_ids)
      .includes(sections: [:section_picklist_mappings, { section_fields: :base_field }])
  end

  def excluded_section_child_ids_for_parent(parent_field, custom_fields)
    active_section = active_section_for_parent(parent_field, custom_fields)
    all_section_child_ids = parent_field.sections.flat_map do |section|
      section.section_fields.map(&:base_field_id)
    end
    active_child_ids = active_section ? active_section.section_fields.map(&:base_field_id) : []
    all_section_child_ids - active_child_ids
  end

  def active_section_for_parent(parent_field, custom_fields)
    selected_value = custom_fields[parent_field.name]
    parent_field.sections.find do |section|
      section.section_picklist_mappings.any? do |mapping|
        mapping.ticket_picklist_value.value.eql?(selected_value) && mapping.section_id.eql?(section.id)
      end
    end
  end

  def get_subject_and_description
    default_visible_fields = []
    subject_and_description = @all_fields.select { |fld| fld.name == "subject" || fld.name == "description" }
    subject_and_description.each do |fld|
      default_visible_fields << field_info(fld).merge!(value: @parent.subject) if fld.name == "subject"
      default_visible_fields << field_info(fld).merge!({value: @parent.description, description_html: @parent.description_html}) if fld.name == "description"
    end
    default_visible_fields
  end

  def custom_visible_field_data(field)
    if field.respond_to?(:content_field?) && field.content_field?
      approvers_visible_content_field(field)
    else
      approvers_visible_custom_field(field)
    end
  end

  def approvers_visible_content_field(field)
    field_info(field).merge!( value: CGI.unescapeHTML(field.field_options['content_details']) )
  end

  def approvers_visible_custom_field(field)
    custom_field_hash = @parent.is_a?(Helpdesk::Ticket) ? @parent.custom_field(:value_as_str) : @parent.custom_field_values(:value_as_str)
    field_data = field_info(field).merge!(value: custom_field_hash[field.name])
    return field_data unless field.nested_field?
    field_data.merge!(nested_options: nested_field_info(field, custom_field_hash))
  end

  def approvers_visible_default_field(res)
    default_field_data = []
    res.each do |key, value|
      default_fld = @all_fields.detect { |fld| fld.name.eql?(key.to_s) }
      next unless default_fld
      default_field_data << field_info(default_fld).merge!(value: value)
      default_field_data.last.merge!(nested_options: nested_field_info(default_fld, res)) if default_fld.category_field?
    end
    default_field_data
  end

  def field_info(field)
    { label: label_in_portal(field), type: field.field_type, position: field.position }
  end

  def nested_field_info(field, data_hash)
    field.translated_nested_levels.each_with_object([]) do |fld, arr|
      display_label = fld[:label_in_portal].presence || fld[:label]
      arr << { label: display_label, level: fld[:level], value: data_hash.with_indifferent_access[fld[:name]] }
    end
  end

  def label_in_portal(field)
    return t("ticket_fields.form_fields.#{field.label_in_portal.downcase}", default: field.label_in_portal) if field.field_type.eql?('default_requester')
    mod = field.is_a?(Helpdesk::TicketField) ? :ticket : :change
    display_label = field.label_in_portal.presence || field.label
    field.is_default_field? ? t("#{mod}_fields.fields.#{display_label.downcase.gsub(' ', '_')}", default: display_label) : CustomTranslate.label(display_label)
  end

  def current_approval_status(item, payload)
    if current_account.approvals_writes_to_service?
      item.public_approval_meta[:public_approval_status] if item.present?
    else
      load_approval_for_status(payload) if payload && payload[0]
    end
  end

  def load_approval_for_status(payload)
    load_approval_by_approvable_type(nil, payload[0][0], payload[0][3])&.approval_status
  end

  # used in attachment_helper to view attachments in approvals page
  def for_approval_public_page
    true
  end

  def set_original_user_from_session
    if current_account.er_server_side_session_mgmt? && cookies.signed[:original_user].present?
      Current.original_user = cookies.signed[:original_user]
    elsif session[:original_user] != nil
      Current.original_user = session[:original_user]
    end
  end

  def set_module_instance_vars
    @is_ticket = @parent.is_a?(Helpdesk::Ticket)
    @is_change = @parent.is_a?(Itil::Change)
    @is_purchase_order = @parent.is_a?(Pom::PurchaseOrder)
    @is_approval_module_mapping = @parent.is_a?(ApprovalModuleMapping)
  end

  def workspace_approval_from_token?(token)
    decoded_payload = Itil::Approval.decode_jwt_token(token)
    return false unless decoded_payload.is_a?(Array) && decoded_payload.dig(0, 3) == 'ApprovalModuleMapping'
    approval_id = decoded_payload[0][0]
    approval = current_account.approvals.find_by(id: approval_id)
    approval&.approvable&.actionable&.is_a?(Workspace)
  end

  def get_visible_fields
    if @is_ticket || @is_change
      get_approvers_visible_fields
    else
      @all_fields = []
      { default_fields: [], custom_fields: [], show_attachments: false }
    end
  end
end
