# Agent side spotlight search
#
class Search::V2::SpotlightController < ApplicationController

  include Search::SearchResultJson
  include Search::V2::AbstractController
  helper Search::SearchHelper
  helper AutocompleteHelper
  helper Search::TicketSearch
  helper Itil::ItilHelperMethods
  helper Search::AlertSearch
  helper Search::Device42Search
  include Search::AlertConcern
  include Redis::OthersRedis
  include Itil::Permissions
  include RequesterPmHelper
  include Search::V2::SearchHelper
  include Search::Device42Search

  before_action :trim_search_term, except: [:ticket_filters, :alert_filters, :device_filters, :asset_filters, :resource_filters, :software_component_filters, :business_service_filters, :application_group_filters, :application_component_filters]
  before_action :set_search_sort_cookie
  before_action :save_search_filters, only: [:tickets, :archived_tickets, :alerts, :tasks, :devices, :assets, :resources, :software_models, :business_services, :application_groups, :application_components]
  before_action :get_search_filters, only: [:tickets, :ticket_filters, :alerts, :alert_filters, :archived_tickets, :tasks, :devices, :assets, :resources, :software_models, :device_filters, :asset_filters, :resource_filters, :software_component_filters, :business_services, :application_groups, :application_components, :business_service_filters, :application_group_filters, :application_component_filters]
  before_action :view_journey_requests?, only: [:journey_requests]

  # Tickets scoped spotlight search
  def tickets
    if privilege?(:manage_tickets)
      @search_context = (!@suggest && @current_options.present?) ? :filtered_ticket_search : :tickets_global_search
      @klasses        = ['Helpdesk::Ticket']
      search(ticket_assoc)
    else
      redirect_user
    end
  end

  def archived_tickets
    if Account.current.ticket_archival? && privilege?(:manage_tickets)
      @search_context = (!@suggest && @current_options.present?) ? :filtered_archive_ticket_search : :archive_tickets_global_search
      @klasses        = ['ArchiveTicket']
      search({'archiveticket' => { model: Archival::ArchivalConstants::ARCHIVED_MAPPING_MODEL, associations: [ { requester: :avatar }, :responder, :group], find_by: :ticket_id }})
    else
      redirect_user
    end
  end

  def tasks
    if task_privilege?
      @search_context = :tasks_global_search
      @klasses        = ['Itil::ItTask']
      search(esv2_agent_models)
    else
      redirect_user
    end
  end

  def alerts
    if Ams.enabled_in_current_account? && privilege?(:view_alerts)
      @result_set = Search::V2::GlobalAlertSearchHandler.new({
        account_id:   Account.current.id,
        exact_match:  false,
        current_page: @current_page,
        offset:       @offset,
        types:        ['alert'],
        es_params:    alerts_es_params
      }).query
      @result_set.deep_symbolize_keys
      process_alert_results_spotlight
      render_page_details
      handle_rendering unless @no_render
    else
      redirect_user
    end
  end

  def journey_requests
    @search_context = :journeyrequest
    @klasses        = ['JourneyRequest']
    search({'journeyrequest' => { model: 'Journey', associations: [] }})
  end

  def solutions
    if privilege?(:view_solutions)
      if Account.current.er_article_fts?
        @result_set = Solution::Article::FullTextSearch.new(params: solution_search_params).call
        process_results
      else
        @search_context = :solutions_global_search
        @klasses = ['Solution::Article']
        search(esv2_agent_models)
      end
    else
      redirect_user
    end
  end

  { requesters: {priv: :view_contacts, context: :contacts_global_search, model: ['User']}, 
    changes: {priv: :view_changes, context: :changes_global_search, model: ['Itil::Change']},
    problems: {priv: :view_problems, context: :problems_global_search, model: ['Itil::Problem']},
    workspaces: {priv: :view_workspace, context: :workspaces_global_search, model: ['Workspace'] },
    locations: {priv: :view_locations, context: :locations_global_search, model: ['Cmdb::Location'] },
    releases: {priv: :view_releases, context: :releases_global_search, model: ['Itil::Release']},
    contracts: {priv: :view_contracts, context: :contracts_global_search, model: ['Cmdb::Contract']}, 
    config_items: {priv: :view_ci, context: :assets_global_search, model: ['Cmdb::ConfigItem'], check_device42: true},
    agents: {priv: :view_agents, context: :agents_global_search, model: ['User'], model_assoc: { 'user' => { model: 'User', associations: [ :avatar, :agent ] }}},
    departments: {priv: :view_department, context: :departments_global_search, model: ['Itil::Department']},
    purchase_orders: {priv: :view_purchase_orders, context: :purchase_orders_global_search, model: ['Pom::PurchaseOrder']},
    requested_documents: {priv: :view_requested_document, context: :requested_documents_global_search, model: ['Catalog::RequestedDocument']}
  }.each do |k,v|
    define_method("#{k}") do
      additional_check = v[:check_device42] ? !Account.current.itam_powered_from_device42? : true
      if privilege?(v[:priv]) && additional_check
        @search_context = v[:context]
        @klasses        = v[:model]
        search(v[:model_assoc] || esv2_agent_models)
      else
        redirect_user
      end
    end
  end


  def change_list_for_window
    end_time = DateTime.now
    # duration will contain any one of the below [1_weeks, 2_weeks, 1_months, 2_months, 3_months]
    details = params[:duration].split('_')
    @start_time = end_time.safe_send("#{details[1]}_since", -details[0].to_i).beginning_of_day.utc
    @end_time = end_time.utc

    @klasses        = ['Itil::Change']
    @search_context = :changes_for_windows
    search(esv2_agent_models)
  end

  def projects
    begin
      params[:term] = @es_search_term
      params[:exact_match] = true if @exact_match
      if current_account.fr_pm_enabled? && !current_user.fr_pm_access.eql?('none')
        (handle_rendering && return) if @es_search_term.blank? or @es_search_term.length < 2
        @result_set = fetch_fr_projects
        fr_project_v2_json
      elsif current_account.features_included?(:project) && privilege?(:view_projects)
        @result_set = ServiceHelpers::ServiceHandler.make_adhoc_call(search_projects_path, "GET", {account: current_account, user: current_user, shard: request.env['SHARD'].shard_name}, params_hash(params))
        process_projects
      end
    rescue => e
      # set_result_json
      NewRelic::Agent.notice_error(e)
      Rails.logger.error "Projects Service Failure"
    end
    render_page_details
    handle_rendering unless @no_render
  end

  def search_device42(type)
    return redirect_user unless device42_search_authorized?

    @result_json = { results: [], current_page: @current_page }
    config = device42_type_config[type]
    return redirect_user unless config

    perform_device42_search(config)
    render_page_details
    handle_rendering unless @no_render
  end

  def devices
    search_device42('device')
  end

  def assets
    search_device42('asset')
  end

  def resources
    search_device42('resource')
  end

  def software_models
    search_device42('softwarecomponent')
  end

  def business_services
    search_device42('businessservice')
  end

  def application_groups
    search_device42('applicationgroup')
  end

  def application_components
    search_device42('applicationcomponent')
  end

  def project_issues
    begin
      (handle_rendering && return) if !current_account.fr_pm_enabled? || current_user.fr_pm_access.eql?('none') || @es_search_term.blank? || @es_search_term.length < 2
      params[:term] = @es_search_term
      params[:exact_match] = true if @exact_match
      @result_set = process_fr_results(:suggest_all_issues, @current_page, @size, @es_search_term)
      fr_issues_v2_json
    rescue => e
      # set_result_json
      NewRelic::Agent.notice_error(e)
      Rails.logger.error "Project Tasks Search Service Failure"
    end
    render_page_details
    handle_rendering unless @no_render
  end

  def ticket_filters
  end

  def alert_filters
  end

  def device_filters
    render 'device42_filters'
  end

  def asset_filters
    render 'device42_filters'
  end

  def resource_filters
    render 'device42_filters'
  end

  def software_component_filters
    render 'device42_filters'
  end

  def business_service_filters
    render 'device42_filters'
  end

  def application_group_filters
    render 'device42_filters'
  end

  def application_component_filters
    render 'device42_filters'
  end

  private

    def trim_search_term
      (handle_rendering && return) if @es_search_term.blank?
      @es_search_term = @es_search_term[0..Search::SearchHelper::MAX_SEARCH_TERM_LENGTH - 1] if @es_search_term.length > Search::SearchHelper::MAX_SEARCH_TERM_LENGTH
    end

  def construct_es_params
    super.tap do |es_params|
      merge_transformed_values(es_params)
      set_user_groups
      handle_workspace_search(es_params)
      handle_location_search(es_params)
      handle_ticket_search(es_params)
      handle_task_search(es_params) if task_search_enabled?
      handle_assets_search(es_params)
      handle_contracts_search(es_params)
      handle_purchase_orders_search(es_params)
      handle_requested_documents_search(es_params)
      handle_changes_for_windows(es_params)
      handle_journey_requests_search(es_params)
      es_params.merge!(get_itil_es_params)
      es_params.merge!(solution_article_es_params) if @search_context == :solutions_global_search
      es_params[:user_exclude_id] = current_user.id if @search_context == :agents_global_search
      set_sort_params(es_params)
      es_params[:size]  = @size
      es_params[:from]  = @offset
    end
  end

  def merge_transformed_values(es_params)
    return unless filtered_ticket_search_context? && @current_options.present?
      transformed_values = Search::KeywordSearch::Transform.new(@current_options).transform
      es_params.merge!(transformed_values)
  end

  def set_user_groups
    @user_groups = current_user.agent_groups.pluck(:group_id)
  end

  def handle_workspace_search(es_params)
    return unless @search_context == :workspaces_global_search
    values, all_ids = workspace_values_and_ids(:view_workspace)
    set_freshquery(es_params, values, all_ids, key:'display_id')
  end

  def handle_location_search(es_params)
    return unless @search_context == :locations_global_search
    values, all_ids = workspace_values_and_ids(:view_locations)
    set_freshquery(es_params, values, all_ids)
  end

  def handle_ticket_search(es_params)
    return unless ticket_search_context?
    fq = Workspace::PermissibleQuery::TicketsGlobalSearch.build(current_user).to_s
    return if fq.blank?
    if @current_options.present? && @current_options['workspace_id'] && @current_options['workspace_id'].to_s != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
      ws_cond = Search::Fql.new('workspace_id', @current_options['workspace_id'])
      fq = Search::Fql.create_from_query(fq).f_and(ws_cond).to_s
    end
    es_params[:freshquery] = fq
  end

  def handle_task_search(es_params)
    return unless @search_context == :tasks_global_search
    fq = get_task_es_param
    return if fq.blank?
    filter_workspace_id = fetch_filter_workspace_id if @current_options.present?
    if filter_workspace_id
      ws_cond = Search::Fql.new('workspace_id', filter_workspace_id)
      fq = Search::Fql.create_from_query(fq).f_and(ws_cond).to_s
    end
    fq = extract_filter_params(fq) if filter_param_exist? || @current_options.present?
    es_params[:freshquery] = fq
  end

  def fetch_filter_workspace_id
    filtered_ws_id = @current_options.find { |opt| opt['condition'] == 'workspace_id' }&.dig('value', 0)&.to_i
    return nil if filtered_ws_id && filtered_ws_id.to_s == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
    filtered_ws_id
  end

  def filter_param_exist?
    params[:data_hash] && JSON.parse(params[:data_hash]).any?
  end

  def extract_filter_params(fql_query)
    params[:data_hash] = Task::TaskFilterQueryHash.new(
       JSON.parse(params[:data_hash] || @current_options.to_json)
        ).to_system_format.to_json

    filter_builder = Task::Filters::EsFilterBuilder.new(
      filter_name: nil,
      params: params,
      request_id: request.uuid
    )

    es_filter_obj = Filter::TaskEsFilter.new(
      filter_builder.build_execution_params,
      filter_builder.parent_module_name,
      request.uuid,
      from_search_filter: true
    )

    fql_query << " AND (#{es_filter_obj.global_search_fql_query})"

  end

  def handle_assets_search(es_params)
    return unless @search_context == :assets_global_search
    fq = Workspace::PermissibleQuery::AssetsGlobalSearch.build(current_user).to_s
    es_params[:freshquery] = fq if fq.present?
  end

  def handle_contracts_search(es_params)
    return unless @search_context == :contracts_global_search
    fq = Workspace::PermissibleQuery::ContractsGlobalSearch.build(current_user).to_s
    es_params[:freshquery] = fq if fq.present?
  end

  def handle_purchase_orders_search(es_params)
    return unless @search_context == :purchase_orders_global_search
    values, all_ids = workspace_values_and_ids(:view_purchase_orders)
    set_freshquery(es_params, values, all_ids)
  end

  def handle_requested_documents_search(es_params)
    return unless @search_context == :requested_documents_global_search
    fql = RequestedDocument::FqlBuilder.new(user: User.current, conditions: [], search_term: @es_search_term).build
    es_params[:freshquery] = fql if fql.present?
  end

  def handle_changes_for_windows(es_params)
    return unless @search_context == :changes_for_windows
    es_params.merge!({empty_change_window: true, created_at_gte: @start_time, created_at_lte: @end_time})
  end

  def handle_journey_requests_search(es_params)
    return unless @search_context == :journeyrequest
    es_params[:freshquery] = journey_request_scoped_fql
  end

  def set_sort_params(es_params)
    return if (@search_sort.to_s == 'relevance') or @suggest
    es_params[:sort_by]         = @search_sort
    es_params[:sort_direction]  = @sort_direction
  end

  def workspace_values_and_ids(key)
    [
      current_user.workspace_ids_for_privilege_without_global(key),
      Account.current.workspaces_from_cache.map(&:display_id)
    ]
  end

  def set_freshquery(es_params, values, all_ids, key: 'workspace_id')
    fq = Search::Fql::GenericQuery.new(key: key, values: values, all_ids: all_ids).build_condition
    es_params[:freshquery] = fq if fq.present?
  end

  def filtered_ticket_search_context?
    @search_context == :filtered_ticket_search || @search_context == :filtered_archive_ticket_search
  end

  def ticket_search_context?
    @search_context == :tickets_global_search || @search_context == :archive_tickets_global_search || filtered_ticket_search_context?
  end

    def user_agent_groups
      @user_agent_groups ||= current_user.agent.member_observer_groups.pluck(:group_id)
    end

    def process_projects
      project_v2_json
    end

    def process_results
      @result_json[:results] << { :heading => false } if @suggest
      @result_set.each_with_index do |result, ind|
        break if ( @suggest && ind == @size )
        @result_json[:results] << send(%{#{result.class.model_name.singular}_json}, result) if result
      end
      render_page_details
      if @suggest && !@result_set.empty?
        mod_type = get_module_type(@result_set.first)
        @result_json[:results] << { :module_total => @result_set.total , :result_type => "view_all", :module_url => "/search/#{params[:action]}" ,:term => @search_key, :module_type => mod_type }
      end
      @result_json[:current_page] = @current_page
      @result_json[:total_pages]  = @result_set.total_pages
      @search_results             = (@search_results.presence || []) + @result_set
      super
    end

    def handle_rendering
      @result_json = @result_json.to_json unless @suggest
      @account_time_zone   = ActiveSupport::TimeZone::MAPPING[Account.current.time_zone]
      respond_to do |format|
        format.html do 
          if request.xhr? and !request.headers['X-PJAX']
            render :partial => '/search/result'
          else
            render 'search/index'
          end
        end
        format.js do 
          render :partial => 'search/search_sort'
        end
        format.json do
          if @suggest
            @result_json.merge!({
              :term => @search_key,
              :no_results_text => (t('search.no_matching_results', :search_key => h(@search_key)).html_safe if @search_results.blank?)
            })
            @result_json[:results] << { heading: false } if @result_set.nil? #must use nil? instead of blank? as { heading: false } will get appended twice if blank? is used
          end
          render :json => @result_json
        end
        format.nmobile do
          @result_set.nil? ? (render json: { results: [] }) : (render json: { results: @result_set.map(&:to_mob_json_search) })
        end
      end
    end

    def redirect_user
      redirect_to all_search_v2_spotlight_index_path
    end

    ######################
    ### Before filters ###
    ######################

    def initialize_search_parameters
      super
      @es_search_term = ( @exact_match ? Search::Utils.extract_term(@search_key, @exact_match) : @search_key ) if tpcr_module?
      # Handle trash view sorting for solutions search
      @sort_direction = params[:dir] || 'desc'
      @search_sort = search_sort
      @result_json    = { results: [], current_page: @current_page}
      @suggest        = true if params['suggest'].eql?('true')
      @size           =  @suggest ? Search::Utils::MODULE_SEARCH : (params[:agent_suggest] ? Search::Utils::SUGGEST_CARDS_SIZE : Search::Utils::MAX_PER_PAGE)
    end

    def search_sort
      if params[:action] == 'solutions' && params[:filter] == 'trash' && current_account.er_solution_soft_delete?
        params[:search_sort] || cookies[:search_sort].presence || params['sort_by'] || 'updated_at'
      else
        params[:search_sort] || cookies[:search_sort]
      end
    end

    def tpcr_module?
      Search::SearchHelper::TPCR.include?(params[:action])
    end

    def set_search_sort_cookie
      cookies[:search_sort] = { value: @search_sort, httponly: true }
    end
    
    def filter_params?
      params[:filter_params].present?
    end

    # ESType - [model, associations] mapping
    # Needed for loading records from DB
    #
    def esv2_agent_models
      @esv2_agent_spotlight ||= {
        'article'       => { model: 'Solution::Article',  associations: [ :user, {folder: :category} ] }, 
        'user'          => { model: 'User',               associations: [ :avatar, :primary_email ] },
        'problem'       => { model: 'Itil::Problem', associations: [ :problem_body, :group, :owner, :itil_module_status,  
          :itil_module_state, { :requester => :avatar }] },
        'change'        => { model: 'Itil::Change', associations: [ :change_body, :group, :owner, :itil_module_status, 
          :itil_module_state, { :requester => :avatar } ]},
        'release'       => { model: 'Itil::Release', associations: [:release_body, :group, :owner, :itil_module_status,  
          :itil_module_state, { :requester => :avatar }]},
        'task' => {model: 'Itil::ItTask', associations: [ { user: :avatar }, :owner, :task_state, :group]},
        'contract'      => { model: 'Cmdb::Contract', associations: [ current_data: [ { requester: :avatar }, :approver ] ] },
        'configitem'    => { model: 'Cmdb::ConfigItem', associations: [ :agent, :ci_type, :location, :department, { user: :avatar } ] },
        'department'    => { model: 'Itil::Department', associations: [:head, :prime_user] },
        'purchaseorder' => { model: 'Pom::PurchaseOrder', associations: [:vendor] },
        'workspace' => {model:  WorkspaceService::Manager.get_service.entity.name, associations: []},
        'location' => {model: 'Cmdb::Location', associations: []},
        'requesteddocument' => { model: 'Catalog::RequestedDocument', associations: [:document_template, :workspace, :direct_attachment, { requested_item: :ticket }, { user: :avatar }], permissible: true }
      }
    end

    def ticket_assoc
      model = {'ticket' => {model: 'Helpdesk::Ticket'}}
      model['ticket'][:associations] = [{requester: :avatar}, :ticket_states, :ticket_body, :ticket_status, :responder, :group] unless @suggest
      model
    end

    def set_result_json
      @result_json = @result_json.to_json
    end

    def redis_key
    	return :search_alert_filter if action_name.eql?('alert_filters') || action_name.eql?('alerts')
      return :search_task_filter if task_search_enabled? && action_name.eql?('tasks')
    	return :search_itam_device_filter if action_name.eql?('device_filters') || action_name.eql?('devices')
    	return :search_itam_asset_filter if action_name.eql?('asset_filters') || action_name.eql?('assets')
    	return :search_itam_resource_filter if action_name.eql?('resource_filters') || action_name.eql?('resources')
    	return :search_itam_software_filter if action_name.eql?('software_component_filters') || action_name.eql?('software_models')
    	return :search_itam_business_service_filter if action_name.eql?('business_service_filters') || action_name.eql?('business_services')
    	return :search_itam_application_group_filter if action_name.eql?('application_group_filters') || action_name.eql?('application_groups')
    	return :search_itam_application_component_filter if action_name.eql?('application_component_filters') || action_name.eql?('application_components')
    	((params['view'].eql?('archived_tickets') || action_name.eql?('archived_tickets')) ? :search_archive_ticket_filter : :search_ticket_filter)
    end

    def save_search_filters
      return unless params[:data_hash]
      if task_search_enabled? && action_name.eql?('tasks')
        @current_options = JSON.parse(params[:data_hash]) || {}
      else
        @current_options = JSON.parse(params[:data_hash]).inject(:merge) || {}
      end
      if @current_options.present?
        set_others_redis_key(Redis::RedisKeys.multi_key(redis_key, current_account.id, current_user.id), @current_options.to_json, 1800)
      else
        remove_others_redis_key(Redis::RedisKeys.multi_key(redis_key, current_account.id, current_user.id))
      end
    end

    def get_search_filters
      return if @current_options
      filter_str = get_others_redis_key(Redis::RedisKeys.multi_key(redis_key, current_account.id, current_user.id))
      @current_options = filter_str ? JSON.parse(filter_str) : {}
      workspace_id = params['workspace_id'] || Workspace.mode_based_workspace_id
      @curr_workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id.to_i]
    end

    def render_page_details
      return if @suggest
      total_entries = get_total_entries
      options = {
                 :per_page => Search::V2::PaginationWrapper::MAX_PER_PAGE,
                 :current_page => @current_page,
                 :total_pages => (total_entries.to_f / (@size)).ceil,
                 :search_term => html_escape(@search_key),
                 :previous_label => '<span></span>',
                 :next_label => '<span></span>'
               }
      @result_json[:pagination_str] = itil_pagination_html("/search/#{get_module_url}", options, false)
      @result_json[:offset]  = @offset
      @result_json[:total_entries]  = total_entries
    end

    def get_total_entries
      return 0 unless @result_set

      total_entries =
        if @result_set.respond_to?(:total_entries)
          @result_set.total_entries
        else
          @result_set["total_entries"] || @result_set[:total_entries]
        end

      total_entries.presence || 0
    end

    def device42_search?
      %w[devices assets resources software_models business_services application_groups application_components].include?(params[:action])
    end

    def fetch_fr_projects
      begin
        params[:term] = @es_search_term
        params[:exact_match] = true if @exact_match
        @result_set = process_fr_results(:filter_projects, @current_page, @size, @es_search_term)
      rescue => e
        Rails.logger.error "Freshrelease filter_projects api exception - #{e.message} - #{e.backtrace.first}"
        raise e
      end
    end

    def get_module_url
      case params[:action]
      when 'journey_requests'
        'journeys/requests'
      else
        params[:action]
      end
    end

    def view_journey_requests?
      return if privilege?(:view_journey_requests)
      redirect_user
    end

    def searchable_types
      if task_search_enabled?
        super.map do |type|
          (type == 'ittask') ? 'task' : type
        end
      else
        super
      end
    end

    def device42_es_params
      {
        search_term: @es_search_term,
        account_id: Account.current.id,
        size: @size,
        sort_by: @search_sort,
        sort_direction: @sort_direction
      }
    end

    def add_device42_section(type, items)
      return if items.blank?
      add_module_details(type)
      process_device42_items(type, items)
      add_view_all_result(type, items) if show_view_all?(items)
    end

    def add_module_details(type)
      return if device42_search?
      @result_json[:results] << device42_module_details(type) unless @suggest
    end

    def process_device42_items(type, items)
      index = 0
      while index < items.size
        break if @suggest && index >= @size
        json = build_device42_json(type, items[index])
        @result_json[:results] << json if json.present?
        index += 1
      end
    end

    def build_device42_json(type, item)
      case type
      when 'devices'
        device42_device_json(item, item["device_id"])
      when 'resources'
        device42_resource_json(item, item["id"])
      when 'assets'
        device42_asset_json(item, item["asset_id"])
      when 'software_models'
        device42_software_component_json(item, item["id"])
      when 'business_services'
        device42_business_service_json(item, item["businessapp_id"])
      when 'application_groups'
        device42_application_group_json(item, item["affinity_group_id"])
      when 'application_components'
        device42_application_component_json(item, item["appcomp_id"])
      end
    end

    def show_view_all?(items)
      @suggest && items.size > 0
    end

    def add_view_all_result(type, items)
      module_name = type.singularize
      @result_json[:results] << {
        module_total: items.size,
        result_type: "view_all",
        module_url: "/search/config_items?device42_type=#{type}",
        term: @search_key,
        module_type: module_name
      }
    end

    def device42_search_authorized?
      Account.current.itam_powered_from_device42? && privilege?(:view_ci)
    end

    def device42_type_config
      {
        'device' => { search_type: 'device', result_key: 'devices', section_name: 'devices', log_prefix: 'Device42' },
        'asset' => { search_type: 'asset', result_key: 'assets', section_name: 'assets', log_prefix: 'Device42 assets' },
        'resource' => { search_type: 'resource', result_key: 'resources', section_name: 'resources', log_prefix: 'Device42 resources' },
        'softwarecomponent' => { search_type: 'softwarecomponent', result_key: 'softwarecomponents', section_name: 'software_models', log_prefix: 'Device42 software components' },
        'businessservice' => { search_type: 'businessservice', result_key: 'businessservices', section_name: 'business_services', log_prefix: 'Device42 business services' },
        'applicationgroup' => { search_type: 'applicationgroup', result_key: 'applicationgroups', section_name: 'application_groups', log_prefix: 'Device42 application groups' },
        'applicationcomponent' => { search_type: 'appcomp', result_key: 'applicationcomponents', section_name: 'application_components', log_prefix: 'Device42 application components' }
      }
    end

    def perform_device42_search(config)
      @d42_result = Search::V2::GlobalDevice42SearchHandler.new({
        account_id: Account.current.id,
        exact_match: @exact_match,
        types: [config[:search_type]],
        current_page: @current_page,
        offset: @offset,
        es_params: device42_es_params,
        filter_params: @current_options || {}
      }).specific_search
      @result_set = @d42_result
      process_device42_search_results(config)
    rescue StandardError => e
      Rails.logger.error "#{config[:log_prefix]} search failed: #{e.message}"
      NewRelic::Agent.notice_error(e)
      @d42_result = {}
      @result_set = {}
    end

    def process_device42_search_results(config)
      return unless @d42_result && @d42_result[config[:result_key]].present?

      @search_results = @d42_result[config[:result_key]]
      add_device42_section(config[:section_name], @d42_result[config[:result_key]])
    end

    def solution_search_params
      { search_term: @es_search_term }.tap do |search_params|
        next if @search_sort.eql?('relevance')
        search_params[:sort_by] = @search_sort
        search_params[:dir] = @sort_direction
      end
    end
end
