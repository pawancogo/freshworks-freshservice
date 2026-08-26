# frozen_string_literal: true
module DevopsPlatform
  module Assertion
    class BaseService < ApplicationService
      include Constants

      attr_accessor :conditions, :associated_with

      def initialize(conditions, associated_with)
        @conditions = conditions
        @associated_with = associated_with
      end

      def call
        result = {}
        begin
          result_response = DevopsPlatform::ProxyService.new(body, endpoint, :POST).perform
          result = 200.eql?(result_response.code) ? JSON.parse(result_response.body) : {}
        rescue => e
          Rails.logger.error "Error in assertion service: #{e.message}"
        end
        result
      end

      private

      def endpoint
        "#{CHANNEL_URL}#{ENDPOINTS[:assert] % { type: DevopsPlatform::Constants::ENTITY_TYPES_FOR_URL[entity_type] }}"
      end

      def entity_type
        raise NotImplementedError, 'Entity type is not present, please define in super class'
      end

      def body
        QueryEngine::ConditionTransformer.new(conditions, entity_type, associated_with).call
      end
    end
  end
end
