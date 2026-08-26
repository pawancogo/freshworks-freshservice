# frozen_string_literal: true

module Approval
  module Set
    class Base < ApplicationService
      include ActiveModel::Model
      include ActiveModel::Serializers::JSON

      APPROVAL_SET_ATTRIBUTES = [
        :id, :name, :wf_event_id, :config_type, :user_id, :status
      ]

      attr_reader(*APPROVAL_SET_ATTRIBUTES)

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
        APPROVAL_SET_ATTRIBUTES.each do |var|
          instance_variable_set("@#{var}", @response[var])
        end
      end
    end
  end
end
