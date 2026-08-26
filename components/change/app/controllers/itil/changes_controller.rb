class Itil::ChangesController < ApplicationController

  set_current_tenant_through_filter

  include ActionView::Helpers::TextHelper
  include HelpdeskControllerMethods
  include Itil::ItilControllerMethods
  include Itil::ChangeConstants
  include Itil::RedisKeys
  include Redis::TicketsRedis
  include Itil::Search::ItilSearch
  include Itil::ItilFilterControllerMethods
  include Mobile::ItilHelper
  include Itil::Permissions
  include Project::CommonControllerMethods
  include ::Cmdb::AssetPermissionsConcern
  include CloudFilesHelper
  include FormatDates
  include PlanningControllerMethods
  include Admin::BusinessRulesHelper
  include Itil::LookupMethods
  include StrongParams::Change

    helper Change::ChangesHelper
  helper Admin::BusinessRulesHelper
  helper AutocompleteHelper
  helper Itil::ItTasksHelper

  before_action :redirect_to_ember_url, only: [:index, :show, :new], if: [:web_request?, -> { request.get? }], unless: [:api_call?, :is_native_mobile?, :customer?]

  skip_before_action :build_item
  skip_before_action :load_itil_item, :load_itil_items, raise: false

  alias :load_change :load_itil_item

  before_action { |c| c.requires_feature :itil_modules }
  
  before_action :set_current_account_as_tenant
  before_action :set_selected_tab
  before_action :accessible_workspace, only: [:create, :update, :apply_template, :apply_workspace, :move_workspace]
  before_action :fetch_plan_attachments, only: [:create]
  after_action :associate_planning_attachments, only: [:create]
  before_action :init_change, only: [:new, :create , :new_change, :apply_workspace]
  before_action :load_change, only: [:show, :edit, :update, :quick_assign, :update_review, :delete_review, 
    :delete_review_attachment, :load_analysis, :close, :print, :view_tab, :link_incident, :unlink_incident, 
    :link_problem, :unlink_problem, :link_release, :unlink_release, :link_project, :unlink_project,
    :load_detach, :attach_ci, :detach_ci, :list_incidents, :change_summary, :rhs_menu, :possible_states, :export_activities, :load_freshrelease_modals, :component, :refresh_impacted_services]
  
  before_action :verify_assoc_permission, only: [:link_problem, :link_release]
  before_action :verify_dissoc_permission, only: [:unlink_problem, :unlink_release]

  before_action :verify_incident_associate_permission, only: [:link_incident]
  before_action :verify_incident_dissassociate_permission, only: [:unlink_incident]

  before_action :filter_edit_privileged_param_ids, only: [:assign, :pick_changes, :move_workspace]
  before_action :filter_delete_privileged_param_ids, only: [:destroy, :restore]

  before_action :load_notes, only: [:view_tab], if: :notes_tab?
  before_action :set_native_mobile, only: [:new, :create, :show, :edit, :update, :restore, :index, :view_tab, 
    :list_incidents, :unlink_incident, :link_incident, :close, :destroy, :pick_changes, :attach_ci, :custom_search,:rhs_menu, :change_properties]
  before_action :set_task_parent_mod, only: [:view_tab], if: :tasks_tab?
  before_action :fetch_item_attachments, only: [:create, :update]
  before_action :load_chn_and_templates, only: [:apply_template, :change_properties]

  before_action :verfiy_access_permission, only: [:list_releases,:list_problems]
  before_action(only: [:new, :apply_template, :new_change, :apply_workspace]) do |c|
    c.init_change_business_rules :new_form, :agent
  end
  before_action(only: [:show]) do |c|
    c.init_change_business_rules :edit_form, :agent
  end
  before_action(only: [:create]) do |c|
    c.validate_business_rules :agent, :new_form, business_rules_params, nscname, @item, false, nil, br_options
  end
  before_action(only: [:update]) do |c|
    c.validate_business_rules :agent, :edit_form, params, nscname, @item
  end
  before_action(only: [:quick_assign]) do |c|
    c.validate_business_rules :agent, :edit_form, {(params[:assign].eql?("agent".freeze) ? "owner_id".freeze : params[:assign]) => params[:value]}, nil, @item
  end
  before_action(only: [:close]) do |c|
    c.validate_business_rules :agent, :edit_form, {status: CLOSED}, nil, @item
  end

  def index
    changes = permissible_changes
    @items = changes.filter_records(params: params, filter: Itil::Filters::CustomChangeFilter)
    if card_view? && flash[:bulk_failed_items_hash].present?
      @failed_item_hash = []
      flash[:bulk_failed_items_hash].each do |error_name,item_ids|
        failed_hash = { error_heading: t("js_translations.error_heading.#{error_name}"), 
          failed_items: fetch_failed_items(item_ids,changes,:itil_status) }
        @failed_item_hash.push(failed_hash) if failed_hash[:failed_items].present?
      end   
    end
    respond_to do |format|
      format.html do
        @filters_options = scoper_user_filters.map { |i| {:id => i[:id], :name => i[:name], :default => false, :user_id => i.accessible.user_id} }
        @current_options = @common_filter.query_hash.map{|i|{ i["condition"] => i["value"] }}.inject({}){|h, e|h.merge! e}
        @lookup_options = add_lookup_option if params[:type] && params[:value] && params[:type].starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup'])
        unless pjax_request?
          filter_order = DEFAULT_COLUMNS_FILTER_ORDER
          filter_order = DEFAULT_COLUMNS_FILTER_ORDER_ESM if Workspace.multi_workspace_mode?
          workspace_id = @current_options['workspace_id'] || Workspace.mode_based_workspace_id
          @curr_workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i]
          @show_options = show_options(filter_order,
            Itil::ChangeConstants::DEFAULT_COLUMNS_FILTER_KEYS_BY_TOKEN, Itil::ChangeConstants::DEFAULT_COLUMNS_FILTER_OPTIONS)
        end
        @current_view = @common_filter.id || @common_filter.name
        @is_default_filter = (!is_num?(view_context.current_filter))
      end
      format.js do
        @items
      end
      format.json do
        @items = @items.preload(:notes, :change_body, :custom_field, :attachments, :group, 
          {release: :custom_field})
        render json: @items.map { |change|
          change.as_json['itil_change']
        }
      end
      format.nmobile do
          @items = @items.preload(:group, :approvals)
        render json: { itil_changes: @items.map(&:to_mob_json_index), change_filters: mobile_filter_list }
      end
    end
  end

  def show_removed_state_changes
    status = params[:status]
    stateflow_id = params[:stateflow_id]
    @items = current_account.itil_changes.where("status in (?) and state_flow_id = (?)", status, stateflow_id)
    respond_to do |format|
      format.html do
      end
    end
  end

  def init_change
    build_item
    return unless action.eql?(:new)
    @item.workspace_id = (is_native_mobile? && params[:workspace_id]) ? params[:workspace_id] : Workspace.mode_based_workspace_id
  end

  def create
    build_attachments(@item, nscname, @attachments)
    associate_attachments(@item, params)
    choice_id_mapping_for_api
    if @item.save_itil_module
      post_persist
    else
      create_error
    end
  end

  def new
    respond_to do |format|
      format.html {
        @item.workspace_id = Workspace.mode_based_workspace_id
        @item.build_change_body
      }
      format.nmobile {
        # filter true will be used to render filter form
        # adding this here to reuse fields code
        api_workspace = mobile_api_workspace(params[:workspace_id])
        filter = params[:filter] && params[:filter].to_bool
        render json: {change_properties: mobile_form_fields(filter, false, true, api_workspace), planning_properties: plan_form_fields(false, api_workspace) }
      }
    end
  end

  def new_change
    @linked_item = current_account.send(params[:type].pluralize).find_by(display_id: params[:id])
    @item.workspace_id = @linked_item.workspace_id
    @item.subject = @linked_item.subject
    sanitized_description = Helpdesk::HtmlSanitizer.clean(@linked_item.description_html)
    @item.build_change_body(description_html: "<br />#{sanitized_description}")
    render :partial => "new_change", :locals => { :type => params[:type], :redirect_to => params[:redirect_to] }
  end

  def close
    if @item.update(:status => CLOSED)
      respond_to do |format|
        format.html {
          flash[:notice] = render_to_string(:partial => '/itil/changes/close_notice')
          redirect_to redirect_url
        }
        format.nmobile {
          render json: {
            success: true,
            success_message: t("itil.change.close_notice.change_has_been_closed")
          }
        }
      end
    else
      respond_to do |format|
        format.html {
          flash[:error] = t("helpdesk.flash.closing_the_ticket_failed")
          redirect_back(fallback_location: root_url)
        }
        format.nmobile {
          render json: {
            success: false
          }
        }
      end
    end
  end

  def print
    render :layout => 'print'
  end

  def component
    comp = params[:component]
    [:approval_section].include?(comp.to_sym) ? (render partial: "itil/changes/components/#{comp}") : render_404 # security fix - PATH_MANIPULATION
  end

  def refresh_impacted_services
    Account.current.itam_powered_from_device42? ? Itam::Change::ImpactedServicesAnalyzerService.call(args: { id: @item.id, refresh: true }) : SidekiqWorker.enqueue(Change::ImpactedServiceAnalyser, { id: @item.id, refresh: true })
    head :ok
  end

  def quick_assign
    begin
      if allowed_quick_assign_fields.include?(params[:assign])
        unless params[:assign] == 'agent'
          @item.send( params[:assign] + '=' ,  params[:value]) if @item.respond_to?(params[:assign])
          if params[:assign] == 'status' && RESOLVED_STATUSES.include?(params[:value].to_i) && @item.status_changed?
            itil_mandatory_fields_validation = ItilMandatoryFieldsValidation.new(@item, @cname, br_unmandate_list, itil_change_path(@item))
            unless itil_mandatory_fields_validation.valid?
              @errors = ErrorHelper.format_error(itil_mandatory_fields_validation.errors)
              render '/bad_request_error', status: :bad_request and return
            end
          end
        else
          @item.owner = nil
          @item.owner = current_account.users.find(params[:value]) unless params[:value]== "-"
        end
        @item.save!
        success_json = {success: true}
        success_json[:possible_states] = @item.get_possible_status_list("change".freeze) if params[:assign].eql?("status")
        render json: success_json.to_json
      else
        render :json => {:success => false}.to_json
      end
    rescue => e
      render :json => {:success => false, :message => e.message}.to_json
    end
  end

  def pick_changes
    failed_items = assign_itil_items(current_user)
    return render json: { errors: assign_multiple_error_response(failed_items) } if params[:wlm]
    respond_to do |format|
      format.html{
        set_failed_items_flash(@items.length, "failed_pick_items", { unprivileged_tickets: @unprivileged_ids || [], invalid_agent_group_items: failed_items })
        redirect_back(fallback_location: root_url)
      }
      format.json { render :json=>@items.to_json }
      format.nmobile {
        response_hash = {success: failed_items.empty?, success_message: Sanitize.clean(render_to_string(partial: '/helpdesk/tickets/failed_tickets_flash',
                                                      formats: [:html], locals: {updated_items_count: (@items.length - failed_items.length), bulk_failed_items_hash: {invalid_agent_group_items: failed_items}, scoper: scoper, msg: "failed_pick_items", user: current_user.name})).squish }
        response_hash[:failed_itil_items] = failed_items  if failed_items.present?
        render json: response_hash.to_json
      }
    end  
  end

  def assign
    user = params[:owner_id] ? current_account.technicians.find(params[:owner_id]) : current_user
    failed_items = assign_itil_items(user)
    return render json: { errors: assign_multiple_error_response(failed_items) } if params[:wlm]
    respond_to do |format|
      format.html {
       set_failed_items_flash(@items.length, "failed_items_assign", { unprivileged_tickets: @unprivileged_ids || [], invalid_agent_group_items: failed_items }, user)
       if user === current_user && @items.size == 1
          failed_items.present? ? (redirect_back(fallback_location: root_url)) : (redirect_to itil_change_path(@items.first))
        else
          redirect_back(fallback_location: root_url)
        end
      }
      format.json { render :json => @items.to_json }
    end
  end

  def update_review
    obj =  @item.change_review || @item.build_change_review
    obj.user_id ||= current_user.id
    obj.account_id ||= current_account.id
    params[:skip_cname_check] = true
    associate_attachments(obj, params)
    build_attachments obj, :review
    if obj.update(params[:review])
      respond_to do |format|
        format.html {
          redirect_to @item
        }
        format.js {
          render :partial => "itil/changes/review/update_review", :locals => { :value => @item }
        }
      end
    end
  end

  def delete_review
    if @item.change_review.destroy
      @item.reload
      render :partial => "itil/changes/review/delete_review", :locals => { :value => @item }
    end
  end

  def load_analysis
     render :partial => params[:req], :locals => { :change => @item }
  end

  def view_tab
    if activities_tab?
      render json: { data: load_activities }
    else
      respond_to do |format|
        format.js { show_content }
        format.nmobile { handle_view_tab_api(@item) }
      end
    end
  end

  def list_incidents
    change_type = params[:type].singularize
    other_change_type = params[:type] == "changes" ? "change_cause" : "change"

    @items =  current_account.tickets.permissible(current_user).visible.incidents_for_change(@item.id, change_type, other_change_type ).includes(:ticket_status)

    respond_to do |format|
      format.js {
        render :partial => "itil/shared/link_module", :locals => { :mod => "incident",
         :items => @items, :filter_string => "incidents_for_change|#{@item.id}|#{change_type}|#{other_change_type}",
         :destination => link_incident_itil_change_path(:id => params[:id]), :multiple => true }
      }
      format.nmobile {
        res_key = params[:type] == "changes" ? :incidents : :incidents_caused
        render json: { res_key => @items.includes(:ticket_states, :responder, :requester).map(&:to_mob_json_index) }
      }
    end
  end

  def link_incident
    Itil::MultiAssociationService.call(base_item: @item, associated_items: params[:itil_item], associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[fetch_ticket_type(params[:type])], action: :link)
    respond_to do |format|
      format.html {
        redirect_to itil_change_path :anchor => "associations"
      }
      format.nmobile {
        render json: { success: true }
      }
    end
  end

  def unlink_incident
    Itil::MultiAssociationService.call(base_item: @item, associated_items: params[:module_id], associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[fetch_ticket_type(params[:type])], action: :unlink)
    respond_to do |format|
      format.html {
        redirect_to itil_change_path :anchor => "associations"
      }
      format.nmobile {
        render json: { success: true }
      }
    end
  end

  def list_problems
    @items = permissible_problems.visible.problems_for_change.includes(:itil_module_status)
    render :partial => "itil/shared/link_module", :locals => { :mod => "problem",
                                                               :items => @items,
                                                               :filter_string => "problems_for_change",
                                                               :destination => link_problem_itil_change_path(:id => params[:id]),
                                                               :multiple => true }
  end

  def link_problem
    Itil::MultiAssociationService.call(base_item: @item, associated_items: params[:itil_item], associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :link)
    redirect_to itil_change_path :anchor => 'associations'
  end

  def unlink_problem
    Itil::MultiAssociationService.call(base_item: @item, associated_items: params[:module_id], associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :unlink)
    redirect_to itil_change_path :anchor => 'associations'
  end

  def list_releases
    @items = permissible_releases.latest.includes(:itil_module_status)
    render :partial => "itil/shared/link_module", :locals => { :mod => "release",
                                                               :items => @items,
                                                               :filter_string => "releases_for_changes",
                                                               :destination => link_release_itil_change_path(:id => params[:id]),
                                                               :multiple => false }
  end

  def link_release
    @item.link_release params[:itil_item_id]
    redirect_to itil_change_path :anchor => 'associations'
  end

  def unlink_release
    @item.unlink_release
    redirect_to itil_change_path :anchor => 'associations'
  end

  def list_projects
    items = ServiceHelpers::ServiceHandler.make_adhoc_call(list_projects_itil_ticket_path(:id => params[:id]), "GET", {:account => current_account, :user => current_user, :shard => request.env['SHARD'].shard_name}, {"check_ownership" => !current_user.privilege?(:manage_all_projects)})
    items.each {|item| item.symbolize_keys! }
    render :partial => "itil/shared/link_project", :locals => { :mod => "project",
                                                             :items => items,
                                                             :destination => link_project_itil_change_path(:id => params[:id]),
                                                             :multiple => false,
                                                             :filter_string => "",
                                                             :module_type => "change",
                                                             :module_id => params[:id].to_i }
  end

  def link_project
    @item.project = retrieve_project params[:project_id]
    @item.link_project params[:project_id]
    redirect_to itil_change_path(@item, :anchor => 'associations')
  end

  def unlink_project
    @item.project = retrieve_project @item.project_id
    @item.unlink_project
    redirect_to itil_change_path(@item, :anchor => 'associations')
  end

  def load_detach
    partial = params[:type] == "project" ? "itil/shared/detach_project_link" : "itil/shared/detach_module"
    render :partial => partial, :locals => { :destination => destination_path(params[:type]),
                                                                 :item => get_item(params[:type]) }
  end

  def attach_ci
    @item.update(params[:itil_change])
    render_attach_ci
  end

  def change_summary
      render :partial => "itil/shared/update_itil_modules", :locals => {:mod => "change"}
  end

  def apply_template
    @template  = current_account.change_templates.find_by(id: params[:template_id])
    @template  = nil unless @template and @template.visible_to_me?

    if @template.present?
      @item.workspace_id = @template.workspace_id
      @all_attachments = @template.attachments
      @cmdb_requests = @template.cmdb_requests
      @cloud_files = @template.cloud_files
      @item.change_field_values = @template.template_data
      @item.change_body.description_html = @template.data_description_html
      @plan_attachments = {}
      @template.chn_planning_templates.includes(:attachments).each do |temp|
        type = temp.name.to_sym
        @plan_attachments[type] = temp.attachments
        if Itil::ChangeConstants::ANALYSIS_LIST.include?(type)
          @item.safe_send("build_#{type}", description_html: temp.data_description_html, user_id: current_user.id)
        else
          @item.safe_send("#{type}=", description_html: temp.data_description_html, user_id: current_user.id)
        end

      end
    else
      flash[:notice] = t('ticket_templates.not_available')
    end
    api_workspace = mobile_api_workspace(params[:workspace_id])
    respond_to do |format|
      format.js { render :partial => "/itil/changes/apply_template" }
      format.json {
        render json: { change_properties: mobile_form_fields(false, true, false, @template&.workspace || api_workspace), planning_properties: plan_form_fields(true, @template&.workspace || api_workspace) , change_attachments: @all_attachments}
      }
       format.nmobile {
        render json: { change_properties: mobile_form_fields(false, true, true, @template&.workspace || api_workspace), planning_properties: plan_form_fields(true, @template&.workspace || api_workspace) , change_attachments: @all_attachments}
      }
    end
  end


