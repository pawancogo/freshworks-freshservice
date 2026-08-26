# frozen_string_literal: true

# Freddy ACL API Helper (Channel)
#
# Provides helper methods for the Freddy ACL channel endpoint used by the
# Virtual Agent / ML side to resolve visibility of solution articles and
# service items for a specific user. Used in request specs (type: :request).
#
# Controller:    +Channel::FreddyController#acl+
# API Base Path: +/api/channel/freddy+
#
# Endpoints covered:
#   POST /api/channel/freddy/acl - Resolve accessible articles / service items
#                                   for a given user, module ('solution_articles',
#                                   'service_items', 'hybrid', 'groups').
#
# The response schema for +module: 'hybrid'+ is:
#
#   {
#     "solution_articles": [{ "id" => Integer, "title" => String, "description" => String }, ...],
#     "service_items":     [{ "id" => Integer, "title" => String, "description" => String,
#                             "short_description" => String, "link" => String,
#                             "multiturn_supported" => Boolean, "fields" => [...] }, ...]
#   }
#
# Request payload keys:
#   * +user_id+              (Integer, required) - User to evaluate visibility against
#   * +module+               (String,  required) - 'solution_articles' | 'service_items' | 'hybrid' | 'groups'
#   * +ids+                  (Array,   optional) - V1 combined id filter (articles + items)
#   * +solution_article_ids+ (Array,   optional) - V2 article id filter
#   * +service_item_ids+     (Array,   optional) - V2 service item id filter
#
# Authentication: standard agent auth for +/api/channel/*+ (JWT not enforced in
# tests); callers must set +HTTP_COOKIE => generate_cookie(agent)+ or
# +Authorization => generate_authorization_header(agent)+ via +headers+.
#
# Usage:
#   include Integration::Channel::FreddyAclApiHelper
#
#   post_freddy_acl_hybrid(
#     user_id: agent.id,
#     solution_article_ids: [article.id],
#     service_item_ids:     [item.id],
#     headers:              channel_auth_headers
#   )
#   expect(response).to have_http_status(:ok)

module Integration
  module Channel
    module FreddyAclApiHelper
      include Integration::BaseApiHelper

      RESOURCE_PATH = '/api/channel/freddy/acl'

      # Call the Freddy ACL endpoint with an arbitrary payload.
      #
      # @param body [Hash] Request payload (see module docstring for keys)
      # @param headers [Hash] HTTP headers (must authenticate as an agent)
      # @return [Hash, nil] Parsed JSON response body
      def post_freddy_acl(body:, headers: {})
        post RESOURCE_PATH, params: body.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      # Convenience wrapper for +module: 'hybrid'+ that omits +nil+ keys
      # so callers can exercise both the V1 (+ids+) and V2
      # (+solution_article_ids+ / +service_item_ids+) forms without conditionals.
      #
      # @param user_id [Integer] User ID whose visibility is being checked
      # @param ids [Array<Integer>, nil] V1 combined ids filter
      # @param solution_article_ids [Array<Integer>, nil] V2 article ids filter
      # @param service_item_ids [Array<Integer>, nil] V2 service item ids filter
      # @param headers [Hash] HTTP headers (agent authentication)
      # @return [Hash, nil] Parsed JSON response body
      def post_freddy_acl_hybrid(user_id:, ids: nil, solution_article_ids: nil,
                                 service_item_ids: nil, headers: {})
        body = compact_params(
          user_id: user_id,
          ids: ids,
          solution_article_ids: solution_article_ids,
          service_item_ids: service_item_ids
        ).merge(module: 'hybrid')
        post_freddy_acl(body: body, headers: headers)
      end

      # Convenience wrapper for +module: 'solution_articles'+ that omits +nil+
      # keys so callers can exercise both the V1 (+ids+) and V2
      # (+solution_article_ids+) forms without conditionals.
      #
      # @param user_id [Integer, String, Array, nil] User id whose visibility is checked
      # @param ids [Array<Integer>, nil] V1 combined ids filter
      # @param solution_article_ids [Array<Integer>, nil] V2 article ids filter
      # @param headers [Hash] HTTP headers (agent authentication)
      # @return [Hash, nil] Parsed JSON response body
      def post_freddy_acl_solution_articles(user_id: nil, ids: nil, solution_article_ids: nil, headers: {})
        body = compact_params(
          user_id: user_id,
          ids: ids,
          solution_article_ids: solution_article_ids
        ).merge(module: 'solution_articles')
        post_freddy_acl(body: body, headers: headers)
      end

      # Convenience wrapper for +module: 'service_items'+ that omits +nil+
      # keys so callers can exercise both the V1 (+ids+) and V2
      # (+service_item_ids+) forms without conditionals.
      #
      # @param user_id [Integer, String, Array, nil] User id whose visibility is checked
      # @param ids [Array<Integer>, nil] V1 combined ids filter
      # @param service_item_ids [Array<Integer>, nil] V2 service item ids filter
      # @param headers [Hash] HTTP headers (agent authentication)
      # @return [Hash, nil] Parsed JSON response body
      def post_freddy_acl_service_items(user_id: nil, ids: nil, service_item_ids: nil, headers: {})
        body = compact_params(
          user_id: user_id,
          ids: ids,
          service_item_ids: service_item_ids
        ).merge(module: 'service_items')
        post_freddy_acl(body: body, headers: headers)
      end

      # Raw wrapper that forwards the given payload verbatim (no +module+
      # defaulting, no nil compaction). Use this in negative-path tests where
      # the validator contract (missing/invalid +module+ or +user_id+) is the
      # subject under test.
      #
      # @param payload [Hash] Full request payload
      # @param headers [Hash] HTTP headers (agent authentication)
      # @return [Hash, nil] Parsed JSON response body
      def post_freddy_acl_raw(payload:, headers: {})
        post_freddy_acl(body: payload, headers: headers)
      end
    end
  end
end
