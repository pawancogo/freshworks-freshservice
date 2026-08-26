# frozen_string_literal: true

module Approval
  module Chain
    class Base < ApplicationService
      include ActiveModel::Model
      include ActiveModel::Serializers::JSON

      APPROVAL_CHAIN_ATTRIBUTES = [
        :id, :config_type, :status
      ]

      attr_reader(*APPROVAL_CHAIN_ATTRIBUTES)

      def initialize(response: {})
        resp = response.deep_symbolize_keys
        @response = resp
      end

      def call
        set_instance_vars
        self
      end

      private

      def set_instance_vars
        APPROVAL_CHAIN_ATTRIBUTES.each do |var|
          instance_variable_set("@#{var}", @response[var])
        end
      end
    end
  end
end