def possible_states
  respond_to do |format|
    format.html {
      head :ok
    }
    format.json {
      render :json => { :possible_states => @item.get_possible_status_list("change".freeze) }
    }
  end
end

def choice_id_mapping_for_api
  return unless request.format.json?
  custom_fields = params[:itil_change].dig(:custom_field_attributes) || {}
  return unless custom_fields.present?
  ParamsHelper.convert_values_to_ids(@item, custom_fields)
  @item.custom_field_attributes = (@item.custom_field_attributes || {}).merge!(custom_fields)
end

def change_properties
  apply_template
end

def cab_change_search
  joins = "LEFT JOIN itil_change_ms_values ON itil_changes.id = itil_change_ms_values.change_id "
  joins << %(LEFT JOIN itil_change_additional_data ON itil_changes.id = itil_change_additional_data.change_id AND itil_changes.account_id = itil_change_additional_data.account_id )
  items = current_account.itil_changes.joins(:custom_field).joins(joins).includes(:requester).permissible(current_user).where.not(id: params[:changes_except]).where(deleted: false)
  query, valid_params = form_change_condition(JSON.load(params[:data_hash]))
  if valid_params
    items = items.where(workspace_id: params[:workspace_id])
    items = items.where(query[:positive_cond]).where(query[:negative_cond]).paginate(per_page: 30, page: (params[:page] || 1))
    @response_data = Change::ChangeBlueprint.render_as_hash(items, view: :summary)
    respond_to do |format|
      format.json { render json: @response_data }
    end
  else
      respond_to { |format| format.json { render json: {errors: {error: "Bad Request"}}.to_json, status: :bad_request } }
  end
