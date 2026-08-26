# encoding: utf-8
# frozen_string_literal: true

class Support::SearchV2::SpotlightController < SupportController
  include Support::SearchV2::SupportResultsRender
  include ActionView::Helpers::TextHelper
  include Search::V2::AbstractController
  include Itil::Permissions
  include Archival::ArchivalConstants
  include Catalog::ItemApiMethods

  before_action :send_freddy_feedback, only: [:solutions, :catalog_items]
  before_action :view_journey_requests?, only: [:journey_requests]

  MAX_PER_PAGE = 10
  FREDDY_FEEDBACK_PROPERTY = {
    catalog_items: 'search_item_on_portal',
    solutions: 'search_article_on_portal'
  }
  # Tickets scoped customer-side spotlight search
  #
  def tickets
    unless current_user
      require_user_login and return
    else
      @klasses        = ['Helpdesk::Ticket']
      @current_filter = :tickets
      @search_context = :portal_tickets_global_search
      search(esv2_portal_models)
    end
  end

  def archived_tickets
    require_user_login and return unless current_user
    @klasses        = ['ArchiveTicket']
    @current_filter = :archived_tickets
    @search_context = :portal_archive_tickets_global_search
    search(esv2_portal_models)
  end

  def changes
    # rubocop:disable Cop/CopDisableFinder Style/GuardClause
    (require_user_login and return unless current_account.portal_config?(:request_for_change) && current_user && current_user.user_allowed_req_groups?)
    @klasses = ['Itil::Change']
    @current_filter = :changes
    @search_context = :portal_changes_global_search
    search(esv2_portal_models)
  end

  # Solutions scoped customer-side spotlight search
  #
  def solutions
    unless allowed_in_portal?(:open_solutions)
      store_location
      require_user_login and return
    else
      @klasses        = ['Solution::Article']
      @current_filter = :solutions
      @search_context = (current_user &. agent? ? :solutions_global_search : :portal_solutions_global_search)
      search(esv2_portal_models)
    end
  end

  # Catalog Items scoped customer-side spotlight search
  #
  def catalog_items
    unless current_user && current_account.features_included?(:service_catalog)
      store_location
      require_user_login and return
    else
      @klasses        = ['Catalog::Item']
      @current_filter = :catalog_items
      @search_context = current_user.agent? ? :service_catalog_search : :portal_catalog_item_search
      if current_account.aurora_search_enabled? && params[:aurora_search]
        search_args = { only_published: true, visibility_filter: true }
        search_args[:applicable_to_workspace_id] = construct_applicable_to_workspace_id(current_user.tagged_workspace_id) if current_user&.tagged_workspace_id.present? && WorkspaceStrategies::Helpers::ServiceCatalog.fetch('workspace_id_from_param?')
        search_args[:force_visibility_for_admin] = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('force_visibility_for_admin_in_support?')
        # Check if changes required.
        @result_set = Catalog::Item.search_item(current_account, nil, @search_key, search_args, @current_page, @size, true)
        Catalog::MultiLingual::ItemTranslation.load_translations_excluding_fields(items: @result_set, user_language: I18n.locale)
        process_results
      else
        search(esv2_portal_models)
      end
    end
  end

  def journey_requests
    @search_context = :journeyrequest
    @current_filter = :journey_requests
    @klasses        = ['JourneyRequest']
    search(esv2_portal_models)
  end

  private
  def article_freshquery
    status_query = "status:#{Solution::Constants::STATUS_KEYS_BY_TOKEN[:published]}"
    lang_query = ( current_account.kbase_multilingual_enabled? && web_request? ) ? Solution::Language.freshquery(Solution::Language.current_language, true) : Solution::Language.freshquery
    freshquery_result = "#{status_query} AND #{lang_query}"
    if current_user&.agent?
      visibility_query = ::Solutions::SolutionArticleVisibilityQuery.new(current_user, :agent_groups).build
      freshquery_result += " AND #{visibility_query}" if visibility_query.present?
    end
    source_ids = params[:workspace_id].present? ? [params[:workspace_id]] : ::Workspace.fetch_accessible_workspace_ids(true)
    source_ids = ::WorkspaceStrategies::Helpers::Portal.fetch('restrict_workspace_ids_to_portal', source_ids)
    ws_query = Workspace.exclude_archived_workspace_query(source_ids)
    freshquery_result += " AND #{ws_query}"
    freshquery_result += " AND (portal_ids:0,#{current_portal.id})" if current_account.multiple_portals_itsm_enabled?
    WorkspaceStrategies::Helpers::Freshquery::Solution.fetch(:support_spotlight_ws_query, freshquery_result, params[:workspace_id])
  end

  # Constructing params for ES
  #
  # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity -- portal ES param assembly; split would obscure flow
  def construct_es_params
    super.tap do |es_params|
      es_params[:size] = @size
      es_params[:from] = @offset

      if (searchable_klasses.include?('Helpdesk::Ticket') || searchable_klasses.include?('ArchiveTicket')) && current_user
        es_params[:ticket_requester_id] = current_user.id
        es_params[:ticket_department_id] = current_user.departments.map(&:id) if privilege?(:department_head)
        es_params[:freshquery] = Search::SearchTicketFreshQuery.new.call
      end
      es_params[:freshquery] = get_change_es_query(current_user) if searchable_klasses.include?('Itil::Change') && current_user
      assign_catalog_search_params!(es_params) if searchable_klasses.include?('Catalog::Item')
      es_params[:freshquery] = Search::Fql.with_non_arch_ws_cond(
        es_params[:freshquery],
        restrict_to_portal: true
      )

      if searchable_klasses.include?('Solution::Article')
        es_params[:article_categories] = current_portal.accessible_portal_solution_categories.map(&:solution_category_id) if !main_portal? && !current_account.multiple_portals_itsm_enabled?
        if current_user.nil?
          es_params[:article_visibilities] = [Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]]
        elsif current_user.customer?
          es_params[:article_departments] = current_user.department_ids if current_user.departments.present?
          es_params[:article_requester_groups] = current_user.requester_group_ids if current_user.requester_group_ids.present?
          es_params[:article_visibilities] = visibility_opts(Solution::Constants::VISIBILITY_KEYS_BY_TOKEN)
        end
        es_params[:freshquery] = article_freshquery
      end
      assign_journey_request_spotlight_freshquery!(es_params) if searchable_klasses.include?('JourneyRequest') && current_user
    end
  end
  # rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  def assign_journey_request_spotlight_freshquery!(es_params)
    fquery = "~@all:'#{@es_search_term}' AND requester_id:#{current_user.id} AND is_deleted:false"
    fquery += " AND workspace_id:#{current_portal.workspace_display_ids.join(',')}" if journey_request_portal_workspace_freshquery_clause?
    es_params[:freshquery] = fquery
  end

  def journey_request_portal_workspace_freshquery_clause?
    current_account.esm_multiple_portals_itsm? &&
      current_portal.workspace_display_ids.present? &&
      !current_portal.all_workspaces_mapped?
  end

    def send_freddy_feedback
      ServiceBot::Freddy::Feedback.new(trace_id: params[:trace_id], property: FREDDY_FEEDBACK_PROPERTY[action], params: params).call
    end

    def assign_catalog_search_params!(es_params)
      es_params[:catalog_visibility] = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
      if current_user.agent?
        force_visibility_for_admin = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('force_visibility_for_admin_in_support?')
        es_params[:freshquery] = Search::Fql::CatalogItemVisibility.build(current_account, current_user) if force_visibility_for_admin || !current_user.admin_tasks
      else
        es_params[:catalog_group_access_global] = Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters]
        requester_group_ids = current_user.requester_group_ids
        es_params[:catalog_group_access_restricted] = Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]
        es_params[:catalog_group_ids] = requester_group_ids
      end
    end

    def searchable_types
      searchable_class = searchable_klasses.first.demodulize.downcase
      searchable_class = 'catalogitem' if searchable_class.eql?('item')
      [searchable_class]
    end

    def visibility_opts visiblity_class
      Array.new.tap do |visiblity|
        visiblity.push(visiblity_class[:anyone])
        if current_user
          visiblity.push(visiblity_class[:logged_users])
          visiblity.push(visiblity_class[:departments]) if current_user.departments.exists?
          visiblity.push(visiblity_class[:requester_groups]) if current_user.requester_group_mappings.present?
        end
      end
    end

    def esv2_klasses
      model_names = []
      model_names.push('Helpdesk::Ticket', 'Catalog::Item') if current_user
      model_names.push('Itil::Change') if rfc_enabled_user?
      model_names.push('Solution::Article') if allowed_in_portal?(:open_solutions)
    end

    def process_results
      process_translated_articles if current_account.kbase_multilingual_enabled? && @current_filter == :solutions
      return process_results_for_support_v2 if process_v2_results?
      @search_results = []
      @result_set.each do |item|
        next if item.nil?
        result = item_based_selection(item)
        next unless result
        result.merge!('source' => item) if !request.xhr?
        @search_results << result
      end
      super
    end

    def item_based_selection item
      case item.class.name
        when 'Solution::Article'
          solution_result(item)# if (item.solution_folder_meta.present? && item.solution_folder_meta.solution_category_meta.present?)
        when 'Helpdesk::Ticket'
          ticket_result(item)
        when Archival::ArchivalConstants::ARCHIVED_MAPPING_MODEL
          archived_ticket_result(item)
        when 'Catalog::Item'
          catalog_item_result(item)
        when 'Itil::Change'
          change_result(item)
      end
    end

    def handle_rendering
      respond_to do |format|
        format.html{
          # Hack having a temp pagination file to handle the pagination for search
          @pagination = render_to_string :partial => '/support/search/pagination',
              :object => @result_set

          @search = SearchDrop.new search_drop
          set_portal_page :search
          render 'support/search/show'
        }
        format.json{
          #_Note_:'need_count' is used by feedback widget
          #
          if (params[:need_count].to_bool.present? rescue false)
            render :json => {
                              :count => @result_set.total_entries,
                              :item => @search_results
                            }.to_json, :callback => params[:callback]
          elsif params[:web].eql?('true') #added web = true param to distinguish between web and mobile sources.
            render :json => @search_results.to_json, :callback => params[:callback]
          else
            render :json => @result_set.map(&:to_mob_json_search)
          end
        }
      end
    end

    def search_drop
      { :term => @search_key,
        :search_results => @search_results,
        :current_filter => @current_filter,
        :pagination => @pagination,
        :v2 => true }
    end

    ##################################
    ### Model based JSON responses ###
    ##################################

    def solution_result article
      if article.external?
        target = "_blank"
        article_path = article.url
      else
        article_path = support_solutions_article_path(article)
      end
      { 'title' => article.es_highlight('title').html_safe,
        'group' => h(article.folder.translated_name_for(language: article.language)),
        'desc' => article.es_highlight('desc_un_html').html_safe,
        'type' => "ARTICLE".freeze,
        'url' => article_path,
        'v2' => true,
        'target' => target
      }
    end

    def ticket_result ticket
      { 'title' => ticket.es_highlight('subject').html_safe,
        'group' => "Ticket",
        'desc' => ticket.es_highlight('description'),
        'type' => "TICKET".freeze,
        'url' => support_ticket_path(ticket),
        'id' => ticket.human_display_id,
        'v2' => true
       }
    end

    def archived_ticket_result(ticket)
      { 'title' => ticket.es_highlight('subject'),
        'group' => "Archived Ticket",
        'type' => "ARCHIVED_TICKET",
        'url' => support_ticket_path(ticket.display_id),
        'id' => ticket.human_display_id,
        'v2' => true
       }
    end

    def change_result(change)
      { 'title' => change.es_highlight('subject').html_safe,
        'group' => "Change",
        'desc' => truncate(change.es_highlight('description').html_safe, length: truncate_length),
        'type' => "CHANGE".freeze,
        'url' => support_change_path(change),
        'id' => change.human_display_id,
        'v2' => true
       }
    end

    def catalog_item_result item
      { 'title' => item.es_highlight('name').html_safe, 
        'group' => h(item.category_name), 
        'desc' => truncate(item.es_highlight('short_description').html_safe, :length => truncate_length),
        'type' => "CATALOGITEM", 
        'url' => support_catalog_item_path(id: item.display_id),
        'v2' => true
      }
    end

    def truncate_length
      request.xhr? ? 160 : 220
    end

    def require_user_login
      redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
    end

    # ESType - [model, associations] mapping
    # Needed for loading records from DB
    #
    def esv2_portal_models
      esv2_portal_spotlight = {}
      if current_user && @current_filter.eql?(:tickets)
        esv2_portal_spotlight['ticket'] = { model: 'Helpdesk::Ticket', associations: [ :group, :requester, :ticket_body, :ticket_status, :responder ] }
      elsif current_user && @current_filter.eql?(:archived_tickets)
        esv2_portal_spotlight['archiveticket'] = { model: Archival::ArchivalConstants::ARCHIVED_MAPPING_MODEL, associations: [ { requester: :avatar }, :responder, :group], find_by: :ticket_id }
      elsif @current_filter.eql?(:journey_requests)
        esv2_portal_spotlight['journeyrequest'] = { model: 'Journey', associations: [] }
      elsif current_user && @current_filter.eql?(:catalog_items)
        esv2_portal_spotlight['catalogitem'] = { model: 'Catalog::Item', associations: [ :category ] }
      elsif current_user && @current_filter.eql?(:changes)
        esv2_portal_spotlight['change'] = { model: 'Itil::Change', associations: [ :change_body ] }
      else
        esv2_portal_spotlight['article'] = { model: 'Solution::Article', associations: Solution::Article::ARTICLE_INCLUDES } if allowed_in_portal?(:open_solutions)
      end
      esv2_portal_spotlight
    end

    def rfc_enabled_user?
      current_account.portal_config?(:request_for_change) && current_user && current_user.user_allowed_req_groups?
    end

    def max_per_page
      current_account.support_v2_enabled? ? MAX_PER_PAGE : Search::Utils::MAX_PER_PAGE
    end

    def process_translated_articles
      result = Solution::Article.translated_articles_in_search_result_order(@result_set.map(&:id)).includes(Solution::Article::ARTICLE_INCLUDES)
      @result_set = Search::V2::PaginationWrapper.new(result, @result_set.options.merge(total_entries: @result_set.total_entries))
    end

    def process_v2_results?
      (!is_native_mobile? && current_account.support_v2_enabled?) || support_v2_mobile?
    end

    def support_v2_mobile?
      params[:mobile_v2].present?
    end

  def view_journey_requests?
    return if current_user && current_account.features_included?(:journeys)
    require_user_login
  end
end
