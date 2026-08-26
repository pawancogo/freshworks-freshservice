module Fdadmin
  module ApiCallsToInternalTools

  Response = Struct.new(:code)

  def self.make_api_request_to_internal_tools(request_type,url_params,path_key,domain=nil)
    domain = @domain if @domain
    options = Hash.new
    options[:timeout] = 30
    options[:headers] = {"Accept" => "application/json", "Content-Type" => "application/json" }
    url_params.delete(:digest)
    url_params[:digest] = generate_md5_digest_params(url_params)
    options[:query] = url_params
    req_type = Fdadmin::ApiCallConstants::HTTP_METHOD_TO_CLASS_MAPPING[request_type]
    if Rails.env == "development"
      request_url = "http://#{domain}#{API_CONFIG_TOOLS[path_key]}"
    else
      request_url = "https://#{domain}#{API_CONFIG_TOOLS[path_key]}"
    end
    request = HTTParty::Request.new(req_type, request_url, options)
    begin
      response = request.perform
    rescue => e
      response = Response.new(503)
      NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Error while performing api call to supreme : #{request_url}"}})
    end
    response
  end

  def self.generate_md5_digest_params(url_params)
    payload = +""
    url_params.each do |key , value |
      payload << "#{key}#{value.to_s}"
    end
    payload = payload.chars.sort.join
    sha_signature = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), determine_api_key_supreme, payload)
    sha_signature
  end

  def self.determine_api_key_supreme
    AdminApiConfig["secret_key"] 
  end

  end
end