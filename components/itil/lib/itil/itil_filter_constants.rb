# frozen_string_literal: true
module Itil
  module ItilFilterConstants
    extend self

    # query hash contains an array of hashes containing the below keys -
    # query_hash: [:condition, :operator, :type, :value, :datasource]
    # value can be of type String|Boolean|Hash
    # rails 5 allows only one of scalar/hash/array formats for parameter keys
    # removing the nested keys temporarily, until datetime is moved from hash to scalar type.
    WORKSPACE_FIELD = %w(workspace_id)
    UNSAVED_FILTER = %w(unsaved_filter)
    FILTER_V2_FIELDS = [:advanced_query_hash, advanced_query_hash: {}]

    def permitted_fields
      [:name, :order, :order_by, :order_type, :per_page, :visibility, :group_id, :query_hash].freeze
    end

    def order_type
      @order_type = %w(asc desc)
    end

    def all_operators
      @all_operators ||= %w(is is_not is_in is_not_in is_greater_than is_greater_than_or_equal is_less_than_or_equal due_by_op contains in_the_last in_the_next is_in_the_range on).freeze
    end

    def itil_conditional_fields
      @itil_conditional_fields ||= %w(status priority impact due_by requester_id owner_id agent_id group_id department_id
        category sub_category item_category created_at planned_start_date planned_end_date asset_id watcher_ids).freeze
    end

    def itil_conditional_field_types
      @itil_conditional_field_types ||= %w(custom_dropdown nested_field nested_child custom_checkbox custom_date).freeze
    end

    def array_valued_operators
      @array_valued_operators ||= %w(is_in is_not_in due_by_op is_not_provided).freeze
    end

    def query_type_options
      @query_type_options ||= %w(default custom_field).freeze
    end

    def excluded_conditions
      @excluded_conditions ||= %w(deleted).freeze
    end

    def autocomplete_fields
      %w(requester_id requester_requester_group_ids associated_assets services).tap do |arr|
        # because rename_conditions_mapping
        if Account.current.department_search_enabled?
          arr.push('department_id')
          arr.push('department_id_value')
          arr.push('requester_dept_ids')
        end
        arr.concat(ItamAdvancedFilterConstants::ASSOCIATED_ITAM_AUTOCOMPLETE_FIELDS) if Account.current.itam_powered_from_device42?
      end
    end

    def rename_conditions_mapping
      @rename_conditions_mapping ||= {
        'agent_id' => 'owner_id',
        'watcher_ids' => "#{Itil::Watcher.table_name}.user_id"
      }.freeze
    end
  end
end
