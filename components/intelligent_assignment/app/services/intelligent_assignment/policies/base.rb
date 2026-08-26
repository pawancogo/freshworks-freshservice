# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Base
      attr_reader :response, :error, :validator, :delegator

      def initialize(validator: , delegator: )
        @response = nil
        @error = nil
        @validator = validator
        @delegator = delegator
      end

      def success?
        error.nil?
      end

      def failure?
        !success?
      end

      private

      def action
      end

      def success(response:)
        @response = response
      end

      def failure(response:)
        @response = response
        @error = true
      end

      def invalid_params?
        return true if !validator.valid?(action) && failure(response: validator)
        false
      end

      def invalid_db_data?
        return true if !delegator.valid?(action) && failure(response: delegator)
        false
      end

      def assign_attributes
        item.assign_attributes(params)
      end

      def before_validation
        params[:name] = RailsFullSanitizer.sanitize(params[:name]&.strip) if params.include?(:name)
        params[:description] = RailsFullSanitizer.sanitize(params[:description]&.strip) if params.include?(:description)
      end
    end
  end
end
