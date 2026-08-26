# frozen_string_literal: true
module WorkspaceFilterConstants
  extend self

  # query hash contains an array of hashes containing the below keys -
  # query_hash: [:condition, :operator, :type, :value, :datasource]
  # value can be of type String|Boolean|Hash
  # rails 5 allows only one of scalar/hash/array formats for parameter keys
  # removing the nested keys temporarily, until datetime is moved from hash to scalar type.
  def permitted_fields
    [:name, :order_by, :order_type, :per_page, :visibility, :group_id, :query_hash, :advanced_query_hash, advanced_query_hash: {}].freeze
  end

  def all_operators
    @all_operators ||= %w(is is_not is_in is_not_in is_greater_than is_greater_than_or_equal is_less_than_or_equal due_by_op contains in_the_last in_the_next is_in_the_range on is_provided is_not_provided).freeze
  end

  def array_valued_operators
    @array_valued_operators ||= %w(is_in is_not_in due_by_op).freeze
  end

  def query_type_options
    @query_type_options ||= %w(default custom_field).freeze
  end

  def default_conditional_fields
    @default_conditional_fields ||= %w(state display_id name created_at updated_at primary_contact).freeze
  end
end
