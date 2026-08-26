# frozen_string_literal: true

# Multiturn Service Item API Helper (Channel)
#
# Provides helper methods for the service-bot channel endpoint used by the
# Virtual Agent "multiturn" flow to fetch a specific catalog service item
# scoped to the run-as-user's visibility. Used in request specs
# (type: :request).
#
# Controller:    +ServiceBot::Channel::ServiceCatalog::ItemsController#show+
# API Base Path: +/api/channel/service_catalog/items+
#
# Endpoints covered:
#   GET /api/channel/service_catalog/items/:id - Fetch a single service item
#                                                for the user whose email is
#                                                passed via the +run-as-user+
#                                                header, optionally rendered
#                                                via the +multiturn+ blueprint
#                                                view.
#
# Response schema (+view: :multiturn+ — when +feature=multiturn+):
#
#   {
#     "service_item" => {
#       "id"                   => Integer,
#       "name"                 => String,
#       "short_description"    => String,
#       "multiturn_supported"  => Boolean,
#       "fields"               => [<mandatory fields only>],
#       "link"                 => String (URL to /support/catalog/items/<display_id>)
#     }
#   }
#
# Response schema (+view: :public_api+ — when +feature+ is absent/other):
# the full public-API item payload (name, short_description, custom_fields,
# icon_url, visibility, etc.).
#
# Authentication: JWT issued for +iss: freshchannel+ (via
# +auth_token_for(iss: 'freshchannel')+) in the +Authorization+ header,
# plus a +run-as-user+ header set to the email of the user whose
# visibility the API should evaluate.
#
# Usage:
#   include Integration::Channel::MultiturnServiceItemApiHelper
#
#   show_multiturn_service_item(
#     id:          item.id,
#     run_as_user: agent.email,
#     feature:     'multiturn',
#     headers:     channel_auth_headers
#   )
#   expect(response).to have_http_status(:ok)

module Integration
  module Channel
    module MultiturnServiceItemApiHelper
      include Integration::BaseApiHelper

      RESOURCE_PATH = '/api/channel/service_catalog/items'

      # Fetch a specific catalog service item through the channel endpoint.
      #
      # @param id [Integer, String] Catalog item id (the DB id)
      # @param run_as_user [String, nil] Email for the +run-as-user+ header
      # @param feature [String, nil] Blueprint view selector. Pass
      #   +'multiturn'+ to exercise the multiturn view; omit/any other value
      #   falls back to the +public_api+ view.
      # @param headers [Hash] HTTP headers (must carry the freshchannel JWT
      #   in +Authorization+)
      # @return [Hash, nil] Parsed JSON response body
      def show_multiturn_service_item(id:, run_as_user: nil, feature: nil, headers: {})
        query_params = compact_params(feature: feature)
        request_headers = headers.dup
        request_headers['run-as-user'] = run_as_user if run_as_user
        get "#{RESOURCE_PATH}/#{id}", params: query_params, headers: request_headers
        parse_response_body
      end
    end
  end
end
