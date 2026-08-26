module Itil::Search::CatalogElasticSearchMethods
	def self.included(base)
    base.class_eval do
      extend ClassMethods
      base.send :include, InstanceMethods
    end
  end

  module InstanceMethods
    def indexed_catalog_attributes
      # Add applicable_to_workspace_ids to indexed attributes for MSP mode
      esv2_columns.concat(WorkspaceStrategies::Helpers::ServiceCatalog.fetch('indexed_catalog_columns'))
    end

    def esv2_columns
      [
        :workspace_id,
        :name,
        :description,
        :short_description,
        :category_id,
        :deleted,
        :visibility,
        :group_visibility,
        :agent_group_visibility,
        :package,
        :item_type
      ]
    end

    private

    def es_index_fields_changed?
      (model_changes.keys & esv2_columns).any?
    end
  end
  module ClassMethods
    def search_item(account, category, search_string, args = {}, page = 1, size = 20, aurora_search = false)
      begin
        raise "BlankSearchException".freeze if search_string.blank?
        raise "NoneApplicabilityException".freeze if args[:applicable_to_workspace_id].present? && args[:applicable_to_workspace_id].include?(-1)
        search_items_v2(account, category, search_string, args, page, size, aurora_search)
      rescue => e
        Rails.logger.error("[SEARCH_DB_FALLBACK] Error in search_item: #{e.message} and falling back to db search")
        search_items_from_db account, category, search_string, args, page, size
      end
    end

    def search_items_v2(account, category, search_string, args = {}, page = 1, size = 20, aurora_search = false)
      if account.aurora_search_enabled? && aurora_search
        page ||= 1
        page_offset = size * (page.to_i - 1)
        exact_match = SearchUtil.es_exact_match?(search_string)
        item_associations = args[:is_additional] ? [] : (args[:load] || [:category, :icon])
        search_params = {
          account_id: account.id,
          es_models:    { 'catalogitem' => { model: 'Catalog::Item', associations: item_associations } },
          current_page: page,
          offset:       page_offset,
          fallback: true
        }
        search_fql = build_catalog_item_fql(category, args)
        search_params[:es_params] = build_aurora_es_params(search_string, exact_match, page, size, search_fql)
        es_items = AuroraSearchService::QueryHandler.new(search_params).query_results
      else
        es_items = search_from_es_service(account, category, search_string, args, page, size)
      end
      es_items
    end

    def search_from_es_service(account, category, search_string, args, page, size)
      page_offset = size * ((page || 1).to_i - 1)
      exact_match = SearchUtil.es_exact_match?(search_string)
      item_associations = args[:is_additional] ? [] : (args[:load] || [:category, :icon])
      # Use portal_catalog_item_search for Requesters and service_catalog_search for agents
      context = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('search_context')
      Search::V2::QueryHandler.new({
        account_id:   account.id,
        context:      context,
        exact_match:  exact_match,
        es_models:    { 'catalogitem' => { model: 'Catalog::Item', associations: item_associations } },
        current_page: page,
        offset:       page_offset,
        types:        ['catalogitem'],
        fallback:     true,
        es_params:    build_legacy_es_params(search_string, exact_match, account, size, page_offset, category, args),
        locale:       nil
      }).query_results
    end

    def build_legacy_es_params(search_string, exact_match, account, size, page_offset, category, args)
      Hash.new.tap do |es_params|
        es_params[:search_term] = Search::Utils.extract_term search_string, exact_match
        es_params[:account_id] = account.id
        es_params[:size] = size
        es_params[:from] = page_offset
        build_default_es_params(es_params, args, category)
        unless User.current.agent?
          es_params[:catalog_group_access_global] = Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters]
          es_params[:catalog_group_access_restricted] = Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]
          es_params[:catalog_group_ids] = User.current.requester_group_ids
        else
          fql = Search::Fql::CatalogItemVisibility.new(account, User.current).build_fql if args[:visibility_filter].eql?(true) && (args[:force_visibility_for_admin] || !User.current.admin_tasks)
        end
        build_es_freshquery_params(es_params, args, fql)
      end
    end

    def build_default_es_params(es_params, args, category)
      es_params[:catalog_category_id] = category.id if category
      es_params[:catalog_visibility] = args[:visibility] if args[:visibility].present?
      es_params[:catalog_visibility] = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]  if args[:only_published]
      es_params[:catalog_item_type] = Catalog::ItemConstants::ITEM_TYPE[:loaner] if args[:item_type].is_a?(Array) && (args[:item_type].include? Catalog::ItemConstants::ITEM_TYPE[:permanent]) || args[:item_type] == Catalog::ItemConstants::ITEM_TYPE[:permanent]
      es_params[:catalog_item_type] = args[:item_type] if !Account.current.old_sandbox? && args[:item_type] == Catalog::ItemConstants::ITEM_TYPE[:document]
      es_params[:catalog_id] = args[:item_id].to_i if args[:item_id].present?
    end

    def build_es_freshquery_params(es_params, args, fql)
      if args[:non_bundle]
        nb_fql = Search::Fql.new('-package', true)
        if fql.present?
          fql.query = "(#{fql.query})"
          es_params[:freshquery] = fql.f_and(nb_fql).to_s
        else
          es_params[:freshquery] = nb_fql.to_s
        end
      else
        es_params[:freshquery] = fql.to_s if fql.present?
      end

      if args[:workspace_id].present?
        ws_query = Search::Fql.new('workspace_id', args[:workspace_id])
        es_params[:freshquery] = es_params[:freshquery].blank? ? ws_query.to_s :
          Search::Fql.create_from_query(es_params[:freshquery]).parenthesize.f_and(ws_query).to_s
      else
        es_params[:freshquery] = Search::Fql.with_non_arch_ws_cond(es_params[:freshquery])
      end
    end

    def build_aurora_es_params(search_string, exact_match, page, size, fql)
      {
        search_term: Search::Utils.extract_term(search_string, exact_match),
        page: page,
        size: size,
        freshquery: fql.to_s
      }
    end

    def build_catalog_item_fql(category, args)
      catalog_item_fql = build_catalog_category_fql(category, args)
      catalog_item_fql.f_and(build_applicable_to_workspace_id_fql(args[:applicable_to_workspace_id])) if args[:applicable_to_workspace_id].present?
      visibility_fql = build_user_privilege_fql(visibility_filter: args[:visibility_filter], force_visibility_for_admin: args[:force_visibility_for_admin])
      catalog_item_fql.f_and(visibility_fql.parenthesize) if visibility_fql.present?
      args[:workspace_id] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if WorkspaceStrategies::Helpers::ServiceCatalog.fetch('workspace_id_from_param?')
      catalog_item_fql.f_and(build_workspace_fql(args[:workspace_id]))
    end

    def build_catalog_category_fql(category, args)
      item_fql = Search::Fql.new('-deleted', true)
      item_fql.and('category_id', category.id) if category.present?
      add_additional_filters(item_fql, args)
      item_fql
    end

    def add_additional_filters(item_fql, args)
      item_fql.and('visibility', Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) if args[:only_published]
      item_fql.and('item_type', args[:item_type]) if args[:item_type].present?
      item_fql.and('-document_id', args[:item_id]) if args[:item_id].present?
      item_fql.and('-package', true) if args[:non_bundle]
    end

    def build_user_privilege_fql(visibility_filter: false, force_visibility_for_admin: false)
      return if User.current.blank?
      Search::Fql::CatalogItemVisibility.new(Account.current, User.current).build_user_fql(visibility_filter, force_visibility_for_admin)
    end

    def build_workspace_fql(workspace_id)
      workspace_ids = Workspace.fetch_accessible_workspace_ids(true)
      Search::Fql.new('workspace_id', workspace_id.presence || workspace_ids)
    end

    def build_applicable_to_workspace_id_fql(applicable_to_workspace_id)
      return if applicable_to_workspace_id.blank?
      Search::Fql.new('applicable_to_workspace_ids', applicable_to_workspace_id)
    end

    # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
    def search_items_from_db(account, category, search_string, args = {}, page = 1, size = 20)
      items = (category || account).catalog_items.active.visible
      items = items.accessible_to_client(args[:applicable_to_workspace_id]) if args[:applicable_to_workspace_id].present?

      # 🎯 ENHANCED: Apply user visibility with client applicability for both agents and requesters
      if User.current.agent?
        # For agents: Apply visibility only if visibility_filter is enabled or admin_tasks is false
        items = items.visible_to_user(User.current, nil, args[:force_visibility_for_admin]) if !User.current.admin_tasks || (args[:visibility_filter].present? && args[:visibility_filter])
      else
        # For requesters: Always apply visibility and client applicability
        items = items.visible_to_user(User.current, nil)
      end

      items = items.order(:name)
      items = items.includes(args[:load] || [:category, :icon]) unless args[:is_additional]
      items = items.where("catalog_items.item_type in (?)", args[:item_type]) if args[:item_type]
      items = items.where('catalog_items.package = 0 OR catalog_items.package IS NULL') if args[:non_bundle]
      items = items.where('catalog_items.create_child = 0 OR catalog_items.create_child IS NULL') if args[:non_create_child]
      items = items.where(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) if args[:only_published]
      items = items.where(visibility: args[:visibility]) if args[:visibility].present?
      items = items.where(workspace_id: args[:workspace_id]) if args[:workspace_id].present?

      if search_string
        items = items.where(["catalog_items.name like ? or catalog_items.description like ? or catalog_items.short_description like ?", "%#{search_string}%", "%#{search_string}%", "%#{search_string}%"])
        items = items.where("catalog_items.id <> #{args[:item_id].to_i}") if args[:item_id]
      end
      items.paginate(per_page: size, page: page).distinct
    end
    # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  end
end
