# frozen_string_literal: true

module SpamDetectionService
  class Service

    attr_reader :content, :account_id, :application_id

    def initialize(account_id, content = nil, application_id = nil)
      @content = content
      @account_id = account_id
      @application_id = application_id
    end

    def check_template_score
      return SpamDetectionService::Result.new({}) if content.nil? or account_id.nil? or application_id.nil?
      url = "#{EMAIL_SERVICE_CONFIG[:sds_service_url]}/get_template_score"
      body = {message: content, username: account_id, application_id: application_id}
      body[:request_id] = Thread.current[:message_uuid]
      headers = { "Content-Type" => EMAIL_SERVICE_CONFIG[:sds_content_type]}
      api = ServiceHelpers::ServiceClient.new(headers, body, :post, url, :sds)
      res = api.make_request
      SpamDetectionService::Result.new(JSON.parse(res))
    rescue => e
      NewRelic::Agent.notice_error(e)
      return SpamDetectionService::Result.new({})
    end
  end
end
