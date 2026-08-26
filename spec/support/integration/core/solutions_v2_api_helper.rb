# frozen_string_literal: true

require_relative '../base_api_helper'

# Generic HTTP helpers for public +/api/v2/solutions/*+ (categories, folders, articles).
#
# Param roots match +ApiApplicationController#cname+ (+categories_v2+, +folders_v2+). Articles use
# +wrap_parameters(:articles_v2)+ — send **flat** JSON attributes at the top level (same as
# +spec/integration/solution/article_template_id_validation_spec.rb+).
module Integration
  module Core
    module SolutionsV2ApiHelper
      include Integration::BaseApiHelper

      SOLUTIONS_V2_BASE_PATH = '/api/v2/solutions'
      CATEGORIES_V2_PATH = "#{SOLUTIONS_V2_BASE_PATH}/categories".freeze
      FOLDERS_V2_PATH = "#{SOLUTIONS_V2_BASE_PATH}/folders".freeze
      ARTICLES_V2_PATH = "#{SOLUTIONS_V2_BASE_PATH}/articles".freeze

      CATEGORIES_V2_PARAM_KEY = :categories_v2
      FOLDERS_V2_PARAM_KEY = :folders_v2

      # @return [Hash] headers with JSON Content-Type and Accept
      def solutions_v2_json_headers(headers)
        {
          'Content-Type' => 'application/json',
          'Accept' => 'application/json'
        }.merge(headers)
      end

      # POST /api/v2/solutions/categories
      #
      # @param category_attrs [Hash] e.g. +name+, +description+, +workspace_id+
      # @return [Hash, nil] parsed JSON body
      def post_solution_category(category_attrs:, headers: {})
        post CATEGORIES_V2_PATH,
             params: { CATEGORIES_V2_PARAM_KEY => category_attrs }.to_json,
             headers: solutions_v2_json_headers(headers)
        parse_response_body
      end

      # GET /api/v2/solutions/categories/:id
      def get_solution_category(id:, headers: {}, **query)
        get "#{CATEGORIES_V2_PATH}/#{id}", params: query.compact, headers: headers
        parse_response_body
      end

      # GET /api/v2/solutions/folders/:id
      def get_solution_folder(id:, headers: {}, **query)
        get "#{FOLDERS_V2_PATH}/#{id}", params: query.compact, headers: headers
        parse_response_body
      end

      # GET /api/v2/solutions/folders
      def list_solution_folders(headers: {}, **query)
        get FOLDERS_V2_PATH, params: query.compact, headers: headers
        parse_response_body
      end

      # PATCH /api/v2/solutions/folders/:id
      def patch_solution_folder(id:, folder_attrs:, headers: {})
        patch "#{FOLDERS_V2_PATH}/#{id}",
              params: { FOLDERS_V2_PARAM_KEY => folder_attrs }.to_json,
              headers: solutions_v2_json_headers(headers)
        parse_response_body
      end

      # POST /api/v2/solutions/folders
      def post_solution_folder(folder_attrs:, headers: {})
        post FOLDERS_V2_PATH,
             params: { FOLDERS_V2_PARAM_KEY => folder_attrs }.to_json,
             headers: solutions_v2_json_headers(headers)
        parse_response_body
      end

      # POST /api/v2/solutions/articles (flat JSON body, not nested under +articles_v2+ in the wire payload)
      #
      # @param article_attrs [Hash] e.g. +title+, +description+, +status+, +article_type+, +user_id+, +folder_id+
      def post_solution_article(article_attrs:, headers: {})
        post ARTICLES_V2_PATH,
             params: article_attrs.to_json,
             headers: solutions_v2_json_headers(headers)
        parse_response_body
      end

      # Build folder PATCH attrs from a +folder+ JSON object (e.g. from GET show).
      def solution_folder_attrs_for_patch(folder_json)
        {
          visibility: folder_json['visibility'],
          name: folder_json['name'],
          description: folder_json['description'].presence || 'desc'
        }
      end
    end
  end
end
