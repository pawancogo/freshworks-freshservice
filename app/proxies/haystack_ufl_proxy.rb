# frozen_string_literal: true

class HaystackUflProxy < HttpBaseProxy
  def initialize(body:)
    @body = body
  end

  def request_method
    :post
  end

  def headers
    { 'Content-type' => 'application/json', 'X-Auth-Token' => HAYSTACK_UFL_DEBUG_LOGS_CONFIG['auth_token'] }
  end

  def url
    HAYSTACK_UFL_DEBUG_LOGS_CONFIG['endpoint']
  end

  def handler_type
    :haystack_ufl
  end
end
