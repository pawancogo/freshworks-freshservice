class HttpRequestProxy

  include Integrations::OauthHelper
  include HttpProxyMethods
  include IntegrationServices::Errors
  include Workflow::FunctionalDataUtil

  PROHIBITED_ADDRESSES = [
    "0.0.0.0/8",
    "255.255.255.255/32",
    "127.0.0.0/8",
    "10.0.0.0/8",
    "169.254.0.0/16",
    "172.16.0.0/12",
    "192.168.0.0/16",
    "224.0.0.0/4",
    "fc00::/7",
    "fe80::/10",
    "::1"].map {|a| IPAddr.new(a) }.freeze

  ACCEPT_TYPES = ['application/json', 'application/xml', 'text/plain', 'text/xml', 'application/atom+xml', 'application/jsonp']

  XML_BLACKLIST_ATTRIBUTES = ["href", "onclick", "onblur", "onchange", "ondblclick", "onfocus", "onkeydown", "onkeypress", "onkeyup",
    "onload", "onmousedown", "onmousemove", "onmouseout", "onmouseover", "onmouseup", "onselect", "onunload", "onbroadcast", "onclose",
    "oncommand", "oncommandupdate", "oncontextmenu", "ondrag", "ondragdrop", "ondragend", "ondragenter", "ondragexit", "ondraggesture",
    "ondragover", "oninput", "onoverflow", "onpopuphidden", "onpopuphiding", "onpopupshowing", "onpopupshown", "onsyncfrompreference",
    "onsynctopreference", "onunderflow"].map {|attr| "//@#{attr}"}.freeze

  # Removes extra forward slash (/) from given url excluding https:// and slash in params
  def remove_extra_slash(url:)
    # Doing string interpolation to convert `ActiveSupport::SafeBuffer` to `String`
    "#{url}".gsub(%r{(https?:\/\/)|(\/){2,}|(\?.*)}) do
      "#{$1}#{$2}#{$3}"
    end
  end

  def fetch(params, request)
    unless(request.blank?)
      method = request.env["REQUEST_METHOD"].downcase
      auth_header = request.headers['HTTP_AUTHORIZATION']
      user_agent = request.headers['HTTP_USER_AGENT']
    end
    if params[:test_params].present?
      render_hash_data = construct_render_hash(params[:test_params])
      params['domain'] = resolve_test_params(render_hash_data, params['domain'])
      params['rest_url'] = resolve_test_params(render_hash_data, params['rest_url'])
      params[:http_request_proxy][:rest_url] = params['rest_url'] if params[:http_request_proxy].present?
      params['body'] = resolve_test_params(render_hash_data, params['body'])
      params['custom_headers_data'] = resolve_test_params(render_hash_data, params['custom_headers_data'], true)
    end
    requestParams = {:method => method, :auth_header => auth_header, :user_agent => user_agent}
    fetch_using_req_params(params, requestParams)
  end

  def get_auth_header(user, pass)
    "Basic " + Base64.strict_encode64("#{user}:#{pass}") if user.present? && pass.present?
  end

  def fetch_using_req_params(params, requestParams)
    response_code = 200
    content_type = params[:content_type] || "application/json"
    accept_type = params[:accept_type] || "application/json"
    response_type = "application/json"
    begin
      method = requestParams[:method]
      auth_header = requestParams[:auth_header]
      user_agent = requestParams[:user_agent] && params[:wf_event_trigger_ids].blank? ? "#{requestParams[:user_agent]} Freshdesk" :  "Freshdesk"
      user_agent = Integrations::JamfAdapter::PRODUCT_INFO if params[:jamf_integration]
      domain = params[:domain]
      method = get_request_method(params) || method
      ssl_enabled = params[:ssl_enabled]
      rest_url = get_rest_url(params)
      encode_url = params.fetch(:encode_url, true).to_s.to_bool
      user = params[:username]
      pass = params[:password]
      api_token = params[:api_token]
      oauth_token = params[:oauth_token]
      entity_name = params[:entity_name]
      entity_data = params[entity_name]
      entity_data = entity_data.to_h if entity_data.respond_to?(:to_h)
      if entity_name.blank?
        post_request_body = params[:body] unless params[:body].blank?
      else
        if(content_type.include? "xml") # Based on the content type convert the form data into xml or json.
          post_request_body = (entity_data.to_xml :root => entity_name, :dasherize =>false)
        else
          post_request_body = (entity_data.to_json :root => entity_name)
        end
      end

      if (params[:encode_params])
        encode_params = JSON.parse(params[:encode_params])
        rest_url += '?'
        encode_params.each do |k, v|
          rest_url += k + "=" + ERB::Util.url_encode(v)
        end
      end

      unless /http.*/.match(domain)
        http_s = ssl_enabled == "true"? "https":"http";
        domain = http_s+"://"+ domain
      end
      rest_url = rest_url.present? ? "/#{rest_url}" : ''
      user_current = User.current
      # Removed as part of surveymonkey integration.Enable these lines if use_placeholders is set as true
      # rest_url = replace_placeholders(domain, rest_url,
      #   user_current) if user_current and user_current.agent? and params[:use_placeholders]
      remote_url = remove_extra_slash(url: domain + rest_url)
      remote_url = Liquid::Template.parse(remote_url).render("password"=>params[:password])

      if auth_header.blank?
        auth_header = get_auth_header(user, pass)
        auth_header = "Basic "+Base64.strict_encode64("#{api_token}") unless api_token.blank?
        auth_header = "Bearer #{oauth_token}" unless oauth_token.blank?
      end

      options = Hash.new
      options[:body] = post_request_body unless post_request_body.blank?  # if the form-data is sent from the integrated widget then set the data in the body of the 3rd party api.
      options[:headers] = {"Authorization" => auth_header, "Accept" => accept_type, "User-Agent" => user_agent , "Automator-Event" => params[:wf_event_trigger_ids]}.delete_if { |_k, v| v.blank? } # TODO: remove delete_if use and find any better way to do it in single line
      options[:headers] = options[:headers].merge({ "Content-Type" => content_type }) unless params[:skip_content_type]
      options[:headers] = options[:headers].merge(params[:custom_auth_header]) unless params[:custom_auth_header].blank?
      options[:headers] = options[:headers].merge(params[:custom_headers_data]) unless params[:custom_headers_data].blank?
      options[:timeout] = (params[:timeout] && params[:timeout] < 30) ? (params[:timeout] == 0) ? 1 : params[:timeout] : 10 # Returns status code 504 on timeout expiry
      options[:follow_redirects] = params[:follow_redirects] unless params[:follow_redirects].nil?
      verify_url(remote_url, encode_url)
      begin
        if (params[:auth_type] == 'OAuth1')
          send_req_options = Hash.new
          send_req_options[:app_name] = params[:app_name]
          send_req_options[:method] = HTTP_METHOD_TO_SYMBOL_MAPPING[method.downcase]
          send_req_options[:url] = remote_url
          send_req_options[:body] = params[:body]
          send_req_options[:headers] = {'Accept' => accept_type, 'Content-Type' => content_type}

          proxy_response = get_oauth1_response(send_req_options)

          proxy_response.body = Hash.from_xml(proxy_response.body).to_json if (proxy_response.body.include? 'xml') # always returns JSON
          response_type = content_type
          Rails.logger.debug "Response Body: #{proxy_response.body}"
          Rails.logger.debug "Response Code: #{proxy_response.code}"
        else
          net_http_method = HTTP_METHOD_TO_CLASS_MAPPING[method.to_s]
          check_url = URI::DEFAULT_PARSER.unescape(remote_url)
          remote_url = URI::DEFAULT_PARSER.escape(remote_url) if check_url.eql?(remote_url)
          final_url = remote_url
          options[:verify_blacklist] = true
          proxy_request   = HTTParty::Request.new(net_http_method, final_url, options)
          Rails.logger.debug "Sending request: #{proxy_request.inspect}"
          proxy_response = proxy_request.perform
          response_type = (proxy_response.body && valid_json?(proxy_response.body)) ? "application/json" : proxy_response.headers['content-type']
          Rails.logger.debug "Response Code: #{proxy_response.code}"
          Rails.logger.debug "Response Headers: #{proxy_response.headers.inspect}"
        end
        # TODO Need to audit all the request and response calls to 3rd party api.
        response_body = proxy_response.body
        response_code = proxy_response.code

        # Do not parse/process the response when test web hook is performed
        return {:status => response_code} if params["check_status_code"]

        if accept_type == "application/json" && !(response_type == "application/json" || response_type == "js")
          response_body = proxy_response.parsed_response.to_json
          response_type = "application/json"
        end

        if proxy_response.present? && ACCEPT_TYPES.exclude?(response_type)
          if valid_json?(response_body)
            response_type = "application/json"
          elsif valid_xml?(response_body)
            response_type = "application/xml"
          else
            response_type = "application/json"
            response_body = proxy_response.parsed_response.to_json
          end
        end
        if (response_type.present? && response_type.include?('xml') && params['app_name'] != 'constantcontact')
          parsed_xml = Nokogiri::XML(response_body)
          parsed_xml.remove_namespaces!
          parsed_xml.xpath('//script', *XML_BLACKLIST_ATTRIBUTES).remove
          response_body = parsed_xml.to_xml(:save_with => Nokogiri::XML::Node::SaveOptions::AS_XML)
        end

      rescue Timeout::Error => e
        Rails.logger.error("Timeout trying to complete the request for account: #{account_id} for domain: #{domain} exception: #{e.message}. \n params: #{remove_sensitive_data(params).inspect}")
        response_body = '{"result":"timeout"}'
        response_code = 408  # Timeout
        FsLogger.workflow("a:#{account_id}, domain:#{domain}, st: #{response_code}, msg: #{e.message}")
      rescue => e
        Rails.logger.error("Error during #{method.to_s}ing #{remote_url.to_s} for account: #{account_id} for domain: #{domain}. \n#{e.message}\n#{e.backtrace.join("\n")}")
        response_body = '{"result":"error"}'
        response_code = 400  # Bad Gateway
        FsLogger.workflow("a:#{account_id}, domain:#{domain}, st: #{response_code}, msg: #{e.message}")
      end
    rescue ProhibitedDomainError, InvalidUrlError, NetworkError, Liquid::SyntaxError, Liquid::FilterNotFound, Liquid::StandardError => e
      Rails.logger.error("Error while processing request for account: #{account_id} for domain: #{params[:domain]} #{remove_sensitive_data(params).inspect}. \n#{e.message}\n#{e.backtrace.join("\n")}")
      response_body = '{"result":"Invalid host"}'
      response_code = 400  # Bad Request, Socket Error, InvalidHost/ProhibitedHost, Invalid URL or path
      NewRelic::Agent.notice_error(e)
      FsLogger.workflow("a:#{account_id}, domain:#{params[:domain]}, st: #{response_code}, msg: #{e.message}")
    rescue => e
      Rails.logger.error("Error while processing proxy request for account: #{account_id} for domain: #{params[:domain]} #{remove_sensitive_data(params).inspect}. \n#{e.message}\n#{e.backtrace.join("\n")}")
      response_body = '{"result":"error"}'
      response_code = 500  # Internal server error
      NewRelic::Agent.notice_error(e)
      FsLogger.workflow("a:#{account_id}, domain:#{params[:domain]}, st: #{response_code}, msg: #{e.message}")
    end
    response_type = accept_type if response_type.blank?
    begin
      x_headers = {}
      if proxy_response.present?
        proxy_response.headers.map do |key, value|
          x_headers[key] = value if key.start_with?("x-")
        end
        if accept_type == "application/json" && !(response_type.start_with?("application/json") || response_type.start_with?("js"))
          response_body = proxy_response.parsed_response.to_json
          response_type = "application/json"
        end
      end
    rescue => e
     Rails.logger.error("Error while parsing remote response.")
    end
    return { text: response_body, content_type: response_type, status: response_code, 'x-headers' => x_headers }
  end

  HTTP_METHOD_TO_CLASS_MAPPING = {
            "get" => Net::HTTP::Get,
            "post" => Net::HTTP::Post,
            "put" => Net::HTTP::Put,
            "delete" => Net::HTTP::Delete,
            "patch" => Net::HTTP::Patch
        }

  HTTP_METHOD_TO_SYMBOL_MAPPING = {
    "get" => :get,
    "post" => :post
  }
      
  def verify_url(url_to_check, encode_url, is_redirect_url = false)
    begin
      url_to_check = URI::DEFAULT_PARSER.escape(url_to_check) if encode_url
      uri = URI.parse(url_to_check)
      ip_to_check = IPSocket::getaddress(uri.host)
    rescue URI::InvalidURIError => e
      raise InvalidUrlError, "#{e.message} - Invalid URI:#{url_to_check} provided"
    rescue SocketError => e
      raise NetworkError, "#{e.message} - not able to getaddress for #{url_to_check}"
    end
    PROHIBITED_ADDRESSES.each do |addr|
      if addr === ip_to_check
        raise ProhibitedDomainError, "Invalid local address: #{uri.host}"
      end
    end
    return if uri.query.nil? || $redis_integrations.smembers('INTEGRATION_WHITELISTED_DOMAINS').any? { |url| uri.host.include?(url) }
    uri_query = encode_url ? uri.query : URI::DEFAULT_PARSER.escape(uri.query) # encode only if it's not already encoded
    CGI::parse(uri_query).values.each do |param|
      if param[0] && param[0].scan(URI.regexp).length > 0
        raise InvalidUrlError, "Invalid redirect URI:#{url_to_check} (with nested redirect) provided" if is_redirect_url
        verify_url(param[0], false, true)
      end
    end
  end

  def valid_json?(data)
    begin
      JSON.parse(data)
      return true
    rescue JSON::ParserError => e
      return false
    end
  end

  def valid_xml?(data)
    begin
      Hash.from_xml(data)
      return true
    rescue Nokogiri::XML::SyntaxError => e
      return false
    end
  end

  def get_rest_url(params)
    params[:http_request_proxy] ? params[:http_request_proxy][:rest_url] : params[:rest_url]
  end

  def get_request_method(params)
    params[:http_request_proxy] ? params[:http_request_proxy][:method] : params[:method]
  end

  def account_id
    Account.current&.id
  end
end
