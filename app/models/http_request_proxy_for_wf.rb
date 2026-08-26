# frozen_string_literal: true
class HttpRequestProxyForWf < HttpRequestProxy
  def verify_url(url_to_check, encode_url, is_redirect_url = false, through_orch_server = false)
    begin
      url_to_check = URI::DEFAULT_PARSER.escape(url_to_check) if encode_url
      uri = URI.parse(url_to_check)
      ip_to_check = IPSocket::getaddress(uri.host) unless through_orch_server
    rescue URI::InvalidURIError => e
      raise InvalidUrlError, "#{e.message} - Invalid URI:#{url_to_check} provided"
    rescue SocketError => e
      raise NetworkError, "#{e.message} - not able to getaddress for #{url_to_check}"
    end
    check_for_prohibited_domain(ip_to_check) unless through_orch_server
    return if uri.query.nil? || $redis_integrations.smembers('INTEGRATION_WHITELISTED_DOMAINS').any? { |url| uri.host.include?(url) }
    uri_query = encode_url ? uri.query : URI::DEFAULT_PARSER.escape(uri.query) # encode only if it's not already encoded
    check_nested_url(uri_query, url_to_check, is_redirect_url, through_orch_server)
  end

  def check_for_prohibited_domain(ip_to_check)
    PROHIBITED_ADDRESSES.each do |addr|
      raise ProhibitedDomainError, "Invalid local address: #{ip_to_check}" if addr === ip_to_check
    end
  end

  def check_nested_url(uri_query, url_to_check, is_redirect_url, through_orch_server = false)
    CGI::parse(uri_query).values.each do |param|
      if param[0]
        begin
          is_valid_url = URI::parse(param[0]).is_a?(URI::HTTP)
        rescue
          is_valid_url = nil
        end
        if is_valid_url
          raise InvalidUrlError, "Invalid redirect URI:#{url_to_check} (with nested redirect) provided" if is_redirect_url
          verify_url(param[0], false, true)
        end
      end
    end
  end

  def get_auth_header(user, pass)
    already_encoded?(pass) ? pass : super(user, pass)
  end

  private

  def base64_encoded?(value)
    value.is_a?(String) && Base64.strict_encode64(Base64.decode64(value)) == value
  end

  def already_encoded?(pass)
    pass.present? && ((pass.start_with?('Basic ') && base64_encoded?(pass.split(' ', 2).last)) || pass.start_with?('Bearer '))
  end
end
