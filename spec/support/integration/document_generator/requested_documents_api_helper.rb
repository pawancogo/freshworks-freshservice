# frozen_string_literal: true

module Integration
  module DocumentGenerator
    module RequestedDocumentsApiHelper
      include Integration::BaseApiHelper

      REQUESTED_DOCUMENTS_FILTER_PATH = '/api/_/requested_documents/filter'

      REQUESTED_DOCUMENTS_PATH = '/api/_/requested_documents'

      def filter_requested_documents(headers:, page: 1, per_page: 30, conditions: [])
        payload = {
          requested_document: {
            page: page,
            per_page: per_page,
            conditions: conditions
          }
        }
        post REQUESTED_DOCUMENTS_FILTER_PATH,
             params: payload.to_json,
             headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      def delete_requested_document(id:, headers:)
        delete "#{REQUESTED_DOCUMENTS_PATH}/#{id}",
               headers: { 'Content-Type' => 'application/json' }.merge(headers)
        parse_response_body
      end

      def list_documents(ids:, headers:)
        get '/api/v2/documents', params: { ids: Array(ids).join(',') }, headers: headers
        parse_response_body
      end

      def cookie_headers_for(user)
        {
          'CONTENT_TYPE' => 'application/json',
          'ACCEPT' => 'application/json',
          'HTTP_COOKIE' => generate_cookie(user)
        }
      end

      def auth_headers_for(user)
        {
          'CONTENT_TYPE' => 'application/json',
          'ACCEPT' => 'application/json',
          'Authorization' => generate_authorization_header(user)
        }
      end
    end
  end
end
