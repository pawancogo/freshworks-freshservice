# frozen_string_literal: true

require_relative '../base_api_helper'

# Integration helpers for Solution Articles v2 and private bulk/approval APIs.
#
# @see components/solution/config/routes.rb
module Integration
  module Solutions
    module ArticlesApiHelper
      include Integration::BaseApiHelper

      V2_CATEGORIES = '/api/v2/solutions/categories'
      V2_FOLDERS    = '/api/v2/solutions/folders'
      V2_ARTICLES   = '/api/v2/solutions/articles'
      PRIVATE_ARTICLES = '/api/_/solutions/articles'

      # POST /api/v2/solutions/categories
      #
      # Root key must match +cname+ (+categories_v2+), not +category+
      # (see Solution::CategoriesCommonCases#wrap_cname).
      #
      # @return [Hash, nil] parsed JSON
      def create_solution_category_v2(name:, description: nil, headers: {}, **extra)
        body = { name: name, description: description }.compact.merge(extra)
        post V2_CATEGORIES, params: { categories_v2: body }.to_json, headers: headers
        parse_response_body
      end

      # POST /api/v2/solutions/folders
      #
      # Root key must match +cname+ (+folders_v2+), not +folder+.
      #
      # @return [Hash, nil] parsed JSON
      def create_solution_folder_v2(payload, headers: {})
        post V2_FOLDERS, params: { folders_v2: payload }.to_json, headers: headers
        parse_response_body
      end

      # POST /api/v2/solutions/articles
      #
      # @return [Hash, nil] parsed JSON
      def create_solution_article_v2(payload, headers: {})
        path = V2_ARTICLES
        path = "#{path}?folder_id=#{payload[:folder_id]}" if payload[:folder_id].present?
        post path, params: { articles_v2: payload }.to_json, headers: headers
        parse_response_body
      end

      # GET /api/v2/solutions/articles/:id
      #
      # @return [Hash, nil] parsed JSON
      def get_solution_article_v2(id, headers: {})
        get "#{V2_ARTICLES}/#{id}", headers: headers
        parse_response_body
      end

      # GET /api/v2/solutions/articles?folder_id=
      #
      # @return [Hash, nil] parsed JSON
      def list_solution_articles_in_folder_v2(folder_id:, headers: {})
        get V2_ARTICLES, params: { folder_id: folder_id }, headers: headers.except('Content-Type', 'CONTENT_TYPE')
        parse_response_body
      end

      # PUT /api/v2/solutions/articles/:id
      #
      # @return [Hash, nil] parsed JSON
      def update_solution_article_v2(id, payload, headers: {})
        put "#{V2_ARTICLES}/#{id}", params: { articles_v2: payload }.to_json, headers: headers
        parse_response_body
      end

      # DELETE /api/v2/solutions/articles/:id
      #
      # @param id [Integer] Article ID
      # @return [Hash, nil] parsed JSON (empty on 204)
      def delete_solution_article_v2(id, headers: {})
        delete "#{V2_ARTICLES}/#{id}", headers: headers
        parse_response_body
      end

      # GET /api/v2/solutions/articles?... (public v2 path; index without folder_id is denied)
      #
      # @param query [Hash] Optional filters (folder_id, category_id, status, page, per_page)
      # @return [Hash, nil] parsed JSON
      def list_solution_articles_v2(headers: {}, **query)
        get V2_ARTICLES,
            params: query.compact,
            headers: headers.except('Content-Type', 'CONTENT_TYPE')
        parse_response_body
      end

      # GET /api/_/solutions/articles?category_id=&status=&folder_id=&page=&per_page= …
      # Private index delegates to process_filter_view (routes no longer expose a separate
      # +/filter+ collection action — see Solution::ArticlesV2Controller#index when +private_api?+).
      #
      # @param query [Hash] Optional filters
      # @return [Hash, nil] parsed JSON
      def filter_solution_articles_private(headers: {}, **query)
        get PRIVATE_ARTICLES,
            params: query.compact,
            headers: headers.except('Content-Type', 'CONTENT_TYPE')
        parse_response_body
      end

      # PUT /api/v2/solutions/articles/:id/send_for_approval
      #
      # @return [Hash, nil] parsed JSON
      def send_solution_article_for_approval_v2(id, headers: {}, remarks: nil)
        body = remarks ? { articles_v2: { remarks: remarks } } : { articles_v2: {} }
        put "#{V2_ARTICLES}/#{id}/send_for_approval", params: body.to_json, headers: headers
        parse_response_body
      end

      # GET /api/_/solutions/articles (private index; supports filter=assigned_approvals)
      #
      # @return [Hash, nil] parsed JSON
      def list_solution_articles_private(folder_id: nil, filter: nil, headers: {})
        params = compact_params(folder_id: folder_id, filter: filter)
        get PRIVATE_ARTICLES, params: params, headers: headers.except('Content-Type', 'CONTENT_TYPE')
        parse_response_body
      end

      # PUT /api/_/solutions/articles/bulk_update_author
      #
      # Body is flat JSON (ids, user_id) — matches private API / automation; cname is
      # articles_v2, not article (see Solution::ArticlesTestHelperMethods#wrap_cname).
      #
      # @return [Hash, nil] parsed JSON
      def bulk_update_solution_article_author_private(ids:, user_id:, headers: {})
        put "#{PRIVATE_ARTICLES}/bulk_update_author",
            params: { ids: ids, user_id: user_id }.to_json,
            headers: headers
        parse_response_body
      end

      # PUT /api/_/solutions/articles/bulk_update_status
      #
      # @return [Hash, nil] parsed JSON
      def bulk_update_solution_article_status_private(ids:, status:, folder_id: nil, headers: {})
        body = { ids: ids, status: status }
        body[:folder_id] = folder_id if folder_id
        put "#{PRIVATE_ARTICLES}/bulk_update_status", params: body.to_json, headers: headers
        parse_response_body
      end

      # PUT /api/_/solutions/articles/bulk_update_folder
      #
      # @return [Hash, nil] parsed JSON
      def bulk_update_solution_article_folder_private(ids:, folder_id:, headers: {})
        put "#{PRIVATE_ARTICLES}/bulk_update_folder",
            params: { ids: ids, folder_id: folder_id }.to_json,
            headers: headers
        parse_response_body
      end

      # DELETE /api/_/solutions/articles/bulk_delete?ids=
      #
      # @return [Hash, nil] parsed JSON
      def bulk_delete_solution_articles_private(ids:, headers: {})
        id_str = Array(ids).join(',')
        delete "#{PRIVATE_ARTICLES}/bulk_delete?ids=#{id_str}", headers: headers
        parse_response_body
      end

      # PATCH /api/_/solutions/articles/:article_id/approvals/:approval_id
      #
      # @return [Hash, nil] parsed JSON
      def update_solution_article_approval_private(article_id:, approval_id:, approval_status:, remark: nil, headers: {})
        body = { approval: { approval_status: approval_status } }
        body[:approval][:remark] = remark unless remark.nil?
        patch "#{PRIVATE_ARTICLES}/#{article_id}/approvals/#{approval_id}",
              params: body.to_json,
              headers: headers
        parse_response_body
      end

      # PATCH /api/_/solutions/articles/:article_id/approvals/:approval_id/approve_and_publish
      #
      # @return [Hash, nil] parsed JSON
      def approve_and_publish_solution_article_private(article_id:, approval_id:, headers: {})
        patch "#{PRIVATE_ARTICLES}/#{article_id}/approvals/#{approval_id}/approve_and_publish",
              params: {}.to_json,
              headers: headers
        parse_response_body
      end

      # PUT /api/_/solutions/articles/:id/increment_insert_count?tkt_id=
      #
      # @return [Hash, nil] parsed JSON
      def increment_solution_article_insert_count_private(article_id:, ticket_id:, headers: {})
        put "#{PRIVATE_ARTICLES}/#{article_id}/increment_insert_count?tkt_id=#{ticket_id}",
            params: {}.to_json,
            headers: headers
        parse_response_body
      end

      # PUT /api/_/solutions/articles/:id/reset_ratings
      #
      # Reset thumbs_up / thumbs_down counters and clear all votes.
      #
      # @param article_id [Integer]
      # @return [Hash, nil] parsed JSON (article body with reset counters)
      def reset_solution_article_ratings_private(article_id:, headers: {})
        put "#{PRIVATE_ARTICLES}/#{article_id}/reset_ratings",
            params: {}.to_json,
            headers: headers
        parse_response_body
      end

      # PATCH /api/_/solutions/articles/reorder
      #
      # Reorder articles in a folder; reorderlist is map of article_id_string => position.
      #
      # @param folder_id [Integer]
      # @param reorderlist [Hash{String=>Integer}]
      # @return [Hash, nil] parsed JSON (empty on 204 success)
      def reorder_solution_articles_private(folder_id:, reorderlist:, headers: {})
        body = { folder_id: folder_id, reorderlist: reorderlist }
        patch "#{PRIVATE_ARTICLES}/reorder", params: body.to_json, headers: headers
        parse_response_body
      end

      # ═════════════════════════════════════════════════════════════════════════════════════════

      # GET /api/v2/solutions/folders
      #
      # List folders in a category with pagination.
      #
      # @param category_id [Integer] Category ID (required)
      # @param page [Integer, nil] Page number
      # @param per_page [Integer, nil] Items per page
      # @param headers [Hash] Request headers
      #
      # @return [Hash, nil] parsed JSON with folders array
      def list_solution_folders_v2(category_id:, page: nil, per_page: nil, headers: {})
        params = compact_params(category_id: category_id, page: page, per_page: per_page)
        get V2_FOLDERS, params: params, headers: v2_get_headers(headers)
        parse_response_body
      end

      # GET /api/v2/solutions/folders/:id
      #
      # Retrieve a single folder by ID.
      #
      # @param id [Integer] Folder ID
      # @param headers [Hash] Request headers
      #
      # @return [Hash, nil] parsed JSON with folder object
      def get_solution_folder_v2(id:, headers: {})
        get "#{V2_FOLDERS}/#{id}", headers: v2_get_headers(headers)
        parse_response_body
      end

      # PUT /api/v2/solutions/folders/:id
      #
      # Update a folder. Root key must match +cname+ (+folders_v2+).
      #
      # @param id [Integer] Folder ID
      # @param payload [Hash] Folder attributes (name, description, visibility, etc.)
      # @param headers [Hash] Request headers
      #
      # @return [Hash, nil] parsed JSON with updated folder
      def update_solution_folder_v2(id:, payload:, headers: {})
        put "#{V2_FOLDERS}/#{id}", params: { folders_v2: payload }.to_json, headers: headers
        parse_response_body
      end

      # DELETE /api/v2/solutions/folders/:id
      #
      # Delete a folder.
      #
      # @param id [Integer] Folder ID
      # @param headers [Hash] Request headers
      #
      # @return [Hash, nil] parsed JSON (empty on 204)
      def delete_solution_folder_v2(id:, headers: {})
        delete "#{V2_FOLDERS}/#{id}", headers: headers
        parse_response_body
      end

      # ═════════════════════════════════════════════════════════════════════════════════════════

      # PUT /api/_/solutions/folders/reorder
      #
      # Reorder folders in a category (private API only).
      #
      # @param category_id [Integer] Category ID
      # @param reorderlist [Hash] Map of folder_id => position
      # @param headers [Hash] Request headers (cookie auth)
      #
      # @return [Hash, nil] parsed JSON
      def reorder_solution_folders_private(category_id:, reorderlist:, headers: {})
        body = { category_id: category_id, reorderlist: reorderlist }
        put "#{PRIVATE_FOLDERS}/reorder", params: body.to_json, headers: headers
        parse_response_body
      end

      # GET /api/_/solutions/folders
      #
      # List all folders (private API, no category filter).
      #
      # @param headers [Hash] Request headers (+Authorization+ Basic api_key, or +HTTP_COOKIE+ session)
      #
      # @return [Hash, nil] parsed JSON with folders array
      def list_solution_folders_private(headers: {})
        get(
          PRIVATE_FOLDERS,
          headers: headers
            .except('CONTENT_TYPE', 'Content-Type', 'ACCEPT', 'HTTP_ACCEPT')
            .merge('HTTP_ACCEPT' => '*/*')
        )
        parse_response_body
      end

      private

      # GET v2 folder index/show must not use JSON Accept/Content-Type or ParamsWrapper adds +folders_v2+
      # and +validate_filter_params+ rejects unknown keys (400 invalid_field).
      def v2_get_headers(headers)
        headers
          .except('CONTENT_TYPE', 'Content-Type', 'ACCEPT', 'HTTP_ACCEPT')
          .merge('HTTP_ACCEPT' => '*/*')
      end

      PRIVATE_FOLDERS = '/api/_/solutions/folders'
    end
  end
end
