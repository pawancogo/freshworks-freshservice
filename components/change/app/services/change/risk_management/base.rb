# frozen_string_literal: true

module Change
  module RiskManagement
    class Base
      attr_reader :response, :error, :validator, :delegator

      def initialize(validator: nil, delegator: nil)
        @response = nil
        @error = nil
        @validator = validator
        @delegator = delegator
      end

      def call
        raise NotImplementedError, 'Subclasses must implement call'
      end

      def success?
        error.nil?
      end

      def failure?
        !success?
      end

      private

      def action
        raise NotImplementedError, 'Subclasses must implement action'
      end

      def success(response:)
        @response = response
        true
      end

      def failure(response:)
        @response = response
        @error = true
        false
      end

      def invalid_params?
        return false if validator.blank?
        return true if !validator.valid?(action) && failure(response: validator)

        false
      end

      def account
        @account ||= ::Account.current
      end

      def workspace
        @workspace ||= ::Workspace.current
      end
    end
  end
end
