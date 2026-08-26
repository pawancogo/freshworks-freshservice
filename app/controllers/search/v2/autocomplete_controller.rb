# Agent side autocomplete search
#
class Search::V2::AutocompleteController < ApplicationController
  include ReadsToSlave
  include Search::V2::AbstractController
  include Search::V2::SearchHelper
  include Itil::BusinessObject::LegoUtil
  include Catalog::ItemApiMethods

  attr_accessor :search_results
  skip_before_action :check_privilege, only: [:all_users, :agents_and_requesters, :departments, :locations]
  before_action :check_anonymous_user, only: [:all_users, :agents_and_requesters, :departments, :users_and_groups]
  before_action :set_norender
  before_action :restrict_portal_requester_search, only: :all_users
  before_action :restrict_delegate_approvals_search, only: :agents_and_requesters
  before_action :check_new_gen_pm_feature, only: :pm_requesters
  before_action :validate_params, only: [:agents], if: proc { params[:privilege].present? }
  before_action :validate_user_and_agent_group_params, only: [:users_and_agent_groups]
  before_action :validate_workspace_params, only: [:workspaces]
  before_action :check_multi_entity_ui, :validate_entities_params, only: [:entities]
  before_action :add_portal_context, only: [:all_users],  if: proc { support_portal_request? }

  VALID_PRIVILEGES = ['view_itil_advanced_reports'].freeze

  def requesters
    begin
      @include_agents = true if params[:include_agents] == "true"
      if params[:qf].present? && params[:qf] == "id"
        self.search_results = req_sql
      else
        @search_requester = true
        @klasses        = ['User']
        @search_context = current_account.msp_ws_multi_select? ? WorkspaceStrategies::Helpers::Autocomplete.fetch('requester_context') : :requester_autocomplete
        if params.key?(:req_group_id)
          self.search_results = { results: process_requester_autocomplete_results(group_req_results).map { |x| x.search_data(is_native_mobile?, requesters_results_include_options) }.flatten}
        else
          return if Account.current.msp_account_with_client_acl? && resolved_belongs_to_workspace_id.blank?
          @include_workspaces = params[:include_workspaces] == "true"
          search(esv2_autocomplete_models) do |results|
            process_requester_autocomplete_results(results).each do |result|
              search_results[:results].push(*result.search_data(is_native_mobile?, requesters_results_include_options))
            end
          end
        end
      end
    rescue => e
      params[:q].gsub!(/\..*/,'')
      if params[:user_id].blank? # added for reporting manager to exclude self user
        self.search_results = {
          results: process_requester_autocomplete_results(results).map do |x|
            x.search_data(is_native_mobile?, requesters_results_include_options)
          end.flatten
        }
      else
        self.search_results = {
          results: process_requester_autocomplete_results(user_excluded_results).map do |x|
            x.search_data(is_native_mobile?, requesters_results_include_options)
          end.flatten
        }
      end
      NewRelic::Agent.notice_error(e, {:account => current_account.id} )
    ensure
      respond_with_kbase self.search_results
    end
  end
  alias_method :all_users, :requesters
  
  def agents_and_requesters
    @include_agents = true
    search_results = agents_and_requesters_data(@include_workspaces)
    respond_to do |format|
      format.json { render :json => search_results.to_json }
    end
  end

  def pm_requesters
    search_results = pm_requesters_sql.map do |user|
      { id: user.id, name: user.name, email: user.email, phone: user.phone, mobile: user.mobile, work_schedule_id: user.work_schedule_id }
    end
    respond_to do |format|
      format.json { render json: { requesters: search_results }.to_json }
    end
  end

  def itil_requesters
    begin
      @klasses        = ['User']
      @search_context = :requester_autocomplete
      search(esv2_autocomplete_models) do |results|
        results.each do |result|
          self.search_results[:results].push(*result.user_basic_info)
        end
      end
    rescue => e
      params[:q].gsub!(/\..*/,'')
      if params[:user_id].blank? #added for reporting manager to exclude self user
        self.search_results = { :results => results.map{|x| x.user_basic_info}.flatten} 
      else
        self.search_results = { :results => user_excluded_results.map{|x| x.user_basic_info}.flatten} 
      end
      NewRelic::Agent.notice_error(e, {:account => current_account.id} )
    ensure
      respond_with_kbase self.search_results
    end
  end

  def agents
    return agents_basic_info if params[:include_basic_info]

    if params[:q].blank? && is_native_mobile?
      self.search_results = agents_search_fallback
    else
      begin
        @klasses        = ['User']
        @search_context = :agent_autocomplete
        search(esv2_autocomplete_models) do |results|
          results.each do |result|
            self.search_results[:results].push(*[{
              :id => result.email, 
              :value => result.name, 
              :user_id => result.id }
            ]) if params[:privilege].nil? || result.privilege?(params[:privilege].to_sym)
          end
        end
      rescue => e
        self.search_results = agents_search_fallback
        NewRelic::Agent.notice_error(e, {:account => current_account.id} )
      end
    end
    respond_with_kbase self.search_results
  end

  def itil_agents
    begin
      @klasses        = ['User']
      @search_context = :agent_autocomplete
      search(esv2_autocomplete_models) do |results|
        process_results_for_itil_agents(results, 'search_service'.freeze)
      end
    rescue => e
      if @workspace_ids
        results = itil_agents_sql_v2_with_workspace
        process_results_for_itil_agents(results, 'fallback_search'.freeze)
      else
        self.search_results = itil_agents_sql_v2
      end
      NewRelic::Agent.notice_error(e, {:account => current_account.id} )
    ensure
      # agents[:results].push({:id => current_account.kbase_email, :value => ""}) if params[:q] =~ /(kb[ase]?.*)/
      respond_to do |format|
        format.json { render :json => self.search_results.to_json }
      end
    end
  end

  def entities
    # Ideally: hit search platform first (like workspaces autocomplete), then fallback to DB on error.
    # Search platform for entities is not ready yet; using DB only. When ready, call search(esv2_autocomplete_models)
    # with appropriate @klasses and @search_context, then render results with EntityBlueprint view: :autocomplete.
    begin
      # TODO: When search platform supports entities, uncomment and add search flow here:
      # @klasses = ['Entity::Entity']
      # @search_context = :full_text_search  # or appropriate context
      # search(esv2_autocomplete_models) do |results|
      #   search_results[:results] = Entity::EntityBlueprint.render_as_hash(results, view: :autocomplete)
      # end
      self.search_results = entities_sql
    rescue => e
      self.search_results = entities_sql
      NewRelic::Agent.notice_error(e, { account: current_account.id })
    ensure
      respond_to do |format|
        format.json { render json: search_results.to_json }
      end
    end
  end

  def workspaces
    # This method handles the search autocomplete functionality for workspaces.
    # It sets the search context and permissible workspaces based on the request parameters.
    # It performs the search using the Elasticsearch service and processes the results.
    # If an exception occurs during the search, it falls back to querying the database.
    # The method ensures that the search results are returned in JSON format.
    #
    # Request Parameters:
    # - q: The search query string.
    # - privilege: The privilege level required for the search(optional). If not provided it will search for all workspaces.
    begin
      @klasses        = ['Workspace']
      @search_context = :full_text_search
      @search_workspace = true
      search(esv2_autocomplete_models) do |results|
        results.each do |result|
          ws = result.workspace_basic_info.first
          next if ws[:id].to_i == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          next if ::Account.current.msp_client_acl? && !::WorkspaceStrategies::Helpers::User.fetch(:workspace_access, ::User.current, ws[:id]) # Filtering out workspaces that the user does not have access to
          ws[:portal] = PortalBlueprint.render_as_hash(result.portal, view: :workspace_search) if params&.dig(:include)&.split(',')&.include?('portal') && result.portal
          ws[:email_settings] = WorkspaceBlueprint.render_as_hash(result, view: :email_settings) if params&.dig(:include)&.split(',')&.include?('email_settings')
          search_results[:results].push(ws)
        end
      end
    rescue => e
      self.search_results = workspaces_sql(permissible_workspaces)
      NewRelic::Agent.notice_error(e, {account: current_account.id} )
    ensure
      respond_to do |format|
        format.json { render json: search_results.to_json }
      end
    end
  end

  def agents_data
    begin
      @klasses        = ['User']
      @search_context = :agent_autocomplete
      search_results = {results: []}
      search(esv2_autocomplete_models) do |results|
        results.each do |result|
          search_results[:results].push(*result.search_data)
        end
      end
    rescue => e
      if params[:q] != ""
        search_results = itil_agents_sql
      else
        search_results = {}
      end
      NewRelic::Agent.notice_error(e, {account: current_account.id} )
    ensure
      if search_results.present?
        search_results[:results].each do |u|
          u[:name] = u[:value]
        end
      end
      return search_results
    end
  end

  def project_users
    begin
      @klasses        = ['User']
      @search_context = :project_comment_agent_autocomplete
      search(esv2_autocomplete_models) do |results|
        results.each do |result|
          self.search_results[:results].push(*[{
            :id => result.email, 
            :value => result.name, 
            :user_id => result.id }
          ]) if result.privilege?(:view_projects)
        end
      end
    rescue => e
      self.search_results = agent_priv_sql
      NewRelic::Agent.notice_error(e, {:account => current_account.id} )
    ensure
      respond_with_kbase self.search_results
    end
  end

  def departments
    begin
      @model_name = :departments
      if params[:qf].present? && params[:qf] == "id"
        self.search_results = dept_sql
      else
        @search_departments = true
        @klasses        = ['Itil::Department']
        @search_context = current_account.msp_ws_multi_select? ? WorkspaceStrategies::Helpers::Autocomplete.fetch('department_context') : :departments_auto_complete
        return if Account.current.msp_account_with_client_acl? && resolved_workspace_id.blank?
        search(esv2_autocomplete_models) do |results|
          search_results[:results] = Itil::DepartmentBlueprint.render_as_hash(results, view: :autocomplete, include_workspace: local?)
        end
      end
    rescue => e
      self.search_results = dept_sql
      NewRelic::Agent.notice_error(e, {:account => current_account.id} )
    ensure
      respond_with_kbase self.search_results
    end
  end

  def locations
    @search_locations = true
    @klasses        = ['Cmdb::Location']
    @search_context = :full_text_search
    @model_name = :cmdb_locations
    begin
      return if Account.current.msp_account_with_client_acl? && resolved_workspace_id.blank?
      search(esv2_autocomplete_models) do |results|
        search_results[:results] = Cmdb::LocationBlueprint.render_as_hash(results, view: :autocomplete, include_workspace: local?)
      end
    rescue => e
      self.search_results = loc_sql
      NewRelic::Agent.notice_error(e, { account: current_account.id } )
    ensure
      respond_with_kbase search_results
    end
  end

  def tags
    params[:workspace_id] = Workspace.primary_workspace_display_id if params[:workspace_id].nil? && params[:taggable_type].eql?('Helpdesk::Ticket') && Workspace.single_workspace_mode
    if params[:q].blank?
      self.search_results = get_most_used_tags
    else
      begin
        @klasses        = ['Helpdesk::Tag']
        @search_context = :tag_autocomplete
        search(esv2_autocomplete_models) do |results|
          results.each do |result|
            self.search_results[:results].push(*[{
              value: result.name
            }])
          end
        end
      rescue => e
        self.search_results = get_most_used_tags
        NewRelic::Agent.notice_error(e, {:account => current_account.id} )
      end
    end
    respond_to do |format|
      format.json { render :json => self.search_results.to_json }
    end
  end

  def users_and_groups # used in workflow and cab meeting
    @include_agents = true
    response_data = agents_and_requesters_data(@include_workspaces)
    cab_details = current_account.cabs.where('name like ?', "%#{params[:q]}%").select(:id, :name).map { |c| { id: c.id, name: c.name, type: 'cab' } } if params[:q].present? && params[:include_cab]&.to_bool
    preload_assoc = [:workspace] if @include_workspaces
    workspace = (params[:belongs_to_workspace_id].blank? || (Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s == params[:belongs_to_workspace_id].to_s)) ? nil : Workspace.find_by(display_id: params[:belongs_to_workspace_id])
    requester_groups = WorkspaceStrategies::Scoper::Base.new(mod: :requester_groups, workspace: workspace).call.preload(preload_assoc).where('name like ?', "%#{params[:q]}%").map { |x| agent_or_request_groups_data(x, 'rg_list', @include_workspaces) } if params[:q].present? && params[:include_rg]&.to_bool
    agent_groups = WorkspaceStrategies::Scoper::Base.new(mod: :groups, workspace: workspace).call.where('name like ?', "%#{params[:q]}%").map { |x| agent_or_request_groups_data(x, 'ag_list') } if params[:q].present? && params[:include_ag]&.to_bool
    response_data.push( { text: I18n.t('js_translations.cab'), children: cab_details } ) if cab_details.present?
    response_data.push( { text: CustomTranslate.by_strategy('js_translations.requester_groups'), children: requester_groups.compact } ) if requester_groups.present?
    response_data.push( { text: I18n.t('js_translations.agent_groups'), children: agent_groups } ) if agent_groups.present?
    respond_to do |format|
      format.json { render json: response_data.to_json }
    end
  end

  def agents_and_agent_groups
    response_data = []
    response_data.push({ text: I18n.t("filter_options.responder_id"), children: agents_data[:results] }) if agents_data.present? && agents_data[:results].present?
    response_data.push(agent_group_data) if agent_group_data.present?
    respond_to do |format|
      format.json { render json: response_data.to_json }
    end
  end

  def agent_groups
    if params[:workspace_id]
      agent_groups = current_account.groups.select(:id, :name).where('`groups`.name LIKE ? and `groups`.workspace_id = ?', "%#{params[:q]}%", params[:workspace_id])
    else
      agent_groups = current_account.groups.select(:id, :name).where('`groups`.name LIKE ?', "%#{params[:q]}%")
    end
    response_data = { results: agent_groups.map { |c| { id: c.id, value: CGI.unescapeHTML(c.name) } } }
    respond_to do |format|
      format.json { render json: response_data.to_json }
    end
  end

  def cabs
    cabs = current_account.cabs.select(:id, :name).where('name LIKE ?', "%#{params[:q]}%")
    response_data = { results: cabs.map { |c| { id: c.id, value: c.name } } }
    respond_to do |format|
      format.json { render json: response_data.to_json }
    end
  end

  def custom_objects
    @lego_entity = load_bo(params[:bo_id])
    if @lego_entity
      @lego_search_response = params[:q].blank? ?
        fetch_paginated_lego_records(@lego_entity.id) :
        search_lego_records_by_cond(@lego_entity.id, {}, params[:q], @lego_entity)
    end
    respond_to do |format|
      format.json do
        render json: {
          results: transformed_lego_response
        }
      end
    end
  end

  def assets
    if params[:workspace_id]
      assets_data = current_account.config_items.where("cmdb_config_items.name LIKE ? and cmdb_config_items.workspace_id = ? and cmdb_config_items.deleted = 0 AND cmdb_config_items.disabled = 0", "#{params[:q]}%", params[:workspace_id])
    else
      assets_data = current_account.config_items.where("cmdb_config_items.name LIKE ? and cmdb_config_items.deleted = 0 AND cmdb_config_items.disabled = 0", "#{params[:q]}%")
    end
    response_data = { results: assets_data.map { |asset| {id: asset.id, value: asset.name } } }
    respond_to do |format|
      format.json { render json: response_data.to_json }
    end
  end

  def catalog_items
    args = {visibility: nil}
    args.merge!(WorkspaceStrategies::Helpers::ServiceCatalog.fetch('search_params', params[:workspace_id]))

    results = Catalog::Item.search_item(current_account, nil, params[:q], args, nil, 30, apply_translations?)
    Catalog::MultiLingual::ItemTranslation.load_translations_excluding_fields(items: results, user_language: I18n.locale) if apply_translations?

    search_results = {
      results: Catalog::ItemBlueprint.render_as_hash(results, view: :search_autocomplete, translate: apply_translations?)
    }

    respond_to do |format|
      format.json { render json: search_results.to_json }
    end
  end

  def catalog_item_categories
    applicable_to_workspace_id = construct_applicable_to_workspace_id(params[:workspace_id].presence || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, true)
    catalog_categories = current_account.catalog_categories.client_applicable(applicable_to_workspace_id).visible.distinct.where('LOWER(catalog_categories.name) LIKE ?', "%#{params[:q].downcase}%")
    params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID unless WorkspaceStrategies::Helpers::ServiceCatalog.fetch('access_to_workspace?')
    catalog_categories = catalog_categories.where(workspace_id: params[:workspace_id]) if params[:workspace_id].present?

    response_data = {
      results: catalog_categories.map { |catalog_category| {id: catalog_category.id, value: catalog_category.name} }
    }

    respond_to do |format|
      format.json { render json: response_data.to_json }
    end
  end

  def applications
    begin
      if params[:qf].present? && params[:qf] == "id"
        self.search_results = application_sql
      else
        @klasses        = ['softwareapplication']
        @search_context = :software_application
        search(HashWithIndifferentAccess.new(esv2_autocomplete_models)) do |results|
          results.each do |result|
            search_results[:results].push(*[{id: result.id, value: result.config_name.present? ? "#{result.name} - #{result.config_name}" : result.name, config_name: result.config_name, source_names: result.source_names, can_show_usage_column: result.user_usage_columns_fixed?}])
          end
        end
      end
    rescue
      self.search_results = application_sql
    ensure
      respond_with_kbase search_results
    end
  end

  def contracts
    begin
      if params[:qf].present? && params[:qf] == "id"
        self.search_results = contract_sql
      else
        @klasses = ['Cmdb::Contract']
        @search_context = 'full_text_search'
        @is_contract_search = true
        search(HashWithIndifferentAccess.new(esv2_autocomplete_models)) do |results|
          results.each do |result|
            search_results[:results].push(*[{id: result.id, value: result.name}])
          end
        end
      end
    rescue
      self.search_results = contract_sql
    ensure
      respond_with_kbase search_results
    end
  end

  def users_and_agent_groups
    @klasses = ['User']
    search_results = {}
    begin
      if params[:agent].present?
        @search_context = :agent_autocomplete
      elsif params[:requester].present?
        @search_context = :requester_autocomplete
      end

      if @search_context.present?
        search_results = { users: [] }
        search(esv2_autocomplete_models) do |results|
          results.each do |result|
            search_results[:users].push(*result.search_data)
          end
        end
      end
    rescue
      # fallback to DB when any exception occured while fetching data from SearchService.
      search_results[:users] = params[:agent].present? ? itil_agents_sql[:results] : results.map { |user| user.search_data }.flatten
    end
    search_results.merge!(agent_group_details) if params[:agent_group].present?
    respond_to do |format|
      format.json { render json: search_results }
    end
  end

  def journey_configs
    search_journey_entity(
      klass: 'Journey',
      search_context: :journey,
      search_key: 'journey',
      model: 'JourneyConfig',
      id_proc: ->(r) { r.journey_id },
      value_proc: ->(r) { r.name || r.title }
    )
  end

  def journey_requests
    search_journey_entity(
      klass: 'JourneyRequest',
      search_context: :journeyrequest,
      search_key: 'journeyrequest',
      model: 'Journey',
      id_proc: ->(r) { r.display_id },
      value_proc: ->(r) {
        name = r.title || r.name
        human_display_id = r.human_display_id if r.respond_to?(:human_display_id)
        human_display_id.present? ? "#{name} (#{human_display_id})" : name
      },
      initialize_results: true
    )
  end

  def journey_request_activities
    search_journey_entity(
      klass: 'JourneyRequestActivity',
      search_context: :journeyrequestactivity,
      search_key: 'journeyrequestactivity',
      model: 'JourneyRequestActivity',
      id_proc: ->(r) { r.activity_id },
      value_proc: ->(r) { r.name || r.title }
    )
  end

  private

  def mod
    @model_name
  end

  def validate_user_and_agent_group_params
    head :bad_request if params[:q].blank? || (params[:agent].blank? && params[:requester].blank? && params[:agent_group].blank?) || invalid_value?(:agent) ||
      invalid_value?(:requester) || invalid_value?(:agent_group)
  end

  def invalid_value?(param_key)
    params[param_key].present? && params[param_key].to_s != 'true'
  end

  def validate_params
    head :bad_request if VALID_PRIVILEGES.exclude?(params[:privilege])
  end

  def requesters_results_include_options
    { workspaces: @include_workspaces, license_type: params[:include_license_type].to_s.to_bool }
  end

  def agents_search_fallback
    params[:privilege].present? ? filter_agents_with_privilege(params[:privilege]) : agent_sql
  end

  def agents_basic_info
    respond_to do |format|
      format.json { render json: agents_data.to_json }
    end
  end

  def search_journey_entity(klass:, search_context:, search_key:, model:, id_proc:, value_proc:, initialize_results: false)
    # Handles search autocomplete functionality for journey-related entities.
    # Uses the existing spotlight search endpoint and falls back to empty results on error.
    begin
      self.search_results = { results: [] } if initialize_results && search_results.blank?
      @klasses = [klass]
      @search_context = search_context
      search({ search_key => { model: model, associations: [] } }) do |results|
        results.each do |result|
          search_results[:results].push({
            id: id_proc.call(result),
            value: value_proc.call(result)
          })
        end
      end
    rescue => e
      self.search_results = { results: [] }
      NewRelic::Agent.notice_error(e, { account: current_account.id })
    ensure
      respond_to do |format|
        format.json { render json: search_results.to_json }
      end
    end
  end

  def permissible_workspaces
    # Early return for MSP mode without privilege parameter
    return accessible_workspaces if Account.current.msp_account_with_client_acl? && params[:privilege].blank?
    # Early return if no privilege or no privileged workspaces
    return unless params[:privilege].present? && current_user.privileged_workspace_from_cache[params[:privilege].to_sym].present?
    current_user.privileged_workspace_from_cache[params[:privilege].to_sym]
  end

  def accessible_workspaces
    ::WorkspaceStrategies::Helpers::User.fetch(:all_accessible_workspaces, ::User.current)
  end

    def construct_es_params
      hash = {}
      user_exclude_id = add_user_exclude_id
      hash = { user_exclude_id: user_exclude_id } if user_exclude_id
      if @search_context == :requester_autocomplete
        # This flow handles standard requester autocomplete for ITSM mode alone
        hash = merge_requester_autocomplete_params(hash)
        # Adding this condition by default because the user with user_role: 2 is a guest user only related to Employee Journeys and does not need to be displayed elsewhere.
        hash[:freshquery] = "(-user_role: #{User::USER_TYPE_CODE[:guest_user]})"
        hash[:freshquery] << " AND portal_ids: #{params[:portal_id]} " if params[:portal_id].present?
        hash = users_freshquery_condition(hash)
      elsif @search_context == :software_application || @search_context == :departments_auto_complete
        if params[:workspace_id].present? && Workspace.local_workspace?(params[:workspace_id])
          hash[:freshquery].nil? ? hash[:freshquery] = "workspace_id:#{params[:workspace_id]}" : hash[:freshquery] << " and workspace_id:#{params[:workspace_id]}"
        end
        (@search_context == :departments_auto_complete) ? filter_active_workspaces(hash) : hash
      elsif @search_requester
        # This flow handles advanced requester search for MSP mode
        hash = merge_requester_autocomplete_params(hash)
        hash[:freshquery] = "(~name: '#{params[:q]}' OR ~belongs_to_workspace_names: '#{params[:q]}' OR ~emails: '#{params[:q]}' OR ~phone: '#{params[:q]}' OR ~mobile: '#{params[:q]}')"
        # Adding this condition by default because the user with user_role: 2 is a guest user only related to Employee Journeys and does not need to be displayed elsewhere.
        hash[:freshquery] << " and (-user_role: #{User::USER_TYPE_CODE[:guest_user]})"
        hash = users_freshquery_condition(hash)
      elsif @search_departments && @search_context == :full_text_search
        # This flow handles department search for only MSP mode
        # Searches across department names and workspace names with workspace-specific filtering
        hash[:freshquery] = "~name: '#{params[:q]}' OR ~workspace_name: '#{params[:q]}'"
        ws_ids = Account.current.msp_account_with_client_acl? ? resolved_workspace_id : params[:workspace_id]
        ws_ids_array = ws_ids.is_a?(Array) ? ws_ids : ws_ids.to_s.split(',').map(&:to_i)
        if ws_ids_array.present? && ws_ids_array.all? { |ws_id| Workspace.local_workspace?(ws_id) }
          hash[:freshquery].nil? ? hash[:freshquery] = "workspace_id:#{ws_ids_array.join(',')}" : hash[:freshquery] << " and workspace_id:#{ws_ids_array.join(',')}"
        end
        filter_active_workspaces(hash)
      elsif @search_locations
        accessible_workspaces = Account.current.msp_account_with_client_acl? ? resolved_workspace_id : permissible_workspaces
        hash[:freshquery] = current_account.msp_ws_multi_select? ? "~name: '#{params[:q]}' OR ~workspace_name: '#{params[:q]}'" : "~name: '#{params[:q]}'"
        if accessible_workspaces.present?
          hash[:freshquery] += " and workspace_id: #{accessible_workspaces.join(',')}"
        elsif params[:workspace_id].present?
          ws_ids_array = params[:workspace_id].to_s.split(',').map(&:to_i)
          hash[:freshquery] += " and workspace_id:#{ws_ids_array.join(',')}" if ws_ids_array.all? { |ws_id| Workspace.local_workspace?(ws_id) }
        end
        filter_active_workspaces(hash)
      elsif @search_workspace
        accessible_workspaces = permissible_workspaces
        fq = Search::Fql.new('~name', "'#{params[:q]}'")
        fq.f_and(Search::Fql.new('display_id', accessible_workspaces.join(','))) if accessible_workspaces.present?
        if params[:state].present?
          fq.f_and(Search::Fql.new('status', params[:state]))
        else
          fq.f_and(Search::Fql.new('-status', ::Workspace::ARCHIVED_STATE))
        end
        fq = Search::Fql.create_from_query(fq)
        hash[:freshquery] = fq.to_s
      elsif @is_contract_search
        hash[:freshquery] = "~name: '#{params[:q]}'"
        hash[:freshquery] += " AND contract_type: #{params[:contract_type]}" if contract_type_condition
        if params[:workspace_id].present? && Workspace.local_workspace?(params[:workspace_id])
          hash[:freshquery].nil? ? hash[:freshquery] = "workspace_id:#{params[:workspace_id]}" : hash[:freshquery] << " and workspace_id:#{params[:workspace_id]}"
        end
      elsif  @is_msp_approval_delegation
        # Filter by department for MSP mode (both :msp_plugin and :multi_account_msp)
        hash = { department_names:  current_user.departments.pluck(:name).join("\",\"").downcase}
      elsif @search_context == :agent_autocomplete && params[:group_id].present? || (params[:workspace_id].present? && Workspace.local_workspace?(params[:workspace_id]))
        hash = { freshquery: "agent_group_ids: #{params[:group_id]}"} if params[:group_id].present?
        hash[:freshquery].nil? ? hash[:freshquery] = "workspace_ids:#{params[:workspace_id]}" : hash[:freshquery] << " and workspace_ids:#{params[:workspace_id]}"
      elsif @search_context == :tag_autocomplete && tags_search_condition
        workspace_ids = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, params[:workspace_id]]
        hash = { freshquery: "workspace_ids: #{workspace_ids.join(',')}"}
      elsif journey_search_context?
        # Journey search contexts - handled by spotlight search
        field_name = journey_search_field_mapping[@search_context]
        fq = Search::Fql.new(field_name, "'#{params[:q]}'")
        if params[:q].present?
          hash[:freshquery] = fq.to_s
          hash[:freshquery] << " AND #{Workspace::PermissibleQuery::JourneyRequestsGlobalSearch.build(current_user).to_s} AND is_deleted:false" if @search_context == :journeyrequest
        end
        Rails.logger.info "hash wuth fql :: #{hash.inspect}"
      end
      super.merge(hash)
    end

    def tags_search_condition
      current_account.itsm? && params[:workspace_id] && !(params[:taggable_type].eql?('Helpdesk::Ticket') && params[:workspace_id].to_i.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
    end

    def contract_type_condition
      params[:contract_type].present? && params[:contract_type].to_i > 0
    end

    def journey_search_context?
      journey_search_field_mapping.key?(@search_context)
    end

    def journey_search_field_mapping
      {
        journeyrequest: '~title',
        journey: '~name',
        journeyrequestactivity: '~title'
      }.freeze
    end

    def merge_requester_autocomplete_params(hash)
      hash.merge!(department_names: Itil::Department.find(params[:dept_id]).name) if params[:dept_id].present?
      hash.merge!(helpdesk_agent: params[:helpdesk_agent].to_bool) if params[:helpdesk_agent].present?
      hash
    end

    def users_freshquery_condition(hash)
      # If all_users including deactivated users are to be returned in
      # requester_autocomplete template, params[:all_users] is passed.
      all_users = params[:all_users].present? ? params[:all_users].to_bool : false
      hash[:freshquery] << "AND deleted:false" unless all_users
      # to exclude system user for workspace scenarios.
      if params[:exclude_system_user]&.to_bool
        hash[:freshquery].nil? ? hash[:freshquery] = "(user_role: null OR -user_role: 1)" : hash[:freshquery] << " AND (user_role: null OR -user_role: 1)"
      end
      if params[:workspace_id].present? && Workspace.local_workspace?(params[:workspace_id])
        workspace_ids = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, params[:workspace_id]].join(',')
        hash[:freshquery].nil? ? hash[:freshquery] = "workspace_ids:#{workspace_ids}" : hash[:freshquery] << " and workspace_ids:#{workspace_ids}"
      end
      ws_ids_param = Account.current.msp_account_with_client_acl? ? resolved_belongs_to_workspace_id.join(',') : params[:belongs_to_workspace_id].presence
      hash[:freshquery].nil? ? hash[:freshquery] = populate_workspace_criteria(ws_ids_param, @include_agents) : hash[:freshquery] << " and #{populate_workspace_criteria(ws_ids_param, @include_agents)}" if ws_ids_param.present?
      filter_active_workspaces(hash, true)
    end

    def add_user_exclude_id
      # Returning  the excluded user id for the below two conditions. If requried, it can be modified to switch statement.
      return current_user.id if (@search_context == :project_comment_agent_autocomplete)
      #gsub "6,7,8" => "6\",\"7\",\"8"
      return params[:user_id].gsub(",", %(",")) if (@search_context.in?([:requester_autocomplete,:agent_autocomplete]) && params[:user_id].present?)
    end

    def handle_rendering
      respond_to do |format|
        format.any(:nmobile, :json) { render :json => self.search_results.to_json }
      end
    end

    def initialize_search_parameters
      super
      @fallback = true
      @include_workspaces = params[:include_workspaces] == 'true'
      self.search_results = { results: [] }
    end

    # ESType - [model, associations] mapping
    # Needed for loading records from DB
    #
    def esv2_autocomplete_models
      @@esv2_agent_autocomplete ||= {
        'softwareapplication': { model: 'Cmdb::Application', associations: [] },
        'contract': { model: 'Cmdb::Contract', associations: [] },
        'user'    => { model: 'User', associations: [:user_emails, :avatar, :agent] },
        'tag'     => { model: 'Helpdesk::Tag', associations: [] },
        'department' => { model:'Itil::Department', associations: [:workspace] },
        'workspace' => { model: 'Workspace', associations: [] },
        'location' => { model: 'Cmdb::Location', associations: [:workspace] }
      }
    end

    def set_norender
      @no_render = true
      self.search_results = { :results => [] }
    end

    def get_most_used_tags
      { :results => tag_results.map { |tag| { :value => tag.name } } }
    end

    def itil_agents_response(result)
      res = result.search_data
      res.each do |user|
        user[:agent_id] = result.agent&.id
      end
      res
    end

    def agent_group_data
      agent_grps = current_account.groups_from_cache.select { |group| agent_grp_filter_cond(group) }.map { |x| { id: x.id, name: CGI.unescapeHTML(x.name), type: 'ag_list' } } if params[:q].present?
      response_data = { text: I18n.t('itil.requester_groups.agent_group'), children: agent_grps } if agent_grps.present?
      response_data
    end

    def agent_grp_filter_cond(group)
      return group.name.downcase.include?(params[:q].downcase) if params[:workspace_id].blank?
      group.workspace_id.eql?(params[:workspace_id].to_i) && group.name.downcase.include?(params[:q].downcase)
    end

    def restrict_portal_requester_search
      render json: { access_denied: true }, status: :forbidden and return if current_user.customer? && (!current_account.portal_config?(:portal_requester_search) || msp_enabled?)
    end

    def restrict_delegate_approvals_search
      render json: { access_denied: true }, status: 403 and return if current_user.customer? && !current_account.features_included?(:delegate_approvals)
    end

    def check_new_gen_pm_feature
      access_denied and return unless current_account.new_gen_pm_enabled?
    end

    def transformed_lego_response
      return [] unless @lego_search_response.is_a?(LegoRecords)
      id_field_name = fetch_entity_id_field(@lego_entity).to_sym
      @lego_search_response.data.each_with_object([]) do |record, choice_list|
        choice_list.push(
          {
            id: record.data[:bo_display_id],
            value: record.data[id_field_name],
            record_id: record.id
          }
        )
      end
    end

  def process_results_for_itil_agents(results, type)
    results.each do |result|
      next if @workspace_ids && (result.workspace_ids & @workspace_ids).empty?
      (type == 'search_service') ? search_results[:results].push(*itil_agents_response(result)) : search_results[:results].push({ details: result.name_details, id: result.id, value: result.name, email: result.email, agent_id: result.agent&.id })
    end
  end

  def process_requester_autocomplete_results(results)
    return results unless params[:exclude_business_agents].to_s.to_bool

    results.select { |res| !res.agent || res.agent.license_type != 'business_agent' }
  end

  def apply_translations?
    current_account.aurora_search_enabled? && params[:aurora_search]
  end

  # validate workspace params
  # check if q is present
  # if q is blank, return bad request
  # check if status is present and valid
  #
  # @return [void]
  #
  def validate_workspace_params
    return head :bad_request if params[:q].blank?
    return if params[:state].blank?
    status_key = params[:state].to_sym
    return head :bad_request unless Workspace::WORKSPACE_STATE.key?(status_key)
    params[:state] = Workspace::WORKSPACE_STATE[status_key]
  end

  def validate_entities_params
    return head :bad_request if params[:q].blank?
    return if params[:state].blank?
    status_key = params[:state].to_sym
    return head :bad_request unless Entity::Entity.statuses.key?(status_key)
    params[:state] = Entity::Entity.statuses[status_key]
  end

  def check_multi_entity_ui
    render_request_error(:require_feature, 403) unless current_account.multi_entity_ui?
  end

  def filter_active_workspaces(hash, user_filter = false)
    workspace_id = user_filter ? params[:belongs_to_workspace_id] : params[:workspace_id]
    WorkspaceStrategies::Helpers::Autocomplete.fetch('workspace_status', hash, user_filter, workspace_id)
  end

  def add_portal_context
    portal = current_portal
    params[:portal_id] = portal.id if current_account.multiple_portals_itsm_enabled? && params[:portal_id].blank? && portal.login_config.login_type_specific?
  end
end