end

def detect_collision
  begin
    current_start_date = parse_time(params[:start_date], params[:start_time])
    current_end_date = parse_time(params[:end_date], params[:end_time])

    # fetch changes would overlap wrt the start date and end date
    item_ids = fetch_item_ids
    change_conditions = [" ( planned_end_date > ? ) and ( planned_start_date < ? ) and itil_changes.id != ? and item_id in (?) ",
                         current_start_date, current_end_date, params[:id], item_ids]
    asset_hash = {}
    current_account.config_items.where("id in (?) ", item_ids).select(:name, :id).map { |asset| asset_hash[asset.id] = asset.name }

    conflicts = current_account.itil_changes.active.where(change_conditions).joins(:cmdb_requests).select(:item_id, :display_id)

    collision_hash = {}
    # iterate through results and build a data-structure that contains assets with list of change conflicts
    conflicts.each do |conflict|
      asset_name = asset_hash[conflict.item_id]
      change_hash = {}
      change_hash[conflict.encode_display_id] = url_for(conflict)
      collision_hash[asset_name] = [] if collision_hash[asset_name].nil?
      collision_hash[asset_name] << change_hash
    end

    render json: { collision: collision_hash.any?, result: collision_hash }
  rescue => e
    Rails.logger.info("Unable to process collision detection - #{e.message}")
    render json: { collision: false, result: nil }
  end
