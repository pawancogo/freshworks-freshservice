# frozen_string_literal: true
module MlService
  class Client
    def initialize(params:)
      @params = params
    end

    def execute
      Rails.logger.info("FREDDY_REQUEST: #{headers} #{body} #{@params} #{url}")
      response = ServiceHelpers::ServiceClient.new(headers, body, @params[:method], url, :freddy).make_request
      JSON.parse(response) rescue response
    end

    private

    def headers
      {
        'Content-Type' => MlServiceConfig[:freddy_advice][:content_type],
        'authorization' => "Bearer #{jwt_token}"
      }.merge(request_headers)
    end

    def request_headers
      @params[:headers] || {}
    end

    def url
      "#{MlServiceConfig[:ml_base_path]}#{@params[:url]}"
    end

    def body
      @params[:body].to_json
    end

    def jwt_token
      JWT.encode({ aud: Account.current.id,  exp: Time.now.to_i + 10.minutes, iat: Time.zone.now.to_i, iss: AppConfig[:app_name].downcase }, MlServiceConfig[:freddy_advice][:secret], 'HS256')
    end
  end
end
