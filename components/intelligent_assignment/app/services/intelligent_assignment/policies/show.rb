# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Show < Base
      include BusinessRules::FilterComponentHelper

      META_FIELDS = %w(email).freeze

      attr_reader :item, :params

      def initialize(item: nil, params: nil, options: {})
        @item = item
        @params = params
        super(validator: options[:validator], delegator: options[:delegator])
      end

      def call
        populate_response
      end

      private

      def populate_response
        @response = load_meta_data
      end

      def get_requesters(field_value_hash)
        current_account.users
                       .where(id: field_value_hash['requester_id'])
                       .map { |u| [u.id, u.name_with_suffix] }.to_h
      end

      def current_account
        Account.current
      end

      def fetch_meta_fields
        super | META_FIELDS
      end
    end
  end
end
