# frozen_string_literal: true
module Journeys
  module JourneysFilterConstants
    extend self

    UNSAVED_FILTER = %w(unsaved_filter)

    def permitted_fields
      [:name, :order_by, :order_type, :per_page, :visibility, :query_hash, :advanced_query_hash, :id, :created_at, :updated_at, :default, :user_id, :meta].freeze
    end

    def excluded_conditions
      @excluded_conditions ||= %w(deleted).freeze
    end

    def order_type
      @order_type = %w(asc desc)
    end

    def all_operators
      @all_operators ||= %w(is is_in with_in in_between is_greater_than due_by_op contains in_the_last in_the_next is_empty is_not_empty).freeze
    end

    def array_valued_operators
      @array_valued_operators ||= %w(is_in due_by_op is_not_provided).freeze
    end

    def query_type_options
      @query_type_options ||= %w(default).freeze
    end

    def autocomplete_fields
      %w(requester_id requested_for_id owner_id)
    end

    def default_conditional_fields
      @default_conditional_fields ||= %w(status requester_id owner_id created_at start_date requested_for_id end_date type workspace_id journey_request_type journey_request_journey_id).freeze
    end

    def rename_conditions_mapping
      @rename_conditions_mapping = {}
    end
  end
end
