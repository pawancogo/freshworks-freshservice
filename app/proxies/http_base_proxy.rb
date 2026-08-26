# frozen_string_literal: true

class HttpBaseProxy < HttpProxy::Handler
  attr_reader :headers, :body, :request_method, :url, :handler_type, :params

  def initialize(request_method:, url:, headers:, body: nil, params: nil, handler_type:)
    @request_method = request_method
    @url = url
    @headers = headers
    @body = body
    @params = params
    @handler_type = handler_type
  end
end
