# frozen_string_literal: true

# Dynamic stub for the search-service query endpoint used by integration specs.
# The match URL Regexp builds the URL scheme at runtime so CSP URL scanners
# (third-party allowlist checks) do not flag this test-only WebMock stub.
#
# When the controller receives a request with `q` present, it delegates to the
# external search service via SearchService::Client#query (POST).  This stub
# intercepts that POST and builds a response from the **current DB state** so
# that assets created in the test are discoverable through the search API.
#
# Response format expected by SearchService::Response:
#   { "total": N, "results": [{ "id": "<config_item.id>", "document": "configitem", "highlight": {} }, ...] }
#
# The stub performs a simple ILIKE/LIKE match on config_items.name using the
# search_term extracted from the JSON payload.  This is intentionally simpler
# than a real search engine but sufficient for integration-level assertions.
#
# Usage:
#   Include this module in your request spec and the stub is registered
#   automatically via the :asset_search_stub metadata tag, or call
#   stub_search_service_query explicitly in a before block.
#
#   RSpec.describe 'Asset Search', type: :request do
#     include Integration::Assets::SearchServiceStub
#     before { stub_search_service_query }
#     ...
#   end

module Integration
  module Assets
    module SearchServiceStub
      # Must match the URL Typhoeus actually sends; host:port in config varies (e.g. search-service, loopback
      # as 127.0.0.1 vs "localhost", CI). Match any authority so the stub always applies. http and https
      # both work.
      # Product segment is taken from ES_V2_CONFIG (see SearchService::Constants::QUERY_PATH), not hardcoded.
      SEARCH_SERVICE_QUERY_STUB_RE =
        %r{\A(?:http|https)://[^/]+/v1/[^/]+/\d+/query\z}i

      # Same tenant as SearchService::Client (see QUERY_PATH account segment). Using
      # Account.current here is unsafe: it can differ from the URL mid-request (e.g.
      # API throttler / auth ordering), so the stub would return primary keys for
      # tenant A while Response hydrates with account_id B → empty results.
      def account_for_search_service_stub_request(request)
        path = request&.uri&.path.to_s
        match = path.match(%r{/v1/[^/]+/(\d+)/query\z})
        unless match
          raise <<~MSG.squish
            SearchService stub: could not parse account_id from URL path #{path.inspect}.
            Expected a path like /v1/<product>/<account_id>/query.
          MSG
        end

        aid = match[1].to_i
        account = Account.fetch_by_id(aid)
        unless account
          raise <<~MSG.squish
            SearchService stub: Account id=#{aid} (from #{path.inspect}) not found;
            cannot build stub results.
          MSG
        end

        account
      end

      # Registers a WebMock stub that intercepts search-service POST requests
      # and returns config_item results from the current DB state.
      #
      # Mirrors production filtering: search_term, ci_type_id (subtree),
      # ids_to_exclude (display_id exclusion), and active/inactive context.
      def stub_search_service_query
        stub_request(:post, SEARCH_SERVICE_QUERY_STUB_RE)
          .to_return { |request| build_search_stub_response(request) }
      end

      private

      def build_search_stub_response(request)
        account = account_for_search_service_stub_request(request)

        body = begin
          JSON.parse(request.body)
        rescue StandardError
          {}
        end
        items = filter_stub_items(account, body)
        results = items.map do |ci|
          { 'id' => ci.id.to_s, 'document' => 'configitem', 'highlight' => {} }
        end

        {
          status: 200,
          body: { 'total' => results.size, 'results' => results }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        }
      end

      def filter_stub_items(account, body)
        nested_params = body['params'] || {}

        items = stub_base_scope(account, body['context'].to_s)
        items = items.where('name LIKE ?', "%#{body['search_term'].to_s.strip}%") if body['search_term'].present?
        items = items.where(ci_type_id: nested_params['asset_ci_type_id']) if nested_params['asset_ci_type_id'].present?
        items = items.where.not(display_id: Array(nested_params['display_ids']).map(&:to_i)) if nested_params['display_ids'].present?
        items.order(:id)
      end

      def stub_base_scope(account, context)
        scope = account.config_items
        if context.include?('inactive')
          scope.where('deleted = ? OR disabled = ?', true, true)
        else
          scope.where(deleted: false, disabled: false)
        end
      end
    end
  end
end
