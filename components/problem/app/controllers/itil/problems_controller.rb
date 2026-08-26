class Itil::ProblemsController < ApplicationController

  include ClosureRulesErrorsHelper
  include ClosureRulesUtil
	include ActionView::Helpers::TextHelper
	include HelpdeskControllerMethods
  include Itil::ItilControllerMethods
	include Itil::ProblemConstants
  include Itil::RedisKeys
  include Redis::TicketsRedis
  include Itil::Search::ItilSearch
  include Itil::ItilFilterControllerMethods
  include Itil::Permissions
  include Itil::PcrPathHelper
  include Cmdb::AssetPermissionsConcern
  helper Problem::ProblemsHelper
  helper AutocompleteHelper
  helper Itil::ItTasksHelper
  include FormatDates
  include StrongParams::Itil

  before_action :redirect_to_ember_url, only: [:index, :show, :new], if: [:web_request?, -> { request.get? }], unless: [:api_call?]
  skip_before_action :build_item
  skip_before_action :load_itil_item, :load_itil_items, raise: false
  alias :build_problem :build_item
  alias :load_problem :load_itil_item

  before_action { |c| c.requires_feature :itil_modules }

  before_action :set_selected_tab
  before_action :accessible_workspace, only: [:create, :update, :apply_workspace, :move_workspace]
  before_action :build_problem, only: [:create, :new_problem, :apply_workspace]
  before_action :load_problem, only: [:show, :edit, :update, :quick_assign, :close, :known_error, :create_resolution,
                                      :unlink_resolution, :view_tab, :link_incident, :unlink_incident, :load_detach,
                                      :link_change, :unlink_change, :attach_ci, :problem_summary, :detach_ci,
                                      :load_freshrelease_modals, :export_activities]
  before_action :filter_edit_privileged_param_ids, only: [:assign, :pick_problems, :move_workspace]
  before_action :filter_delete_privileged_param_ids, only: [:destroy, :restore]
  before_action :verify_assoc_permission, only: [:link_incident, :link_change]
  before_action :verify_dissoc_permission, only: [:unlink_incident, :unlink_change]
  before_action :load_notes, only: [:view_tab], if: :notes_tab?
  before_action :set_task_parent_mod, only: [:view_tab], if: :tasks_tab?
  before_action :build_resolution, only: [:create_resolution, :show]
  before_action :verfiy_access_permission, only: [:list_changes]
  before_action :validate_closure_rules, only: [:create]
  before_action :set_ticket_id_to_associate, only: [:create]

	def index
    problems = permissible_problems
    @items = problems.filter_records(params: params, filter: 'Itil::Filters::CustomProblemFilter')
    if card_view? && flash[:bulk_failed_items_hash].present?
      @failed_item_hash = []
      flash[:bulk_failed_items_hash].each do |error_name,item_ids|
        failed_hash = { error_heading: t("js_translations.error_heading.#{error_name}"), 
          failed_items: fetch_failed_items(item_ids,problems,:itil_status) }
        @failed_item_hash.push(failed_hash) if failed_hash[:failed_items].present?
      end   
    end
    respond_to do |format|
      format.html do   
        set_filter_and_view(problems)
      end
      format.js do
        set_filter_and_view(problems)
      end
      format.json do
          array = []
          @items.preload(:problem_body, :attachments, :notes, :group, :change, :custom_field).each { |problem| 
            #Removing the root node, so that it conforms to JSON REST API standards
            array << problem.as_json['itil_problem'.freeze]
          }
          render :json => array
      end
    end
	end

  def new
    @item = scoper.new
    @item.workspace_id = Workspace.mode_based_workspace_id
    @item.build_problem_body
  end

  def new_problem
    @linked_item = current_account.tickets.find_by(display_id: params[:id])
    @item.subject = @linked_item.subject
    @item.workspace_id = @linked_item.workspace_id
    @item.build_problem_body(:description_html => "<br />#{@linked_item.description_html}")
    render :partial => "new_problem", :locals => { :redirect_to => params[:redirect_to] }
  end

	def close
		@item.update(:status => CLOSED)
    flash[:notice] = render_to_string(:partial => '/itil/problems/close_notice')
    redirect_to redirect_url
	end

	def known_error
    @item.update(:known_error => params[:value])
 	  render body: "success"
  end

  def create_resolution
  	return if @item.resolution_exists?(@article.art_type)
		if @article.save
			problem_article = @item.problem_articles.build(:article_id => @article.id, :account_id => current_account.id)
      if problem_article.save
        render :partial => "itil/problems/resolution/create_resolution", :locals => {
        	:type => SOLUTION_TOKEN_BY_KEY[@article.art_type].to_s, :problem_article => problem_article}
      else
        render :json => { :status => false, :errors => problem_article.errors }.to_json
      end
    else
      render :json => {:status => false, :errors => @article.errors.full_messages}
      # render :partial => "itil/problems/resolution/solution"
		end
	end

  def solution_categories
    sol_results = []
    categories = current_account.solution_categories.where(workspace: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, params[:workspace_id].to_i]).select(:id, :name)
    categories.each do |category|
      solution_folders = category.folders_managed_by_agent_groups.map {|sol_folder| {id: sol_folder.id, name: sol_folder.name}}
      sol_results.push({ category: category.name, folders: solution_folders }) if solution_folders.present?
    end
    respond_to do |format|
      format.json { render :json => sol_results }
    end
  end

	def unlink_resolution
    if @item.problem_articles.find(params[:problem_article_id]).destroy
      render :partial => "itil/problems/resolution/destroy_resolution", :locals => {
      	:problem_article_id => params[:problem_article_id]}
    else
      render :json => { :success => false }.to_json
    end
  end

  def pick_problems
    failed_items = assign_itil_items current_user
    return render json: { errors: assign_multiple_error_response(failed_items) } if params[:wlm]
    respond_to do |format|
      format.html{ 
        set_failed_items_flash(@items.length, "failed_pick_items", { unprivileged_tickets: @unprivileged_ids || [], invalid_agent_group_items: failed_items })
        redirect_back(fallback_location: root_url)
      }
      format.json { render :json=>@items.to_json }
    end  
  end

  def assign
    user = params[:owner_id] ? current_account.technicians.find(params[:owner_id]) : current_user
    failed_items = assign_itil_items user
    return render json: { errors: assign_multiple_error_response(failed_items) } if params[:wlm]
    respond_to do |format|
      format.html {
        set_failed_items_flash(@items.length, "failed_items_assign", { unprivileged_tickets: @unprivileged_ids || [], invalid_agent_group_items: failed_items }, user)
        if user === current_user && @items.size == 1
          failed_items.present? ? ( redirect_back(fallback_location: root_url) ) : ( redirect_to itil_problem_path(@items.first) )
        else
          redirect_back(fallback_location: root_url)
        end
      }
      format.json { render :json => @items.to_json }
    end
  end

  def list_incidents
    @items = current_account.tickets.permissible(current_user).visible.incidents_for_problem.exclude_archived_ws.includes(:ticket_status).to_a
    render :partial => "itil/shared/link_module", :locals => { :mod => "incident",:multiple => true, :filter_string => "incidents_for_problem",
      :items => @items, :destination => link_incident_itil_problem_path(:id => params[:id])}
  end

  def link_incident
      Itil::MultiAssociationService.call(base_item: @item, associated_items: params[:itil_item], associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], action: :link)
      redirect_to itil_problem_path :anchor => "associations"
  end

  def unlink_incident
    Itil::MultiAssociationService.call(base_item: @item, associated_items: params[:module_id], associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:ticket], action: :unlink)
    redirect_to itil_problem_path :anchor => "associations"
  end

  def list_changes
    current_problem = Account.current.problems.find_by(display_id: params[:id])
    associated_change_ids = current_problem.changes_attribute_for_getter
    @items = permissible_changes.where.not(id: associated_change_ids).latest.includes(:itil_module_status).all
    render :partial => "itil/shared/link_module", :locals => { :mod => "change",
                                                               :items => @items,
                                                               :filter_string => "changes_for_problems",
                                                               :destination => link_change_itil_problem_path(:id => params[:id]),
                                                               multiple: true }
  end

  def link_change
    associated_items = params[:itil_item]
    Itil::MultiAssociationService.call(base_item: @item, associated_items: associated_items, associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change], action: :link)
    redirect_to itil_problem_path :anchor => "associations"
  end

  def unlink_change
    Itil::MultiAssociationService.call(base_item: @item, associated_items: params[:module_id], associated_item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change], action: :unlink)
    redirect_to itil_problem_path :anchor => "associations"
  end

  def view_tab
    if activities_tab? && current_account.problem_activities_to_central?
      render json: { data: load_activities }
    else
      show_content
    end
  end

  def load_detach
    render :partial => "itil/shared/detach_module", :locals => { :destination => destination_path(params[:type]),
                                                                 :item => get_item(params[:type])}
  end

  def quick_assign
    flag = true
    field_value = params[:value].to_i if params[:value].present?
    if allowed_quick_assign_fields.include?(params[:assign])
      @item.send("#{params[:assign]}=", params[:value]) if @item.respond_to?(params[:assign])
      if params[:assign] == 'status' && Itil::ProblemConstants::RESOLVED_STATUSES.include?(field_value)
        closure_rules_validation(@item)
        flag = @item.errors.blank?
        @item.skip_closure_rules = true
      end
    else
      flag = false
    end
    @item.save if flag
    @response_data = {success: flag}
    @response_data[:failed_flash] = construct_closure_rules_error(@item, :toastr_without_links) if params[:assign] == 'status' && !flag
    render json: @response_data.to_json
  end

  def attach_ci
    @item.update(params[:itil_problem])
    respond_to do |format|
      format.js{ render(partial: "itil/shared/attach_ci", locals: {item: @item.reload})}
    end
  end

  def problem_summary
    render :partial => "itil/shared/update_itil_modules", :locals => {:mod => "problem"}
  end

  def apply_workspace
    @item.build_custom_field if @item.custom_field.nil?
    @item.build_problem_body if @item.problem_body.nil?
    @item.due_by = parse_date(params[nscname][:due_by_date], params[nscname][:due_by_time])
    @cmdb_requests = @item.cmdb_requests
    respond_to do |format|
      format.js do
        locals_param = { partial_locals: { association_page: params.key?(:ticket_display_id) && params.key?(:redirect_to), show_header: !(params.key?(:ticket_display_id) && params.key?(:redirect_to)) } }
        locals_param[:partial_locals].merge!({ change_id: params[:ticket_display_id], redirect_url: params[:redirect_to] }) if params.key?(:ticket_display_id) && params.key?(:redirect_to)
        render partial: '/itil/problems/apply_workspace', locals: locals_param
      end
    end
  end

	protected

		def process_item
      redirect_to_ticket if params[:ticket_display_id]
		end

    def scoper
      eval "Itil::#{cname.classify}"
    end

    def cname
      @cname ||= controller_name.singularize
    end

  def validate_closure_rules
    return unless params[:ticket_display_id] && Itil::ProblemConstants::CLOSED.eql?(params[:itil_problem][:status].to_i)
    problem_closure_config = Config.ws_closure_rules_problem_config(@item.workspace)&.dig(:problem, :closed)
    return unless problem_closure_config.present?
    return unless problem_closure_config.include?('check_incident_closed') || problem_closure_config.include?('check_incident_closed_or_resolved')
    assoc_ticket = current_account.tickets.select(:status).find_by(display_id: params[:ticket_display_id])
    unless (problem_closure_config.include?('check_incident_closed') && assoc_ticket.status.eql?(::Ticket::TicketField::TicketStatus::CLOSED)) ||
        ((problem_closure_config.include?('check_incident_closed_or_resolved')) && (assoc_ticket.status.in?(::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES)))
        @closure_rules_error_msg = "<div class='prb-toaster'> #{t("closure_rules.problem_errors.create_problem")} </div>"
        create_error
    end
  end

	private

    def set_ticket_id_to_associate
      @item.ticket_id_to_associate = params[:ticket_display_id] if params[:ticket_display_id]
    end
    def redirect_to_ticket
      ticket = permissible_incidents.visible.find_by(display_id: params[:ticket_display_id])
      params[:redirect_to] = helpdesk_ticket_path(ticket) if ticket
  	end

  	def build_resolution
      if params[:solution_article]
        p_solution_folders = current_account.folders.where(workspace: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, @item.workspace_id.to_i])
      end
   	  folder = params[:solution_article] ? p_solution_folders.find(params[:solution_article][:folder_id]) :
      current_account.folders.where(solution_folders: {is_default: 1}).first
    	@article = folder.articles.build(params[:solution_article]) || folder.articles.build
    	@article.user_id = current_user.id
      @article.account_id = current_account.id
      @article.source = :problem
      @article.workspace_id = @item.workspace_id
    end

    def allowed_permit_action?
      [:create, :update, :attach_ci, :create_resolution, :apply_workspace, :move_workspace].include?(action_name.to_sym)
    end

    def accessible_permit_keys
      return solution_article_permit_keys if action_name.eql?('create_resolution')
      fields = [
        :subject, :priority, :status, :impact, :due_by, :due_by_date, :due_by_time, :group_id, :description, :description_html,
        :category, :sub_category, :item_category, :owner_id, :known_error, :department_id, :email_config_id, :email, :requester_id,
        :planned_start_date_date, :planned_start_date_time, :planned_start_date, :planned_end_date_date, :created_at,
        :planned_end_date_time, :planned_end_date, :planned_effort, :planned, :workspace_id, cmdb_requests_attributes: cmdb_requests_attributes_permit_keys
      ] | itil_body_permit_keys
      fields |= [custom_field_attributes: custom_fields_permit_keys] if params[permit_cname][:custom_field_attributes]
      fields
    end

    def parent_module_name
      :problem
    end

    def solution_article_permit_keys
      %i(title description art_type folder_id status user_id)
    end

    def permit_cname
      return :solution_article if action_name.eql?('create_resolution')
      super
    end

    def redirect_url
    	itil_problems_path
  	end
   #This method is not used anywhere
  	def get_updated_problem_count
      pluralize(@items.length, t('itil.problem.flash.problem_was'), t('itil.problem.flash.problems_were'))
  	end

    def set_selected_tab
      @selected_tab = :problems
    end

    def destination_path type
      send("unlink_#{type}_itil_problem_path", @item) #Type will be change or incident to call methods defined above
    end

    def allowed_quick_assign_fields
      ['agent','status','priority']
    end

    def after_destroy_url
      itil_problems_url
    end

    def get_item type
      if type.to_sym == :change
        Account.current.itil_changes.find_by(display_id: params[:module_id])
      else
        @item.list_incidents.find_by(display_id: params[:module_id])
      end
    end

    def redis_key
      session_id = session[:session_id]
      ITIL_PROBLEM_FILTERS % { account_id: current_account.id, user_id: current_user.id, session_id: session_id }
    end

    def scoper_user_filters
      current_account.problem_filters.my_filters(current_user, :problem)
    end

    def set_filter_and_view(problems)
      set_filter_constants
      @filters_options = scoper_user_filters.map { |i| {:id => i[:id], :name => i[:name], :default => false, :user_id => i.accessible.user_id} }
      @current_options = @common_filter.query_hash.map{|i|{ i["condition"] => i["value"] }}.inject({}){|h, e|h.merge! e}
      unless pjax_request?
        workspace_id = @current_options['workspace_id'] || Workspace.mode_based_workspace_id
        @curr_workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i]
        @show_options = show_options(@default_columns_filter_order, @default_columns_filter_keys_by_token, @default_columns_filter_options)
      end
      @current_view = @common_filter.id || @common_filter.name
      @is_default_filter = (!is_num?(view_context.current_filter))
    end

    def set_filter_constants
      @default_columns_filter_order = Workspace.multi_workspace_mode? ? DEFAULT_COLUMNS_FILTER_ORDER_ESM : Itil::ProblemConstants::DEFAULT_COLUMNS_FILTER_ORDER
      @default_columns_filter_keys_by_token = Itil::ProblemConstants::DEFAULT_COLUMNS_FILTER_KEYS_BY_TOKEN
      @default_columns_filter_options = Itil::ProblemConstants::DEFAULT_COLUMNS_FILTER_OPTIONS
      return unless Account.current.workload_management_enabled?
      @default_columns_filter_order = @default_columns_filter_order | %i( planned_start_date planned_end_date )
      @default_columns_filter_keys_by_token = @default_columns_filter_keys_by_token.dup.merge!({ planned_start_date: :time, planned_end_date: :time })
      @default_columns_filter_options = @default_columns_filter_options.dup.merge!({ planned_start_date: "planned_start_date", planned_end_date: "planned_end_date" })
    end

    def activities_tab?
      params[:tab_type].eql?('activity'.freeze)
    end

    def redirect_to_ember_url
      redirect_to Itil::PcrPathHelper.ember_path('problem'.freeze, params)
    end
end
