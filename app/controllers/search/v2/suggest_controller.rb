class Search::V2::SuggestController < ApplicationController

  include Search::SearchResultJson
  helper Search::SearchHelper
  include Itil::Permissions
  include ReadsToSlave
  include RequesterPmHelper
  include Search::V2::SearchHelper

  before_action :initialize_search_parameters
  before_action :trim_search_term, only: [:index]
  before_action :esv2_agent_models
  before_action :set_search_sort_cookie

  def index
    search
    search_alerts
    search_d42
    search_projects(Search::Utils::SUGGEST_CARDS_SIZE)
    search_project_issues(Search::Utils::SUGGEST_CARDS_SIZE)
    generate_result
    handle_rendering unless @no_render
  end

  def top_hits
    search
    search_alerts
    search_d42
    search_projects(Search::Utils::SUGGEST_TOP_HITS)
    search_project_issues(Search::Utils::SUGGEST_TOP_HITS)
    generate_result
    handle_rendering_for_suggest unless @no_render
  end

  private

    def search_alerts
      return unless feature?(:alert_management) && privilege?(:view_alerts)
      @result = Search::V2::GlobalAlertSearchHandler.new({
        account_id:   Account.current.id,
        exact_match:  false,
        types:        ['alert'],
        es_params:    es_params
      }).query
      @result
    end

    def search_d42
      return unless Account.current.itam_powered_from_device42? && privilege?(:view_ci)
      @d42_result = Search::V2::GlobalDevice42SearchHandler.new({
        account_id: Account.current.id,
        exact_match: false,
        types: %w[device resource asset softwarecomponent businessservice applicationgroup appcomp],
        es_params: es_params
      }).query
      @d42_result
    rescue => e
      Rails.logger.error "Device42 search failed in suggest: #{e.message}"
      NewRelic::Agent.notice_error(e)
      @d42_result = {}
    end

    def es_params
      search_term = (params[:term] || '')
      exact_match = SearchUtil.es_exact_match?(search_term)
      Hash.new.tap do |hsh|
        hsh[:search_term] = Search::Utils.extract_term(search_term, exact_match) if search_term
        hsh[:account_id] = Account.current.id
        hsh[:size] = @size
      end
    end

    def handle_rendering_for_suggest
      respond_to do |format|
        format.json do
          @result_json.merge!({
            :term => @search_key,
            :more_results_text => 
                ( @total_results > @current_page ? t('search.see_more_results', :term => h(@search_key)).html_safe : nil ),
            :no_results_text => (t('search.no_matching_results', :search_key => h(@search_key)).html_safe if @search_results.size.zero?),
            :more_results_url => more_results_url
          })
          render :json => @result_json
        end
      end
    end

    def handle_rendering
      @result_json = @result_json.to_json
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
          render :json => @result_json
        end
        format.nmobile do
          array = []
          @result_json.each do |item|
            array << item.to_mob_json_search
          end
          render :json => array
        end
      end
    end

    def search
      query_results
      yield(@search_results) if block_given?
    end

    def query_results
      begin
        request_id = request.try(:uuid)
        paginate_params = { page: @current_page.to_i, from: @offset }
        @search_results, @total = SearchService::Client.new(current_account.id).multi_query(
          construct_payload,
          request_id,
          { search_type: @template_names.join(', '), timeout: 30 }
        ).records_with_ar_multi(@esv2_model_and_assoc, current_account.id, paginate_params, @template_names)
      rescue Exception => e
        Rails.logger.error "Searchv2 exception - #{e.message} - #{e.backtrace.first}"
        NewRelic::Agent.notice_error(e)
        @search_results = Search::Utils.send(:wrap_paginate, [], @current_page, @offset, 0)
      end
      @search_results
    end

    def construct_payload
      {
        search_term: @es_search_term.to_s,
        query_contexts: get_contexts,
        limit: @size
      }.to_json
    end

    def get_contexts
      query_contexts = build_contexts_from_templates
      query_contexts << user_context if include_user_context?
      query_contexts
    end

    def build_contexts_from_templates
      @esv2_model_and_assoc.keys.zip(@template_names).map do |document, template|
        assign_query_contexts(document, template, document)
      end
    end

    def user_context
      @esv2_model_and_assoc['user'] ||= { model: 'User', associations: [] }

      assign_query_contexts(
        'user',
        Search::Utils.get_template_id('agents_global_search', @exact_match),
        'agent'
      )
    end

    def assign_query_contexts(document, template, index_name)
      params = get_params(index_name, template)
      params[:tag] = template if Account.current.itsm_task_search? && document.eql?('task')
      template = 'fullTextSearch' if template.start_with?('fullTextSearch_')
      { 'documents' => [ "#{document}" ], 'context' => template, 'params' => params.except(:freshquery, :tag), 'freshquery' => params[:freshquery] , 'tag' => params[:tag]}
    end
    def get_params(type, template = nil)
      params = {}
      case type
      when 'ticket', 'archiveticket'
        params = get_ticket_params
      when 'journeyrequest'
        params[:freshquery] = journey_request_scoped_fql
      when 'location'
        params = get_location_params(template)
      when 'workspace'
        params = get_workspace_params(template)
      when 'problem', 'change', 'release'
        params = get_itil_es_param_for_mod(type)
      when 'task'
        params[:freshquery] = get_task_es_param if task_search_enabled?
      when 'article'
        if Account.current.er_article_fts?
          params[:tag] = template
          params[:freshquery] = Solution::Article::FullTextSearch.new(params: es_params).freshquery
        else
          params.merge!(solution_article_es_params)
        end
      when 'agent'
        params[:user_exclude_id] = current_user.id
      when 'configitem'
        params = get_configitem_params
      when 'contract'
        params = get_contract_params
      when 'purchaseorder'
        params = get_purchaseorder_params
      when 'requesteddocument'
        params = get_requested_document_params(template)
      end
      params
    end

    def get_ticket_params
      params = {}
      fq = Workspace::PermissibleQuery::TicketsGlobalSearch.build(current_user).to_s
      params[:freshquery] = fq if fq.present?
      params
    end

    def get_location_params(template)
      params = {}
      values = current_user.privileged_workspace_from_cache[:view_locations] || []
      all_ids = Account.current.workspaces_from_cache.map(&:display_id)
      fq = Search::Fql::GenericQuery.new(key: 'workspace_id', values: values, all_ids: all_ids).build_condition
      params[:freshquery] = fq if fq.present?
      params[:freshquery] = params[:freshquery].present? ? "~@all:'#{@es_search_term}' and #{params[:freshquery]}" : "~@all:'#{@es_search_term}'"
      params[:tag] = template
      params
    end

    def get_workspace_params(template)
      params = {}
      values = current_user.workspace_ids_for_privilege_without_global(:view_workspace)
      all_ids = Account.current.workspaces_from_cache.map(&:display_id)
      fq = Search::Fql::GenericQuery.new(key: 'display_id', values: values, all_ids: all_ids).build_condition
      params[:freshquery] = fq if fq.present?
      params[:freshquery] = params[:freshquery].present? ? "~@all:'#{@es_search_term}' and #{params[:freshquery]}" : "~@all:'#{@es_search_term}'"
      params[:tag] = template
      params
    end

    def get_configitem_params
      params = {}
      fq = Workspace::PermissibleQuery::AssetsGlobalSearch.build(current_user).to_s
      params[:freshquery] = fq if fq.present?
      params
    end

    def get_contract_params
      params = {}
      fq = Workspace::PermissibleQuery::ContractsGlobalSearch.build(current_user).to_s
      params[:freshquery] = fq if fq.present?
      params
    end

    def get_purchaseorder_params
      params = {}
      values = current_user.privileged_workspace_from_cache[:view_purchase_orders] || []
      all_ids = Account.current.workspaces_from_cache.map(&:display_id)
      params[:freshquery] = Search::Fql::GenericQuery.new(key: 'workspace_id', values: values, all_ids: all_ids).build_condition
      params
    end

    def get_requested_document_params(template)
      params = {}
      fql = RequestedDocument::FqlBuilder.new(user: User.current, conditions: [], search_term: @es_search_term).build
      params[:freshquery] = fql if fql.present?
      params[:tag] = template
      params
    end

    def initialize_search_parameters
      @search_key       = (params[:term] || '')
      @exact_match      = Search::Utils.exact_match?(@search_key)
      @es_search_term   = @exact_match ? Search::Utils.extract_term(@search_key, @exact_match) : @search_key
      @size             = params[:action].eql?("top_hits".freeze) ? Search::Utils::SUGGEST_TOP_HITS : Search::Utils::SUGGEST_CARDS_SIZE
      @current_page     = (params[:page].to_i.zero? ? Search::Utils::DEFAULT_PAGE : params[:page].to_i)
      @offset           = @size * (@current_page - 1)
      @result_json      = { :results => [], :current_page => 1 }
      @search_sort      = 'relevance'.freeze || cookies[:search_sort]
      @sort_direction   = 'desc'.freeze
      @suggest          = true if params['suggest'].eql?('true')
    end

    def trim_search_term
      (handle_rendering && return) if @es_search_term.blank?
      @es_search_term = @es_search_term[0..Search::SearchHelper::MAX_SEARCH_TERM_LENGTH - 1] if @es_search_term.length > Search::SearchHelper::MAX_SEARCH_TERM_LENGTH
    end

    def esv2_agent_models
      @esv2_model_and_assoc = {}
      @searchable_types = []
      @template_names = []
      @user_groups = current_user.agent_groups.pluck(:group_id)
      mod_hash = {}
      mod_hash['ticket'] = { searchable_types: 'tickets', model: 'Helpdesk::Ticket' } if privilege?(:manage_tickets)
      mod_hash['archiveticket'] = { type: 'archived_tickets', searchable_types: 'archive_tickets', model: Archival::ArchivalConstants::ARCHIVED_MAPPING_MODEL } if privilege?(:manage_tickets) && Account.current.ticket_archival?
      mod_hash['journeyrequest'] = { type: 'journey_requests', searchable_types: 'journey_requests', model: 'Journey' } if privilege?(:view_journey_requests)
      if current_account.features_included?(:itil_modules)
        mod_hash['problem'] = { searchable_types: 'problems', model: 'Itil::Problem' } if privilege?(:view_problems)
        mod_hash['change']  = { searchable_types: 'changes',  model: 'Itil::Change'  } if privilege?(:view_changes)
        mod_hash['release'] = { searchable_types: 'releases', model: 'Itil::Release' } if privilege?(:view_releases)
      end
      mod_hash['task'] = { searchable_types: 'tasks', model: 'Itil::ItTask' } if task_privilege?
      mod_hash['configitem'] = { type: 'inventory', searchable_types: 'assets', model: 'Cmdb::ConfigItem' } if current_account.features_included?(:cmdb) && privilege?(:view_ci) && !Account.current.itam_powered_from_device42?
      mod_hash['contract'] = { searchable_types: 'contracts',   model: 'Cmdb::Contract' } if current_account.features_included?(:contract) && privilege?(:view_contracts)
      mod_hash['article'] = article_search_hash if privilege?(:view_solutions)
      mod_hash['user'] = { type: 'requesters', searchable_types: 'contacts', model: 'User' } if privilege?(:view_contacts)
      mod_hash['department'] = { searchable_types: 'departments', model: 'Itil::Department' } if privilege?(:view_department)
      mod_hash['purchaseorder'] = { searchable_types: 'purchase_orders', model: 'Pom::PurchaseOrder' } if privilege?(:view_purchase_orders)
      mod_hash['workspace'] = { searchable_types: 'workspaces', model: WorkspaceService::Manager.get_service.entity.name } if WorkspaceStrategies::Helpers::GlobalSearch.fetch('is_rendering_allowed') && privilege?(:view_workspace)
      mod_hash['location'] = { searchable_types: 'locations', model: 'Cmdb::Location' } if WorkspaceStrategies::Helpers::GlobalSearch.fetch('is_rendering_allowed') && privilege?(:view_locations)
      if current_account.esm_doc_list_view?
        mod_hash['requesteddocument'] = { searchable_types: 'requested_documents', model: 'Catalog::RequestedDocument', permissible: true } if privilege?(:view_requested_document)
      end
      mod_hash.each do |key, value|
        @esv2_model_and_assoc[key] = { model: value[:model], associations: get_model_association(key), find_by: get_filter_col(key), permissible: value[:permissible] }
        @searchable_types << (value[:type] || value[:searchable_types])
        @template_names << Search::Utils.get_template_id(Search::SearchHelper.get_template_name(key, value), @exact_match)
      end
      return unless privilege?(:view_agents)
      @searchable_types << 'agents'
      @template_names << Search::Utils.get_template_id('agents_global_search'.freeze, @exact_match)
    end

    def get_model_association(model_name)
      return [] if @suggest
      model_assoc = {
        'ticket'         => [ { requester: :avatar }, :ticket_states, :ticket_status, :responder, :group, :ticket_body],
        'archiveticket'  => [ { requester: :avatar }, :responder, :group],
        'journeyrequest' => [],
        'problem'        => [ :problem_body, :group, :owner, :itil_module_status, :itil_module_state, { requester: :avatar } ],
        'change'         => [ :change_body, :group, :owner, :itil_module_status, :itil_module_state, { requester: :avatar } ],
        'release'        => [ :group, :owner, :itil_module_status, :itil_module_state, { requester: :avatar } ],
        'configitem'     => [ :agent, :ci_type, :location, :department, { user: :avatar } ],
        'contract'       => [ current_data: [ { requester: :avatar }, :approver ] ],
        'article'        => [ :user, :folder ],
        'user'           => [ :avatar ],
        'department'     => [ :head, :prime_user ],
        'purchaseorder'  => [:vendor],
        'workspace'      => [:workspace_strategy],
        'location'       => [:address],
        'requesteddocument' => [:document_template, :workspace, :direct_attachment, { requested_item: :ticket }, { user: :avatar }],
        'task'           => [ { user: :avatar }, :owner, :task_state, :group]
      }
      return model_assoc[model_name]
    end

    def get_filter_col(key)
      (key === 'archiveticket') ? :ticket_id : :id
    end

    def generate_result
      total_results = @searchable_types.zip(@total).to_h
      agent_index = @searchable_types.find_index("agents")
      if agent_index
        ActiveRecord::Associations::Preloader.new(records: Array(@search_results[agent_index]), associations: :agent).call
      end
      unless @suggest
        @search_results.zip(@searchable_types).each do |module_results, type|
          unless module_results.empty?
            @result_json[:results] << get_module_details(type)
            get_module_results(module_results, type, total_results[type], get_module_type(module_results.first))
          end
        end
        parse_results
      else
        @result_json[:results] << { :heading => true } #needed for distinguishing module and all results search in nav search
        @search_results.zip(@searchable_types).each do |module_results, type|
          get_module_results(module_results, type, total_results[type], get_module_type(module_results.first)) unless module_results.empty?
        end
      end
      unless @project_results.nil?
        current_account.fr_pm_enabled? ? process_fr_project_results : process_project_results
      end
      process_fr_project_issues_results unless @project_issues_results.nil?
      process_alert_results_suggest if @result && @result['alerts'].present?
      process_device42_results_suggest if @d42_result && (@d42_result['devices'].present? || @d42_result['resources'].present? || @d42_result['assets'].present? || @d42_result['softwarecomponents'].present? || @d42_result['businessservices'].present? || @d42_result['applicationgroups'].present? || @d42_result['applicationcomponents'].present?)
      @total_results = @search_results.flatten.size
      @result_json[:current_page] = @current_page
      @search_results = @search_results.flatten
    end

    def process_project_results
      unless @project_results['object'].empty?
        @result_json[:results] << get_module_details('projects') unless @suggest
        user_arr = []
        @project_results['object'].each do |proj|
          user_arr << proj["user_id"]
          user_arr << proj["owner_id"]
        end
        users = current_account.all_users.where(id: user_arr.compact.uniq)
        users = users.includes(:avatar) if @suggest
        user_hash = users.map { |u| [u.id,u] }.to_h
        @project_results['object'].each_with_index do |proj, ind|
          break if ind == @size
          project_json = (proj && !@suggest) ? append_user_details(send(:project_json, proj, proj["id"]), user_hash) : send(:project_json, proj, proj["id"])
          @result_json[:results] << project_json
        end
        @result_json[:results] << get_result_data("projects", @project_results['total_entries'], "project")
      end
    end

    def set_search_sort_cookie
      cookies[:search_sort] = @search_sort
    end

    def more_results_url
      "/search/all".freeze
    end

    def handled_type(type)
      (type == 'journey_request') ? type.pluralize : type
    end

    def get_module_details type
      module_type = (type == 'archived_tickets') ? 'tickets' : type
      { module_type: "#{module_type}", heading: (type == "contacts" || type == "departments") ? msp_content_change("search.#{type}") : CustomTranslate.by_strategy("search.#{handled_type(type)}") }
    end

    def get_url_prefix(type)
      case type
        when 'journey_requests'
          '/search/journeys/requests'
        else
          "/search/#{type}"
      end
    end

    def get_result_data type, total_entries, module_name
      type = 'config_items' if type.eql?('inventory') #need to be handled searchable_type value of config items is used to construct both heading and module url
      res = { module_url: get_url_prefix(type), total: total_entries, term: @search_key }
      @suggest ? res.merge({ :module_type => module_name, :result_type => "view_all" }) : res
    end

    def get_module_results module_results, type, total_entries, module_name
      module_results.each { |result| @result_json[:results] << send(%{#{result.class.model_name.singular}_json}, result) if result }
      @result_json[:results] << get_result_data(type, total_entries, module_name)
    end

    def search_projects limit
      begin
        params[:term] = @es_search_term
        params[:exact_match] = true if @exact_match
        if current_account.fr_pm_enabled? && !current_user.fr_pm_access.eql?('none')
          fetch_fr_projects(limit)
        elsif current_account.features_included?(:project) && privilege?(:view_projects)
          @project_results = ServiceHelpers::ServiceHandler.make_adhoc_call(search_projects_path, "GET", {account: current_account, user: current_user, shard: request.env['SHARD'].shard_name, max_matches: limit }, params_hash(params))
        end
      rescue
        @project_results ||= { 'object' => '' }
        Rails.logger.error "Projects Service Failure"
      end
    end

    def fetch_fr_projects(limit)
      begin
        params[:term] = @es_search_term
        params[:exact_match] = true if @exact_match
        @project_results = process_fr_results(:filter_projects, @current_page, limit, @es_search_term)
      rescue => e
        @project_results = set_fr_project_json
        Rails.logger.error "Freshrelease Projects Service Failure"
        Rails.logger.error "Freshrelease filter_projects api exception - #{e.message} - #{e.backtrace.first}"
      end
    end

    def search_project_issues(limit)
      begin
        return unless current_account.fr_pm_enabled? && !current_user.fr_pm_access.eql?('none')
        params[:term] = @es_search_term
        params[:exact_match] = true if @exact_match
        fetch_fr_project_issues(limit)
      rescue
        @project_issues_results ||= set_fr_project_json
        Rails.logger.error "Project Tasks Service Failure"
      end
    end

    def fetch_fr_project_issues(limit)
      begin
        params[:term] = @es_search_term
        params[:exact_match] = true if @exact_match
        @project_issues_results = process_fr_results(:suggest_all_issues, @current_page, limit, @es_search_term)
      rescue => e
        @project_issues_results = set_fr_project_json
        Rails.logger.error "FreshRelease Project Tasks Service Failure"
        Rails.logger.error "Freshrelease suggest_all_issues api exception - #{e.message} - #{e.backtrace.first}"
      end
    end

    def set_fr_project_json
      { 'body': '', 'meta': '', 'users': '', 'projects': '', 'issues': '', 'total_entries': 0}
    end

    def include_user_context?
      privilege?(:view_agents)
    end

    def article_search_hash
      {
        type: 'solutions',
        searchable_types: Account.current.er_article_fts? ? 'full_text_search_solutions' : 'solutions',
        model: 'Solution::Article'
      }
    end
end
