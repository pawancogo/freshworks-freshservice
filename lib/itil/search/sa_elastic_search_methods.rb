# frozen_string_literal: true

module Itil
  module Search
    module SaElasticSearchMethods
      def search(args, current_portal = Portal.current, user = User.current, account = Account.current)
        begin
          args[:knowledge_cue_articles].eql?(true) ? search_knowledge_cue_articles(args, current_portal, user, account) : search_in_service(args, current_portal, user, account)
        rescue Exception => e
          ::NewRelic::Agent.notice_error(e)
          # Return empty PaginationWrapper instead of plain Array to provide required pagination methods
          page = args[:page]&.to_i || 1
          per_page = args[:size]&.to_i || 10
          ::Search::V2::PaginationWrapper.new([], {
            page: page,
            per_page: per_page,
            from: (page - 1) * per_page,
            total_entries: 0
          })
        end
      end

      private

      def portal_solutions_article_search_context?(args)
        ::Account.current.esm_multiple_portals_itsm? && args[:context].to_s == 'portal_solutions_global_search'
      end

  def search_in_service(args, current_portal, user, account)
    @passed_user = user
    page = args[:page]
    per_page = args[:size]
    account_id = account.id

    params = build_base_search_params(args, per_page, account_id, page)
    visibility_hash, visiblity = configure_portal_and_workspace_params(params, current_portal, user)
    configure_user_permissions(user, params, args, visibility_hash, visiblity)

    params[:article_visibilities] = visiblity
    params[:freshquery] = freshquery(args)

    execute_search_query(params, account_id, args, page, per_page)
  end

  def build_base_search_params(args, per_page, account_id, page)
    {
          search_term: args[:search_term],
      account_id: account_id,
          request_id: ::UUIDTools::UUID.timestamp_create.hexdigest,
          size: per_page,
          offset: per_page * (page.to_i - 1),
          from: per_page * (page.to_i - 1),
          article_status: ::Solution::Constants::STATUS_KEYS_BY_TOKEN[:published]
        }
  end

  def configure_portal_and_workspace_params(params, current_portal, user)
    params[:article_categories] = current_portal.accessible_portal_solution_categories.map(&:solution_category_id) if !current_portal.main_portal && !::Account.current.multiple_portals_itsm_enabled?

    visibility_hash = ::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN
        visiblity = [visibility_hash[:anyone]]

        user_workspaces = user.workspaces&.all_workspaces&.map(&:display_id)
    if user_workspaces.present?
          merge_workspaces_params(params, user_workspaces)
          visiblity.push(visibility_hash[:workspaces])
    end

        [visibility_hash, visiblity]
  end

  def configure_user_permissions(user, params, args, visibility_hash, visiblity)
    return unless user

    if user.agent?
          mark_restricted_user(user, params)
        else
      configure_requester_permissions(user, params, args, visibility_hash, visiblity)
    end
  end

  def configure_requester_permissions(user, params, args, visibility_hash, visiblity)
        user_groups = user.requester_group_ids
        user_departments = user.department_ids

        merge_user_department_params(params, user_departments)
        merge_requester_group_id_params(args, params, user_groups) if user_groups.present?
        user_visibility_opts(visibility_hash, visiblity, user_groups, user_departments)
  end

  def execute_search_query(params, account_id, args, page, per_page)
    result = ::Search::V2::QueryHandler.new({
      account_id: account_id,
          context: args[:context],
          es_models: { 'article' => { model: 'Solution::Article', associations: ::Solution::Article::ARTICLE_INCLUDES } },
          current_page: page,
          offset: per_page * (page.to_i - 1),
          types: ['article'],
          es_params: params
        }).query_results

        Account.current.kbase_multilingual_enabled? ? process_translated_articles(result) : result
  end

  def freshquery(args)
    base_query = args[:freshquery].present? ? "#{args[:freshquery]} AND #{language_query}" : language_query
    base_query = group_restriction.present? ? "#{base_query} AND #{group_restriction}" : base_query
    return base_query unless portal_solutions_article_search_context?(args)

    Search::Fql.with_non_arch_ws_cond(base_query, restrict_to_portal: true)
  end

  def mark_restricted_user(user, params)
    return if user.can_view_all_solutions?
    params[:restricted_user] = true if user.agent_group_ids.present?
  end

  def language_query
    ::Solution::Language.freshquery(::Solution::Language.current_language, true)
  end

  def group_restriction
    @group_restriction ||= ::Solutions::SolutionArticleVisibilityQuery.new(@passed_user || ::User.current, :agent_groups).build
  end

  def solution_freshquery
    group_restriction.present? ? "#{language_query} AND #{group_restriction}" : language_query
  end

  def merge_user_department_params(params, user_departments)
    params[:article_departments] = user_departments if user_departments.present?
  end

  def merge_workspaces_params(params, workspaces)
    params[:group_folder_workspace_ids] = workspaces if workspaces.present?
  end

  def merge_requester_group_id_params(args, params, user_groups)
    args[:context].eql?('portal_solutions_global_search') ? params[:article_requester_groups] = user_groups : params[:article_group_ids] = user_groups
  end

  def user_visibility_opts(visibility_hash, visiblity, user_groups, user_departments)
        visiblity.push(visibility_hash[:logged_users])
        visiblity.push(visibility_hash[:departments]) if user_departments.present?
        visiblity.push(visibility_hash[:requester_groups]) if user_groups.present?
  end

  def process_translated_articles(result_articles)
    # Handle case where result_articles might be a plain Array instead of PaginationWrapper
    if result_articles.respond_to?(:options)
          original_options = result_articles.options
          original_total = result_articles.total_entries rescue result_articles.length
        else
          # Fallback for plain Arrays (shouldn't happen in normal operation)
          original_options = { page: 1, per_page: result_articles.length, from: 0 }
          original_total = result_articles.length
    end

    result = ::Solution::Article.translated_articles_in_search_result_order(result_articles.map(&:id)).includes(::Solution::Article::ARTICLE_INCLUDES)
        ::Search::V2::PaginationWrapper.new(result, original_options.merge(total_entries: original_total))
  end

  def search_knowledge_cue_articles(args, current_portal, user, account)
        search_payload = build_knowledge_cue_articles_search_payload(args, current_portal, user, account)
        search_response = ::SearchService::Client.new(account.id).query(search_payload, ::UUIDTools::UUID.timestamp_create.hexdigest, { search_type: ::Search::Utils::TEMPLATE_BY_CONTEXT[args[:context]], timeout: 10 }).records
        article_ids = search_response['results'].map { |rec| rec['id'] }
        where_clause = { id: article_ids }
        privilege = nil
    unless user.agent.all_solutions_permission(:publish_solution)
          user.agent.assigned_solutions_permission(:publish_solution) ? (where_clause[:user_id] = user.id) : (privilege = :publish_solution)
          where_clause[:folder_id] = ::Solution::Folder.all_managing_folders(account, privilege).ids
    end

        articles = ::Solution::Article.where(where_clause)

    # Wrap in PaginationWrapper to provide required pagination methods
    page = args[:page]&.to_i || 1
    per_page = args[:size]&.to_i || 10
        ::Search::V2::PaginationWrapper.new(articles, {
      page: page,
      per_page: per_page,
          from: (page - 1) * per_page,
          total_entries: articles.count
        })
  end

  def build_knowledge_cue_articles_search_payload(args, current_portal, user, account)
    @passed_user = user
    search_args = {
      search_term: args[:search_term],
      account_id: account.id,
      request_id: ::UUIDTools::UUID.timestamp_create.hexdigest,
      size: args[:size],
      page: args[:page]
    }
    search_args[:article_categories] = current_portal.accessible_portal_solution_categories.map(&:solution_category_id) if !current_portal.main_portal && !current_account.multiple_portals_itsm_enabled?
    mark_restricted_user(user, search_args)
    search_args[:freshquery] = if portal_solutions_article_search_context?(args)
                                 Search::Fql.with_non_arch_ws_cond(solution_freshquery, restrict_to_portal: true)
                               else
                                 solution_freshquery
    end
    ::SearchService::Utils.construct_payload(%w(article), ::Search::Utils::TEMPLATE_BY_CONTEXT[args[:context]], search_args)
  end
    end
  end
end
