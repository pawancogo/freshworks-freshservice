# frozen_string_literal: true
module Cmdb
  class SearchAssetAssociation
    def initialize(module_name, portal_type, request_params, preview_fields = nil, additional_params = {})
      @module_name = module_name
      @portal_type = portal_type
      @request_params = request_params
      @preview_fields = preview_fields
      @cmdb_request_type = additional_params.delete(:cmdb_request_type)
      @additional_params = additional_params
      @page = (@request_params['page'] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]).to_i
      @per_page = (@request_params['per_page'] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]).to_i
      @exact_match = Search::Utils.exact_match?(@request_params['search_term'])
      @search_term = Search::Utils.extract_term(@request_params['search_term'], @exact_match)
    end

    def search_assets_with_fields
      begin
        query_hash = construct_query_hash
        query_handler = Search::V2::QueryHandler.new(query_hash)
        labels = Cmdb::AssetAssociationUtil.new(@module_name, @portal_type, @preview_fields, @cmdb_request_type).fields_labels if @request_params[:include_meta]
        asset_list = (@search_term&.strip&.size < 2 || unassigned_departments_for_requester?) ? [] : Cmdb::AssetAssociationData.call(query_handler.query_results, @module_name, @portal_type, @preview_fields, @cmdb_request_type)
        result = { assets: asset_list }
        result[:meta] = { labels: labels, total_count: query_handler.total_entries } if @request_params[:include_meta]
        result
      rescue => e
        Rails.logger.error "Error while search cis from asset association portal - #{e.message} - #{e.backtrace.first}"
        NewRelic::Agent.notice_error(e, {custom_params: {description: 'Error while search cis from asset association portal'}})
        return nil
      end
    end

    private

    def construct_query_hash
      {
        account_id: Account.current.id,
        context: 'active_asset_search',
        exact_match: @exact_match,
        es_models: { 'configitem' => { model: 'Cmdb::ConfigItem' } },
        current_page: @page,
        offset: @per_page * (@page - 1),
        types: ['configitem'],
        es_params: construct_es_params
      }
    end

    def construct_es_params
      {
        search_term: @search_term,
        account_id: Account.current.id,
        request_id: UUIDTools::UUID.timestamp_create.hexdigest,
        size: @per_page,
        offset: @per_page * (@page - 1),
        sort_by: :display_id,
        sort_direction: :desc,
        from: @per_page * (@page - 1),
        freshquery: construct_freshquery,
        display_ids: @request_params[:display_ids_to_exclude]
      }.merge(@additional_params)
    end

    def construct_freshquery
      freshquery = (@portal_type == :agent_portal) ? agent_portal_freshquery : requester_portal_freshquery
      freshquery = freshquery.reject(&:blank?)
      freshquery.each_with_index do | query, i|
        freshquery[i] = "( #{query} )"
      end
      freshquery.join(' AND ')
    end

    def agent_portal_freshquery
      freshquery = []
      fq = Workspace::PermissibleQuery::AssetsGlobalSearch.build(User.current).to_s
      freshquery << fq if fq.present?
      freshquery << Config.agent_asset_association_filter_config&.dig(@module_name.to_sym)
    end

    def requester_portal_freshquery
      freshquery = []
      freshquery << Search::Utils.build_freshquery({"department_id":  User.current.department_ids }) if Account.current.msp_enabled?
      freshquery << Config.send("#{@module_name.to_s}_asset_fields_config")&.dig(:filter)
    end

    def unassigned_departments_for_requester?
      (@portal_type == :requester_portal && Account.current.msp_enabled? && User.current.department_ids.empty?)
    end
  end
end
