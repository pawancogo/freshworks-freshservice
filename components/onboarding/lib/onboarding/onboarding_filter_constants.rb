# frozen_string_literal: true
module Onboarding
    module OnboardingFilterConstants
      extend self

      UNSAVED_FILTER = %w(unsaved_filter)
  
      def permitted_fields
        [:name, :order_by, :order_type, :per_page, :visibility, :query_hash].freeze
      end

      def excluded_conditions
        @excluded_conditions ||= %w(deleted).freeze
      end
  
      def order_type
        @order_type = %w(asc desc)
      end
  
      def all_operators
        @all_operators ||= %w(is is_in is_greater_than due_by_op contains in_the_last in_the_next).freeze
      end
  
      def array_valued_operators
        @array_valued_operators ||= %w(is_in due_by_op is_not_provided).freeze
      end
  
      def query_type_options
        @query_type_options ||= %w(default custom_field).freeze
      end

      def autocomplete_fields
        %w(requester_id)
      end

      def default_conditional_fields
        @default_conditional_fields ||= %w(status requester_id created_at ticket_id).freeze
      end

      def rename_conditions_mapping
        @rename_conditions_mapping = {}
      end
    end
end
  