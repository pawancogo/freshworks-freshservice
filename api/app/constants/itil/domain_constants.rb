# frozen_string_literal: true
module Itil::DomainConstants
  ORDER_BY_MAPPING = {created_at: 'created_at'}.freeze
  ORDER_TYPE_MAPPING = {asc: 'asc', desc: 'desc'}.freeze
  DEFAULT_DOMAIN_ORDER_TYPE = :desc
  DEFAULT_DOMAIN_ORDER_BY = :created_at
end
