class Support::SearchV2::SuggestController < SupportController
  include Support::SearchV2::SupportResultsRender
  include ActionView::Helpers::TextHelper
  include Itil::Permissions
  include Search::V2::SearchHelper

  before_action :initialize_search_parameters, :esv2_portal_models
  before_action :set_native_mobile
  before_action :send_freddy_feedback

  FREDDY_FEEDBACK_PROPERTY = {
    catalog_items: 'search_item_on_portal',
    solutions: 'search_article_on_portal'
  }.with_indifferent_access
  # Unscoped customer-side spotlight search
  #
  def all
    unless current_user || allowed_in_portal?(:open_solutions)
      require_user_login and return
    else
      @current_filter = :all
      search_all
      process_results
      render_search
    end
  end

  private

  def search_all
    multi_query
    yield(@items) if block_given?
  end

  def multi_query
    begin
      request_id =  request.try(:uuid)
      paginate_params = { page: @current_page.to_i, from: @offset }
      if current_account.aurora_search_enabled? && params[:aurora_search]
        @items = Support::SearchV2::SearchCombinerService.new(
          spotlight: @esv2_portal_spotlight,
          template_names: @template_names,
          search_term: @es_search_term.to_s,
          es_payload: construct_payload,
          request_id: request_id,
          paginate_params: paginate_params
        ).fetch_results
      else
        # if any changes required here, make sure those changes are added in seach combiner servcie too
        @items, @total = SearchService::Client.new(@account_id).multi_query(
          construct_payload,
          request_id,
          { search_type: @template_names.join(', '), timeout: 30 }
        ).records_with_ar_multi(@esv2_portal_spotlight, @account_id, paginate_params, @template_names)
      end
    rescue Exception => e
      Rails.logger.error "Searchv2 exception - #{e.message} - #{e.backtrace.first}"
      NewRelic::Agent.notice_error(e)
      @items = Search::Utils.send(:wrap_paginate, [], @current_page, @offset, 0)
    end
    @items
  end

  def construct_payload
    {
      search_term: @es_search_term.to_s,
      query_contexts: get_contexts,
      limit: @size
    }.to_json
  end

  def get_contexts
    query_contexts = []
    Hash[@esv2_portal_spotlight.keys.zip(@template_names)].each do |document, template|
      query_contexts << { 'documents' => [ "#{document}" ], 'context' => "#{template}", 'params' => get_params(document), 'freshquery' => get_freshquery(document) }
    end
    query_contexts
  end

  def get_params(type)
    params = {}
    if (type.eql?('ticket') || type.eql?('archiveticket')) && current_user
      params[:ticket_requester_id] = current_user.id
      params[:ticket_department_id] = current_user.departments.map(&:id) if privilege?(:department_head)
    end
    if type.eql?('article')
      params[:article_categories] = current_portal.accessible_portal_solution_categories.map(&:solution_category_id) if !main_portal? && !current_account.multiple_portals_itsm_enabled?
      if current_user.nil?
        params[:article_visibilities] = [Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]]
      elsif current_user.customer?
        params[:article_departments] = current_user.department_ids if current_user.departments.present?
        params[:article_requester_groups] = current_user.requester_group_ids if current_user.requester_group_ids.present?
        params[:article_visibilities] = visibility_opts(Solution::Constants::VISIBILITY_KEYS_BY_TOKEN)
      end
    end
    assign_catalog_search_params!(params) if type.eql?('catalogitem')
    params
  end

  def get_freshquery(type)
    fquery = case type
             when 'article'
               article_freshquery
             when 'change'
               get_change_es_query(current_user) if current_user
             when 'ticket', 'archiveticket'
               Search::SearchTicketFreshQuery.new.call
             when 'catalogitem'
               Search::Fql::CatalogItemVisibility.build(current_account, current_user) if current_user.agent? && !current_user.admin_tasks
             when 'journeyrequest'
               journey_request_fql if current_user
    end
    if type.in?(%w(article, journeyrequest))
      fquery
    else
      Search::Fql.with_non_arch_ws_cond(fquery, restrict_to_portal: true)
    end
  end

  def article_freshquery
    fquery = "status:#{::Solution::Constants::STATUS_KEYS_BY_TOKEN[:published]} AND #{::Solution::Language.freshquery(::Solution::Language.current_language, true)}"
    if current_user&.agent?
      visibility_query = ::Solutions::SolutionArticleVisibilityQuery.new(current_user, :agent_groups).build
      fquery = "#{fquery} AND #{visibility_query}" if visibility_query.present?
    end
    fquery = "#{fquery} AND (portal_ids:0 OR portal_ids:#{current_portal.id})" if ::Account.current.multiple_portals_itsm_enabled?
    WorkspaceStrategies::Helpers::Freshquery::Solution.fetch(:support_suggest_ws_query, fquery)
  end

  def assign_catalog_search_params!(params)
    params[:catalog_visibility] = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
    return if @current_user.agent?
    params[:catalog_group_access_global] = Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters]
    requester_group_ids = current_user.requester_group_ids
    params[:catalog_group_access_restricted] = Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]
    params[:catalog_group_ids] = requester_group_ids
  end

  def initialize_search_parameters
    @search_key       = (params[:term] || '')
    @exact_match      = Search::Utils.exact_match?(@search_key)
    @es_search_term   = Search::Utils.extract_term(@search_key, @exact_match)
    @account_id       = current_account.id
    @size = size
    @current_page     = (params[:page].to_i.zero? ? Search::Utils::DEFAULT_PAGE : params[:page].to_i)
    @offset           = @size * (@current_page - 1)
    @result_json      = { :results => [], :current_page => 1 }
    @search_sort      = 'relevance' || cookies[:search_sort]
    @sort_direction   = 'desc'
    (search_contexts ||= []) << ( current_user &. agent? ? 'solutions_global_search' : 'portal_solutions_global_search' )
    if current_user
      search_contexts.push('portal_tickets_global_search')
      search_contexts.push('portal_archive_tickets_global_search') if Account.current.ticket_archival?
      search_contexts.push('journeyrequest') if journey_feature?
      search_contexts.push('portal_changes_global_search') if rfc_enabled_user?
      if service_catalog_feature? && items_from_es_service?
        current_user.agent? ? search_contexts.push('service_catalog_search') : search_contexts.push('portal_catalog_item_search')
      end
    end
    # To iterate and store all template Ids
    search_contexts.compact.each do |template|
      (@template_names ||= []) << Search::Utils.get_template_id(template, @exact_match)
    end
  end

  def size
    params[:per_page] || params[:max_matches] || (params[:action].eql?("top_hits") ? Search::Utils::SUGGEST_TOP_HITS : Search::Utils::SUGGEST_CARDS_SIZE)
  end

  def searchable_types
    @_searchable_types ||= begin
      return ['solutions'] unless current_user
      %w[solutions tickets].tap do |types|
        types.push('archived_tickets') if Account.current.ticket_archival?
        types.push('journey_requests') if journey_feature?
        types.push('changes') if rfc_enabled_user?
        types.push('service_catalog') if service_catalog_feature?
      end
    end
  end

  def render_search
    return render_results_for_support_v2 if current_account.support_v2_enabled?
    respond_to do |format|
      format.html{ 
        @search = SearchDrop.new search_drop
        set_portal_page :search
        render '/support/search/show'
      }
      format.json{ 
        callback = "/**/#{params[:callback]}" if params[:callback]
        if (params.has_key?(:need_count) && params[:need_count].to_s == "true")
          render :json => {:count => @items.total_entries,:item => @search_results}.to_json, :callback => callback
        else
          render :json => @search_results.to_json, :callback => callback
        end
      }
      format.nmobile do
        array = []
        @items.each { |item|
          array << item.to_mob_json_search
        }
        render :json => array
      end
    end
  end

  def require_user_login
    redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
  end

  def esv2_portal_models
    @esv2_portal_spotlight = {}
    @esv2_portal_spotlight['article'] = { model: 'Solution::Article', associations: [ :folder ] } if(allowed_in_portal?(:open_solutions))
    if current_user
      @esv2_portal_spotlight['ticket'] = { model: 'Helpdesk::Ticket', associations: [ :group, :requester, :ticket_body, :ticket_status, :responder] }
      @esv2_portal_spotlight['archiveticket'] = { model: Archival::ArchivalConstants::ARCHIVED_MAPPING_MODEL, associations: [ { requester: :avatar }, :responder, :group], find_by: :ticket_id } if Account.current.ticket_archival?
      @esv2_portal_spotlight['journeyrequest'] = { model: 'Journey', associations: [] } if journey_feature?
      @esv2_portal_spotlight['change'] = { model: 'Itil::Change', associations: [ :change_body ] } if rfc_enabled_user?
      @esv2_portal_spotlight['catalogitem'] = { model: 'Catalog::Item', associations: [ :category ] } if items_from_es_service?
    end
    @esv2_portal_spotlight
  end

  def visibility_opts(visiblity_class)
    Array.new.tap do |visiblity|
      visiblity.push(visiblity_class[:anyone])
      if current_user
        visiblity.push(visiblity_class[:logged_users])
        visiblity.push(visiblity_class[:departments]) if current_user.departments.exists?
        visiblity.push(visiblity_class[:requester_groups]) if current_user.requester_group_mappings.present?
      end
    end
  end

  def total_results
    @_total_results ||= searchable_types.zip(@total).to_h
  end

  def process_results
    process_translated_articles if current_account.kbase_multilingual_enabled?
    return process_all_results_for_support_v2 if current_account.support_v2_enabled?
    @search_results = []
    @items.zip(searchable_types).each do |module_results, type|
      next if module_results.empty?
      @search_results << (get_module_details type)
      module_results.each do |item|
        result = item_based_selection(item)
        result.merge!('source' => item) if !request.xhr?
        @search_results << result
      end
      @search_results << { 'module_url' => resource_url(type), 'total' => total_results[type], 'term' => @search_key}
    end
    @search_results
  end

  def resource_url (type)
    resource = type.eql?('service_catalog') ? 'catalog_items' : type
    "/support/search/#{resource}"
  end

  def get_module_details type
    module_type = (type == 'archived_tickets') ? 'tickets' : type
    { 'module_type' => module_type, 'heading' => t("search.#{type}") }
  end

  def item_based_selection item
    case item
      when Solution::Article
        solution_result(item)
      when Helpdesk::Ticket
        ticket_result(item)
      when Helpdesk::ArchivedDB::Ticket
        archived_ticket_result(item)
      when Catalog::Item
        catalog_item_result(item)
      when Itil::Change
        change_result(item)
    end
  end

  def solution_result article
    namespace =  "support"
    if article.external?
      target = "_blank"
      article_path = article.url
    else
      article_path = send("#{namespace}_solutions_article_path", article)
    end
    { 'title' => article.es_highlight('title').html_safe, 
      'group' => h(article.folder.translated_name_for(language: article.language)),
      'desc' => article.es_highlight('desc_un_html').html_safe,
      'type' => "ARTICLE",
      'url' => article_path,
      'v2' => true,
      'target' => target
     }
  end

  def ticket_result ticket
    { 'title' => ticket.es_highlight('subject').html_safe, 
      'group' => "Ticket", 
      'desc' => ticket.es_highlight('description'),
      'type' => "TICKET", 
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
      'type' => "CHANGE",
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

  def search_drop
    { :term => params[:term], 
      :search_results => @search_results,
      :current_filter => @current_filter,
      :v2 => true
     }
  end

  def service_catalog_feature?
   @_service_catalog_feature ||= current_account.features_included?(:service_catalog)
  end

  def items_from_es_service?
    service_catalog_feature? && !(current_account.aurora_search_enabled? && params[:aurora_search])
  end

  def journey_feature?
    current_account.features_included?(:journeys)
  end

  def rfc_enabled_user?
    current_account.portal_config?(:request_for_change) && current_user.user_allowed_req_groups?
  end

  def process_translated_articles
    solutions_index = searchable_types.index("solutions")
    return unless solutions_index
    @items[solutions_index] = Solution::Article.translated_articles_in_search_result_order(@items[solutions_index]&.map(&:id)).includes(Solution::Article::ARTICLE_INCLUDES).to_a
  end

  def send_freddy_feedback
    ServiceBot::Freddy::Feedback.new(trace_id: params[:trace_id], property: feedback_property, params: params).call
  end

  def feedback_property
    FREDDY_FEEDBACK_PROPERTY[params[:feedback_property]].presence || 'search_on_portal'
  end
end
