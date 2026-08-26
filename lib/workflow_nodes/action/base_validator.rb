# frozen_string_literal: true
module WorkflowNodes
  module Action
    class BaseValidator < ApiValidation
      attr_accessor :error_options
      attr_reader :name, :value, :from_sandbox

      def initialize(params)
        @name = params[:name]
        @value = params[:value]
        @error_options = {}
        return unless params[:from_sandbox]

        @from_sandbox = true
        params.delete(:from_sandbox)
      end

      def validate
        return true if skip_validation?
        super
      end

      def skip_validation?
        false
      end
    end
  end
end
