# In http_party, there is no exception being raised when the respose from server is 5xx.
# So we are patching here and will raise a HTTParty::ResponseError which further can be referred in the code/circuit box (We are already doing this for central circuit)

module HTTParty
  class Request
    private
    def handle_response(body)
      if response_redirects?
        options[:limit] -= 1
        self.path = last_response['location']
        self.redirect = true
        self.http_method = Net::HTTP::Get unless options[:maintain_method_across_redirects]
        capture_cookies(last_response)
        perform
      elsif server_error?
        raise HTTParty::ResponseError.new(last_response)
      else
        body = body || last_response.body
        Response.new(self, last_response, lambda { parse_response(body) }, :body => body)
      end
    end

    def server_error?
      # checks for 500/502/503/504
      [Net::HTTPInternalServerError, Net::HTTPBadGateway, Net::HTTPServiceUnavailable, Net::HTTPGatewayTimeOut].include?(last_response.class)
    end
  end
end
