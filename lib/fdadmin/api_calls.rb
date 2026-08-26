# frozen_string_literal: true
module Fdadmin
  module ApiCalls

  include Fdadmin::ApiCallConstants
    
  def connect_main_pod(request_parameters)
    make_api_request_to_global(
      :post,
      request_parameters,
      PodConfig['pod_paths']['pod_endpoint'],
      pod_url(PodConfig['GLOBAL_REGION']))
  end

  def connect_regional_pod(request_parameters, region, type, path)
    make_api_request_to_global(
      type,
      request_parameters,
      path,
      pod_url(region))
  end

  # can we refactor this to make domain a constant?
  def self.make_api_request_to_global(request_type,url_params,path_key,domain)
    options = Hash.new
    options[:timeout] = AdminApiConfig['timeout']
    options[:headers] = {"Accept" => AdminApiConfig['accept'], "Content-Type" => AdminApiConfig['content_type'] }
    url_params.delete(:digest)
    url_params[:digest] = generate_md5_digest(url_params)
    options[:query] = url_params
    req_type = HTTP_METHOD_TO_CLASS_MAPPING[request_type]
    if Rails.env.development?
      request_url = "http://#{domain}:3000#{path_key}"
    else
      Rails.logger.info "!!!Freshops Domain - #{domain} !!!"
      request_url = "http://#{domain}#{path_key}"
    end
    request = HTTParty::Request.new(req_type, request_url, options)
    begin
      response = request.perform
    rescue => e
      NewRelic::Agent.notice_error(e,{:description => "POD api call failed :#{url_params}"})
      raise e
    end
    response
  end

  def generate_md5_digest(url_params)
    OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), Fdadmin::Authenticator.get_secret_key, Fdadmin::ApiCalls.construct_digest_payload(url_params))
  end

  def generate_mkp_md5_digest(url_params)
    OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), Fdadmin::Authenticator.get_mkp_secret_key, Fdadmin::ApiCalls.construct_digest_payload(url_params))
  end

  def generate_kairos_md5_digest(url_params)
    OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), Fdadmin::Authenticator.get_kairos_secret_key, Fdadmin::ApiCalls.construct_digest_payload(url_params))
  end

  def self.construct_digest_payload(url_params)
    payload = +""
    url_params.each do |key , value |
      payload << "#{key}#{ActiveSupport::Cache.expand_cache_key(value)}"
    end
    payload.chars.sort.join
  end

  def non_global_pods?
    PodConfig['CURRENT_POD'] != PodConfig['GLOBAL_POD']
  end

  def pod_url(region)
    subdomain = AppConfig[:freshops_subdomain]["pod#{region.gsub('-', '')}"]
    return "#{subdomain}.#{AppConfig['base_domain'][Rails.env]}" if Rails.env.development? || BaseRedis.key_exists?(Redis::RedisKeys::FRESHOPS_PUBLIC_ENDPOINT)
    "#{subdomain}.#{AppConfig[:private_endpoint][:subdomain]}.#{region}.#{AppConfig[:private_endpoint][:domain]}"
  end

  module_function :connect_main_pod, :generate_md5_digest, :generate_kairos_md5_digest, :generate_mkp_md5_digest, :non_global_pods?, :connect_regional_pod, :pod_url

  end
end