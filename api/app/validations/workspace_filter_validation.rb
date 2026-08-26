# frozen_string_literal: false
class WorkspaceFilterValidation < FilterValidation
  include FilterHelper

  attr_accessor :query
  validate :validate_query, if: -> { query }

  def initialize(query_param)
    @query = query_param
  end

  private

  def validate_query
    encode_single_quote
    resp = Freshquery::Runner.instance.validate_and_transform_es_query_new_arch('workspace', @query.to_json)
    if resp.valid?
      @query = decode_fql_query_param_string(resp.terms, true)
      @query.gsub!('null', '0')
      return true
    end

    error_messages = resp.errors.messages
    error_messages.each { |field_name, msgs| errors.add(field_name, message: msgs.join(',')) unless msgs.empty? }
  end
end
