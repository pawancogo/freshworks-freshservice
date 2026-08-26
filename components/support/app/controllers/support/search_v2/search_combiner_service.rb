# frozen_string_literal: true
module Support
  module SearchV2
    class SearchCombinerService
      include ::Catalog::ItemApiMethods
      def initialize(args = {})
        @account_id = Account.current.id
        @es_payload = args[:es_payload]
        @request_id = args[:request_id]
        @template_names = args[:template_names]
        @spotlight = args[:spotlight]
        @paginate_params = args[:paginate_params]
        @search_term = args[:search_term]
        @current_user = User.current
      end

      def fetch_results
        make_parallel_request
        all_items << catalog_items_with_translations
      end

      private

      def make_parallel_request
        es_circuit = es_search_request.send(:circuit)
        aurora_circuit = aurora_search_request.circuit
        ParallelExecution.execute(
         es_circuit => es_search_request.typhoeus_request,
         aurora_circuit => aurora_search_request.typhoeus_request
        )
      end

      def es_search_request
        @es_search_request ||= SearchService::Client.new(@account_id).multi_query_request(@es_payload, @request_id,
                                    { search_type: @template_names.join(', '), timeout: 30 })
      end

      def aurora_search_request
        @aurora_search_request ||= AuroraSearchService::Client.new(account_id: @account_id).query_request(AuroraSearchService::Utils.construct_payload(aurora_params),
                                    { search_type: 'template_name', timeout: 10 }, 'service_catalog')
      end

      def aurora_params
        applicable_to_workspace_id = construct_applicable_to_workspace_id(@current_user.tagged_workspace_id) if WorkspaceStrategies::Helpers::ServiceCatalog.fetch('workspace_id_from_param?') && @current_user.present?
        {
          search_term: @search_term,
          page: 1,
          per_page: 10,
          freshquery: ::Catalog::Item.build_catalog_item_fql(nil, { only_published: true, visibility_filter: true, applicable_to_workspace_id: applicable_to_workspace_id }).to_s
        }
      end

      def all_items
        all_items, _total = es_search_request.response.records_with_ar_multi(@spotlight, @account_id, @paginate_params, @template_names)
        all_items
      end

      def catalog_items_with_translations
        catalog_items = aurora_search_request.response.records_with_ar({ 'catalogitem' => { model: 'Catalog::Item' } }, @account_id, @paginate_params)
        ::Catalog::MultiLingual::ItemTranslation.load_translations_excluding_fields(items: catalog_items, user_language: I18n.locale)
        catalog_items
      end
    end
  end
end
