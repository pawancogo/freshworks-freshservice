# frozen_string_literal: true
class CustomFilterQueryHash
  attr_reader :query_hash, :meta, :current_context, :advanced, :transform_workspace

  def initialize(query_hash, current_context = Account.current, advanced = false, transform_workspace = false)
    @query_hash = query_hash
    @meta = {}
    @current_context = current_context
    @advanced = advanced
    @transform_workspace = transform_workspace
  end

  # to convert system format
  def to_system_format
    @format = :system
    transform
  end

  # to convert system format to response format
  # meta can be use to return additional info in the response like requester names in case of requester auto complete filed
  def to_json
    @format = :presentable
    { query_hash: transform, meta: meta }
  end

  private

  def transform
    advanced ? transform_advanced_hash : transform_basic_hash
  end

  def transform_basic_hash
    query_hash.each_with_object([]) do |query, arr|
      result = transform_query(query)
      arr << result if result
    end
  end

  def transform_advanced_hash
    query_hash.each do |match_cond, arr_hash|
      query_hash[match_cond] = arr_hash.each_with_object([]) do |query, arr|
        result = transform_query(query)
        arr << result if result
      end
    end
  end

  # method to override in the derived class
  def transform_query(query)
    raise NotImplementedError
  end

  def transform_nested_queries(query)
    query['nested_fields'].each_with_object([]) do |nested_query, arr|
      arr << transform_query(nested_query)
    end
  end

  def system_format?
    @format.eql?(:system)
  end

  def presentable_format?
    @format.eql?(:presentable)
  end

  def fetch_lookup_field_value
    @datasource_values = {}
    queries = advanced ? query_hash.values.sum([]) : query_hash
    @datasource_map ||= fetch_datasource_map(queries)
    resolve_datasource_values(@datasource_map, @datasource_values)
  end

  # method will return workspace hash for single workspace id
  def build_workspace_object(workspace_id)
    workspace = Account.current.workspaces_from_cache.find { |w| w.display_id == workspace_id.to_i }
    workspace.present? ? { id: workspace.display_id, name: workspace.name } : {}
  end
end
