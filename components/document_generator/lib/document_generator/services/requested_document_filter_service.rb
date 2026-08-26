# frozen_string_literal: true

module DocumentGenerator
  module Services
    class RequestedDocumentFilterService < ApplicationService
      INDEX_NAME = 'requesteddocumentanalytics'
      DEFAULT_PRELOAD = [:document_template, :workspace, :direct_attachment, { requested_item: :ticket }, { user: :avatar }].freeze

      attr_accessor :user, :query_params, :preload, :total_count

      def initialize(user:, query_params:, preload: DEFAULT_PRELOAD)
        self.user = user
        self.query_params = query_params
        self.preload = preload
      end

      def call
        documents = fetch_from_elasticsearch
        records = fetch_from_database(documents[:ids])
        Result.success(records:, meta: { count: documents[:total] })
      rescue StandardError => e
        Result::ErrorHandler.call(e, silent: true)
      end

      private

      def fetch_from_elasticsearch
        search_client = SearchClient::Client.new(Account.current.id, UUIDTools::UUID.timestamp_create.hexdigest, false, true)
        search_response = search_client.get_listview(filter_params).records
        total = search_response['total']
        ids = search_response['results'] || []
        Rails.logger.info("RequestedDocumentFilter ES Response - Account: #{Account.current.id}, Total: #{total}, IDs: #{ids}")

        { ids:, total: }
      end

      def filter_params
        fql = RequestedDocument::FqlBuilder.new(user:, conditions: query_params.conditions).build
        raise Result::Error.new(code: :empty_fql) if fql.blank?

        Rails.logger.info("RequestedDocumentFilter - Account: #{Account.current.id}, User: #{user.id}, Conditions: #{query_params.conditions}, FQL: #{fql}, page: #{query_params.page}, per_page: #{query_params.per_page}, sort_by: #{query_params.sort_by}, sort_order: #{query_params.sort_order}")

        document = SearchClient::SearchDocument.new(INDEX_NAME)
        document.freshquery = fql
        document.per_page = query_params.per_page
        document.page = query_params.page
        document.sort_by = query_params.sort_by || 'created_at'
        document.sort_direction = query_params.sort_order || :desc
        document
      end

      def fetch_from_database(document_ids)
        return [] if document_ids.blank?

        requested_documents = Catalog::RequestedDocument.permissible.where(id: document_ids)
        requested_documents = requested_documents.includes(preload) if preload.present?
        requested_documents = requested_documents.order(Arel.sql("FIELD(id, #{document_ids.join(',')})")) # Maintain ES sort order
        requested_documents.to_a
      end
    end
  end
end
