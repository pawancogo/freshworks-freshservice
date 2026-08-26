# frozen_string_literal: true

class QueryParamsEncoder
  include FilterHelper

  def initialize(query)
    @query = query
  end

  def call
    encode_single_quote
    encode_fql_query_param
    query
  end

  private

  attr_reader :query
end
