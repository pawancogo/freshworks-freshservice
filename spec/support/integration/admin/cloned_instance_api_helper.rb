# frozen_string_literal: true

module Integration
  module Admin
    # HTTP helpers for Instance Management cloned sandbox APIs (v2).
    module ClonedInstanceApiHelper
      include Integration::BaseApiHelper

      CLONED_INSTANCES_V2_PATH = '/api/v2/instance-management/cloned-instances'

      # GET /api/v2/instance-management/cloned-instances
      #
      # @param headers [Hash] Request headers (omit Content-Type for collection GET)
      # @return [Hash] Parsed JSON body
      def list_cloned_instances(headers:)
        get CLONED_INSTANCES_V2_PATH, headers: headers
        parse_response_body
      end

      # POST /api/v2/instance-management/cloned-instances
      #
      # @param attributes [Hash] Cloned instance attributes (nested under +cloned_instance+ in the request)
      # @param headers [Hash] Request headers
      # @return [Hash] Parsed JSON body
      def create_cloned_instance(attributes, headers:)
        post CLONED_INSTANCES_V2_PATH, params: { cloned_instance: attributes }.to_json, headers: headers

        parse_response_body
      end

      # GET /api/v2/instance-management/cloned-instances/:id
      #
      # @param id [Integer] Cloned instance id
      # @param headers [Hash] Request headers
      # @return [Hash] Parsed JSON body
      def show_cloned_instance(id, headers:)
        get "#{CLONED_INSTANCES_V2_PATH}/#{id}", headers: headers
        parse_response_body
      end

      # PUT /api/v2/instance-management/cloned-instances/:id
      #
      # @param id [Integer] Cloned instance id
      # @param attributes [Hash] Cloned instance attributes
      # @param headers [Hash] Request headers
      # @return [Hash] Parsed JSON body
      def update_cloned_instance(id, attributes, headers:)
        put "#{CLONED_INSTANCES_V2_PATH}/#{id}", params: { cloned_instance: attributes }.to_json, headers: headers
        parse_response_body
      end

      # DELETE /api/v2/instance-management/cloned-instances/:id
      #
      # @param id [Integer] Cloned instance id
      # @param headers [Hash] Request headers
      # @return [Hash, nil] Parsed JSON body (nil for 204 No Content)
      def delete_cloned_instance(id, headers:)
        delete "#{CLONED_INSTANCES_V2_PATH}/#{id}", headers: headers
        parse_response_body
      end
    end
  end
end
