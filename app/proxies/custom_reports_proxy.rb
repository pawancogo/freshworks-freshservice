# frozen_string_literal: true

class CustomReportsProxy < HttpBaseProxy
  attr_reader :body, :url

  def initialize(url:, payload:)
    @body = payload
    @url = url
  end

  def request_method
    :post
  end

  def headers
    { 'Content-type': 'application/json' }
  end

  def handler_type
    :custom_reports
  end
end
