# frozen_string_literal: true

module Policy
  module Policies
    class ShowService < BaseService
      include BusinessRules::FilterComponentHelper
      include ::Policy::EscalationMetaHelper

      def initialize(item:, params: {}, contract:, options: {})
        super(item: item, params: params, contract: contract, options: options)
      end

      def call
        @meta = load_meta_data
        success(response: item)
      end

      def meta
        @meta || {}
      end

      private

      def action
        :show
      end

      def current_account
        Account.current
      end

      def get_requesters(field_value_hash)
        current_account.users
                       .where(id: field_value_hash['requester_id'])
                       .map { |u| [u.id, u.name_with_suffix] }.to_h
      end
    end
  end
end
