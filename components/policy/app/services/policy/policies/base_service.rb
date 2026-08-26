# frozen_string_literal: true

module Policy
  module Policies
    class BaseService
      attr_reader :response, :error, :validator, :delegator, :item, :params, :contract

      def initialize(item: nil, params:, contract:, options: {})
        @item = item
        @params = params
        @contract = contract
        @workspace = options[:workspace]
        @response = nil
        @error = nil
        @validator = options[:validator]
        @delegator = options[:delegator]
      end

      def success?
        error.nil?
      end

      def failure?
        !success?
      end

      def call
        raise NotImplementedError, 'Subclasses must implement #call'
      end

      private

      def action
        raise NotImplementedError, 'Subclasses must implement #action'
      end

      def success(response:)
        @response = response
      end

      def failure(response:)
        @response = response
        @error = true
      end

      def invalid_params?
        is_valid = validator.valid?(action)
        return true if !is_valid && failure(response: validator)
        false
      end

      def invalid_db_data?
        is_valid = delegator.valid?(action)
        return true if !is_valid && failure(response: delegator)
        false
      end

      def assign_attributes
        contract.assign_attributes(item, params)
      end

      def before_validation
        params[:name] = RailsFullSanitizer.sanitize(params[:name]&.strip) if params.include?(:name)
        params[:description] = RailsFullSanitizer.sanitize(params[:description]&.strip) if params.include?(:description)
      end

      def current_account
        Account.current
      end
    end
  end
end