end

  def apply_workspace
    build_item
    build_attachments(@item, nscname, @attachments)
    associate_attachments(@item, params)
    @item.build_custom_field if @item.custom_field.nil?
    @item.build_change_body if @item.change_body.nil?
    @item.planned_start_date = parse_date(params[nscname][:planned_start_date_date], params[nscname][:planned_start_date_time])
    @item.planned_end_date = parse_date(params[nscname][:planned_end_date_date], params[nscname][:planned_end_date_time])
    @cmdb_requests = @item.cmdb_requests
    respond_to do |format|
      format.js do
        parent_module = "#{params[:page_type]}_id".to_sym
        locals_param = { partial_locals: { association_page: params.key?(parent_module) && params.key?(:redirect_to), hide_header: true } }
        locals_param[:partial_locals].merge!({ parent_module: parent_module, parent_id: params[parent_module], redirect_url: params[:redirect_to] }) if params.key?(parent_module) && params.key?(:redirect_to)
        locals_param[:partial_name] = locals_param[:partial_locals][:association_page] ? 'new_change' : 'new'
        render partial: '/itil/changes/apply_workspace', locals: locals_param
      end
    end
  end

private

  def accessible_permit_keys
    return %i(description description_html) if action_name.eql?('update_review')
    itil_change_permit_keys
  end

  def fetch_ticket_type(change_type)
    change_type.pluralize.to_sym.eql?(:changes) ? :ticket : :ticket_cause
  end

  def allowed_permit_action?
    [:new, :create, :update, :update_review, :attach_ci, :apply_workspace, :move_workspace].include?(action_name.to_sym)
  end

  def permit_cname
    action_name.eql?('update_review') ? :review : super
  end

  def permit_params
    super
    @attachments = params[nscname].delete(:attachments) if params[nscname]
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

  def check_privilege
    return redirect_to support_change_url(params[:id]) if params["action"].eql?("show".freeze) && (current_user && !current_user.try(:helpdesk_agent?))
    super
  end

  def fetch_item_ids
    # for change edit page, item_id is not readily available. Fetch the asset ids from cmdb_requests table.
    if params[:id].to_i > 0
      item_ids = current_account.cmdb_requests.where("requestable_type = 'Itil::Change' and requestable_id = ? ", params[:id]).pluck(:item_id)
    else
      # for change new page, item_id can be fetched from params itself
      item_ids = params[:item_ids].split(',')
    end
    item_ids
  end

  def activities_tab?
    params[:tab_type] == 'activity'.freeze
  end

  def edit_error
    respond_to do |format|
      format.html { 
        flash[:error] = t(:'flash.general.update.failure', human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase))
        redirect_to @item
       }
      format.json {
        render :json => { :status => false, :errors => @item.errors }.to_json
      }
      format.nmobile {
        error_messages = {}
        planning = {}
        field_hash = Itil::ChangeConstants.analysis_names_hash(workspace: @item.workspace)
        @item.errors.messages.each do |message|
          error_message = message.first.to_s
          key = CHANGE_LIFECYCLE_MOBILE_ERROR_CODES.keys.detect { |key| I18n.t(key).eql?(error_message) }
          if key
            error_messages.merge!({CHANGE_LIFECYCLE_MOBILE_ERROR_CODES[key] => error_message})
            next
          end
          # custom planning field validation response
          planning_field_key = field_hash.values.detect { |values| I18n.t('change_lifecycle.validation_error_message', field_label: values).eql?(error_message) }
          if planning_field_key
            field_error = {field_hash.invert[planning_field_key] => error_message}
            error_messages.merge!(field_error) # need to remove this line once mobile users update their version.
            planning.merge!(field_error)
            next
          end
          error_messages[:field_errors] ||= []
          error_messages[:field_errors] << error_message
        end
        error_messages.merge!({planning_fields: planning})
        render json: { success: false, errors: error_messages }
      }
    end
  end

  def verify_incident_associate_permission
    item_ids = params[:itil_item]
    item_count = permissible_incidents.where(:id => item_ids).count
    handle_responses(item_url) if (item_count != item_ids.length)
  end

  def verify_incident_dissassociate_permission
    permissible_item_count = permissible_incidents.where(:id => params[:module_id]).count
    handle_responses(item_url) if (permissible_item_count == 0)
  end

  def recent_templ_ids
    if params[:recent_ids]
      recent_ids = ActiveSupport::JSON.decode(params[:recent_ids])
      recent_ids.compact!
      recent_ids
    end
  end

  def load_chn_and_templates
    build_item
    @item.build_custom_field
    @item.build_change_body
  end

  def form_change_condition(conditions)
    search_condition = {}
    pos_query = ""
    search_condition[:positive_cond] = [pos_query]
    query = ""
    search_condition[:negative_cond] = [query]
    conditions.each do |condition|
      multiselect_condition = condition["is_multiselect"]
      lookup_condition = condition["is_lookup"]
      column_name = get_column_name(condition)
      return[[], false] unless column_name
      case condition["operator"]
      when 'is'
        pos_query << (pos_query.empty? ? "(#{column_name} = ?)" : " and (#{column_name} = ?)")
        search_condition[:positive_cond] << condition["value"]
      when 'selected'
        pos_query << (pos_query.empty? ? "(#{column_name} = ?)" : " and (#{column_name} = ?)")
        search_condition[:positive_cond] << '1'
      when 'is_not'
        query << (query.empty? ? "(#{column_name} IS NULL OR #{column_name} != ?)" : " and (#{column_name} IS NULL OR #{column_name} != ?)")
        search_condition[:negative_cond] << condition["value"]
      when 'not_selected'
        query << (query.empty? ? "(#{column_name} IS NULL OR #{column_name} != ?)" : " and (#{column_name} IS NULL OR #{column_name} != ?)")
        search_condition[:negative_cond] << '1'
      when 'less_than'
        pos_query << (pos_query.empty? ? "(#{column_name} < ?)" : " and (#{column_name} < ?)")
        search_condition[:positive_cond] << condition["value"]
      when 'greater_than'
        pos_query << (pos_query.empty? ? "(#{column_name} > ?)" : " and (#{column_name} > ?)")
        search_condition[:positive_cond] << condition["value"]
      when 'between'
        value = condition["value"]
        pos_query << (pos_query.empty? ? "(#{column_name} BETWEEN ? AND ? )" : " and (#{column_name} BETWEEN ? AND ? )")
        dates = value.split("-")
        search_condition[:positive_cond] << Time.zone.parse(dates.first).beginning_of_day.utc
        search_condition[:positive_cond] << Time.zone.parse(dates.last).end_of_day.utc
      when 'includes'
        pos_query << (pos_query.empty? ? "(#{column_name} IN (?))" : " and (#{column_name} IN (?))")
        search_condition[:positive_cond] << condition["value"]
      when 'includes_any'
        if multiselect_condition
          temp_query = []
          length = condition['value'].length - 1
          for array_index in 0..length do
            temp_query << "json_contains(itil_change_ms_values.multi_dropdown_data, '{\"#{column_name}\": [#{condition['value'][array_index].to_i}]}')"
          end
          pos_query << (pos_query.empty? ? "(#{temp_query.join(" OR ")})" : " and " << "(#{temp_query.join(" OR ")})")
        elsif lookup_condition
          temp_query = []
          length = condition['value'].length - 1
          for array_index in 0..length do
            temp_query << "itil_change_additional_data.#{column_name} IN (#{condition['value'][array_index].to_i})"
          end
          pos_query << (pos_query.empty? ? "(#{temp_query.join(" OR ")})" : " and " << "(#{temp_query.join(" OR ")})")
        end
      when 'does_not_include'
        if multiselect_condition
          temp_query = "JSON_EXTRACT(itil_change_ms_values.multi_dropdown_data, '$.#{column_name}') is NULL OR !(json_contains(itil_change_ms_values.multi_dropdown_data, '{\"#{column_name}\": [#{condition["value"].map(&:to_i)}] }' ))"
          pos_query << (pos_query.empty? ? temp_query : " and " << temp_query)
        elsif lookup_condition
          temp_query = "(itil_change_additional_data.#{column_name} IS NULL OR itil_change_additional_data.#{column_name} NOT IN (?))"
          pos_query << (pos_query.empty? ? temp_query : " and " << temp_query)
          search_condition[:positive_cond] << condition["value"].map(&:to_i)
        else
          temp_query = "(#{column_name} IS NULL OR #{column_name} NOT IN (?))"
          pos_query << (pos_query.empty? ? temp_query : " and " << temp_query)
          search_condition[:positive_cond] << condition["value"]
        end
      when 'is_empty'
        if multiselect_condition
          temp_query = "JSON_EXTRACT(itil_change_ms_values.multi_dropdown_data, '$.#{column_name}') is NULL"
          pos_query << (pos_query.empty? ? temp_query : " and " << temp_query)
        elsif lookup_condition
          temp_query = "itil_change_additional_data.#{column_name} IS NULL"
          pos_query << (pos_query.empty? ? temp_query : " and " << temp_query)
        end
      when 'is_not_empty'
        if multiselect_condition
          temp_query = "JSON_EXTRACT(itil_change_ms_values.multi_dropdown_data, '$.#{column_name}') is not NULL"
          pos_query << (pos_query.empty? ? temp_query : " and " << temp_query)
        elsif lookup_condition
          temp_query = "itil_change_additional_data.#{column_name} IS not NULL"
          pos_query << (pos_query.empty? ? temp_query : " and " << temp_query)
        end
      end
    end
    [search_condition, true]
  end

  def get_column_name(condition)
    if condition['is_default']
      itil_change_attributes.has_attribute?(condition['column_name']) ? condition['column_name'] : nil
    elsif condition['is_multiselect']
      Itil::ChangeField::MS_FIELDS.include?(condition['column_name']) ? condition['column_name'] : nil
    elsif condition['is_lookup'] || condition['is_global']
      itil_change_additional_data_attributes.has_attribute?(condition['column_name']) ? condition['column_name'] : nil
    else
      itil_change_cust_field_attributes.has_attribute?(condition['column_name']) ? "itil_change_cust_fields.#{condition['column_name']}" : nil
    end
  end

  def itil_change_attributes
     @itil_change_attributes ||= Itil::Change.new
  end

  def itil_change_additional_data_attributes
    @itil_change_additional_data_attributes ||= Itil::ChangeAdditionalData.new
  end

  def itil_change_cust_field_attributes
    @itil_change_cust_field_attributes ||= Itil::ChangeCustField.new
  end

  def scoper
    eval "Itil::#{cname.classify}"
  end

  def cname
    @cname ||= controller_name.singularize
  end

  def nscname
    @nscname ||= controller_path.gsub('/', '_').singularize
  end

  def set_selected_tab
    @selected_tab = :changes
  end

  #This Method is not used anywhere
  def set_total_entries(page, per_page)
    @items.total_entries = (per_page.to_f*(page.to_f-1))+@items.length if @items.length != per_page.to_i
  end

  def allowed_quick_assign_fields
      ['agent','status','priority']
  end

  def redirect_url
    itil_changes_path
  end

  def save_and_close?
    !params[:save_and_close].blank?
  end

  def process_item
    update_problem if params[:problem_id].present?
    update_ticket if params[:ticket_id].present?
  end

  def update_problem
    problem_validator = Itil::MultiAssociationValidation.new(items: params[:problem_id], item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], item_column: :display_id, current_user: current_user)
    Itil::MultiAssociationService.call(base_item: @item, associated_items: problem_validator.permitted_items.map(&:id), associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:problem], action: :link) if problem_validator.valid?
  end

  def update_ticket
    ticket_validator = Itil::MultiAssociationValidation.new(items: params[:ticket_id], item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], item_column: :display_id, current_user: current_user)
    Itil::MultiAssociationService.call(base_item: @item, associated_items: ticket_validator.permitted_items.map(&:id), associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], action: :link) if ticket_validator.valid?
  end

  def destination_path type #Type will be change or change_cause or release or incident to call methods defined above
    send("unlink_#{type.include?("change")? "incident" : type}_itil_change_path", @item)
  end

  def after_destroy_url
      itil_changes_url
    end

  def get_item type
    if type.to_sym == :release
      @item.release
    elsif type.to_sym == :problem
      @item.list_problems.find_by(display_id: params[:module_id])
    elsif type.to_sym == :change_cause
      @item.list_incidents_caused.find_by(display_id: params[:module_id])
    elsif type.to_sym == :project
      retrieve_project @item.project_id
    else
      @item.list_incidents.find_by(display_id: params[:module_id])
    end
  end

  def scoper_user_filters
    filters = current_account.change_filters.my_filters(current_user, :change)
    is_native_mobile? ? filters.select { |cf| cf.data[:advanced_data_hash].blank? } : filters
  end

  def redis_key
    session_id = session[:session_id]
    ITIL_CHANGE_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id }
  end

  def filter_items
    @items = @items.filter_records(params: params, filter: Itil::Filters::CustomChangeFilter)
  end

  def get_updated_change_count
    pluralize(@items.length, t('itil.change.flash.change_was'), t('itil.change.flash.changes_were'))
  end

  def set_current_account_as_tenant
    set_current_tenant(current_account)
  end

  def parse_time(date, time)
    formatted_date = default_date_format(date)
    Time.zone.parse("#{formatted_date} #{time}").utc
  end

  def br_options
    # Skipping Planning Fields for side Modal change creation (asset, ticket, problem) and also in API v1
    (%i(asset_id ticket_id problem_id).any? { |key| params[key].present? } || api_call?) ? { skip_field_type: [:planning_fields] } : {}
  end

  def business_rules_params
    br_params = params_hash(params.deep_dup)
    br_params[nscname].deep_merge!(@planning_params) if @planning_params
    br_params[nscname][:attachments] = @attachments if @attachments
    br_params
  end

  def render_attach_ci
    respond_to do |format|
      if params[:itil_change][:cmdb_requests_attributes][:type].to_i == Cmdb::Request::ITEM_TYPE[:cmdb_service]
        requests = @item.cmdb_impacted_service_requests.includes(item: [:agent, :department, :location])
        format.js { render partial: 'itil/shared/tabs/list_ci_services', locals: { requests: requests, assets_count: requests.length } }
      else
        format.js { render partial: "itil/shared/attach_ci", locals: { item: @item.reload } }
        format.nmobile { render json: { success: true } }
      end
    end
  end

  def add_lookup_option
    field = Account.current.change_fields_from_cache.detect { |f| f.name == params[:type] }
    return unless field
    value = lookup_field_values(field, params[:value])
    value.to_json
  end

  # Handles API cases without user_session or from customer portal
  def customer?
    current_user.nil? || current_user.customer?
  end

  def redirect_to_ember_url
    redirect_to Itil::PcrPathHelper.ember_path('change'.freeze, params)
  end
end
