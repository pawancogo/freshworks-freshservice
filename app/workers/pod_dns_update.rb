class PodDnsUpdate < BaseWorker

  class CloudflareError < StandardError
    attr_reader :response

    def initialize(message, response)
      @response = response
      super(message)
    end
  end

  DNS_CONFIG = YAML.load_file(File.join(Rails.root, 'config', 'pod_dns_config.yml'))

  CF_CONFIG = YAML.load_file(Rails.root.join('config/cloudflare.yml')).symbolize_keys

  sidekiq_options queue: :fs_bot, retry: 3, backtrace: true, failures: :exhausted

  TARGET_ACTIONS = [ :cname_attributes, :alias_attributes, :mx_attributes, :txt_attributes]

  # Used to decide which CNAME value to use in record deletion
  # when cname is passed we will try to delete record with pod specific cname value
  # when cf_cname is passed we will try to delete record with pod specific cloudflare cname value
  # By default we try deletion with cname and when it fails with invalid change batch, we try with cf_cname
  CNAME_KEY = {
    cf_cname: 1,
    cname: 0
  }

  sidekiq_retries_exhausted do |msg, ex|
    sidekiq_retries_exhausted(msg, ex)
  end

  def perform(request_parameters)
    case request_parameters[:target_method]&.to_sym
    when :delete_cf_record
      delete_cloudflare_record(request_parameters[:domain_name])
    when nil
      map_cname_to_domain(request_parameters)
    else
      remove_from_global_pod(request_parameters)
    end
  end

  private

  def remove_from_global_pod(request_parameters)
    Fdadmin::ApiCalls.connect_main_pod(request_parameters)
  end

  def map_cname_to_domain(domain_config)
    handle_cloudflare_record(domain_config) if BaseRedis.key_exists?(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE)
    retries ||= 0
    @hosted_zone_id = CloudAdapter::Dns.get_dns_zone_id(PodConfig['GLOBAL_REGION'], "#{AppConfig['base_domain'][Rails.env]}.")
    begin
      route53_api_operations(domain_config)
    rescue CloudWrapper::Dns::ThrottlingException
      sleep 3
      retry if (retries += 1) < 3
    end
  end

  def route53_api_operations(domain_config)
    begin
      CloudAdapter::Dns.change_resource_record_sets(PodConfig['GLOBAL_REGION'], {
        hosted_zone_id: @hosted_zone_id,
        change_batch: {
          changes: handle_dns_action(domain_config, :cname_attributes)
        }
      })
    rescue CloudWrapper::Dns::InvalidChangeBatch => e
      raise e if domain_config[:action] == "UPSERT"
      TARGET_ACTIONS.each do |target_action|
        CloudAdapter::Dns.change_resource_record_sets(PodConfig['GLOBAL_REGION'], {
          hosted_zone_id: @hosted_zone_id,
          change_batch: {
            changes: handle_dns_action(domain_config, target_action, CNAME_KEY[:cf_cname])
          }
        })
      end
    end
  end

  def cname_attributes(domain_config, cf_cname)
    ttl_value = (cf_cname == CNAME_KEY[:cf_cname]) ? DNS_CONFIG[:CNAME_CF][:ttl] : DNS_CONFIG[:CNAME][:ttl]
    cname_value = (cf_cname == CNAME_KEY[:cf_cname]) ? DNS_CONFIG[:CNAME_CF][:value] : DNS_CONFIG[:CNAME][:value]
    return { 
      action: domain_config[:action],
      resource_record_set: {
        name: domain_config[:domain_name],
        type: "CNAME",
        ttl: ttl_value,
        resource_records: [
          {
              value: cname_value
          },
        ]
      }
    }
  end

  def alias_attributes(domain_config, cf_cname)
    return { 
      :action => domain_config[:action],
      :resource_record_set => {
        :name => domain_config[:domain_name],
        :type => "A",
        :alias_target => {
          :hosted_zone_id => DNS_CONFIG[:hosted_zone_id],
          :dns_name => DNS_CONFIG[:ALIAS][:dns_name],
          :evaluate_target_health => false
        }
      }
    }
  end

  def mx_attributes(domain_config, cf_cname)
    return {
      :action => domain_config[:action],
      :resource_record_set => {
        :name => domain_config[:domain_name],
        :type => "MX",
        :ttl => DNS_CONFIG[:MX][:ttl],
        :resource_records => [{
          :value => DNS_CONFIG[:MX][:value]
        }],
      }
    }
  end

  def txt_attributes(domain_config, cf_cname)
    return {
      :action => domain_config[:action],
      :resource_record_set => {
        :name => domain_config[:domain_name],
        :type => "TXT",
        :ttl => DNS_CONFIG[:TXT][:ttl],
        :resource_records => [{
          :value => DNS_CONFIG[:TXT][:value]
        }]
      }
    }
  end

  def handle_dns_action(domain_config, target_action, cf_cname = CNAME_KEY[:cname])
    cf_cname = CNAME_KEY[:cf_cname] if BaseRedis.key_exists?(Redis::RedisKeys::NEW_SIGNUP_IN_CLOUDFLARE)
    if domain_config[:action].eql?('UPDATE')
      return [send(target_action, domain_config.merge(action: 'CREATE'), cf_cname),
       send(target_action, domain_config.merge(action: 'DELETE', domain_name: domain_config[:old_domain]), cf_cname)]
     else 
      return [send(target_action, domain_config, cf_cname)]
    end
  end

  def handle_cloudflare_record(domain_config)
    case domain_config[:action]
    when "UPSERT"
      create_cloudflare_record(domain_config[:domain_name]) unless domain_config[:skip_cf_create]
      create_regional_hostname(domain_config[:domain_name]) if PodConfig['CURRENT_REGION'].eql?("eu-central-1")
    when "DELETE"
      delete_cloudflare_record(domain_config[:domain_name])
      delete_regional_hostname(domain_config[:domain_name]) if PodConfig['CURRENT_REGION'].eql?("eu-central-1")
    when "UPDATE"
      create_cloudflare_record(domain_config[:domain_name]) unless domain_config[:skip_cf_create]
      create_regional_hostname(domain_config[:domain_name]) if PodConfig['CURRENT_REGION'].eql?("eu-central-1")
      delete_cloudflare_record(domain_config[:old_domain])
      delete_regional_hostname(domain_config[:old_domain]) if PodConfig['CURRENT_REGION'].eql?("eu-central-1")
    end
  end

  def create_cloudflare_record(domain_name)
    begin
      payload = {
        content: CF_CONFIG[:record_value],
        name: domain_name,
        proxied: true,
        type: "CNAME",
        ttl: 60
      }
      response = make_api_request_to_cloudflare(:post, payload, "/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records")
      if response.code != 200
        Rails.logger.info "Error in creating cloudflare record, response received - #{response.inspect}"
        raise "Cloudflare Creation error"
      end
    rescue => ex
      error = CloudflareError.new(ex.message, response)
      error.set_backtrace(ex.backtrace)
      Rails.logger.info "Error in creating cloudflare record: #{error.message}"
      NewRelic::Agent.notice_error(error)
      raise error
    end
  end

  def delete_cloudflare_record(domain_name)
    begin
      record_id = fetch_cloudflare_record(domain_name)
      return if record_id.nil?
      response = make_api_request_to_cloudflare(:delete, {}, "/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records/#{record_id}")
      if response.code != 200
        Rails.logger.info "Error in deleting cloudflare record, response received - #{response.inspect}"
        raise "Cloudflare Creation error"
      end
    rescue => e
      Rails.logger.info "Error while deleting cloudflare record, error is #{e.inspect}"
      NewRelic::Agent.notice_error(e)
      raise e
    end
  end

  def create_regional_hostname(domain_name)
    begin
      payload = {
        hostname: domain_name,
        region_key: "eu"
      }
      response = make_api_request_to_cloudflare(:post, payload, "/client/v4/zones/#{CF_CONFIG[:zone_id]}/addressing/regional_hostnames")
      if response.code != 200
        Rails.logger.info "Error in creating regional hostname, response received - #{response.inspect}"
        raise "Cloudflare Creation error"
      end
    rescue => e
      Rails.logger.info "Error while creating regional hostname in cloudflare, error is #{e.inspect}"
      NewRelic::Agent.notice_error(e)
      raise e
    end
  end

  def delete_regional_hostname(domain_name)
    begin
      response = make_api_request_to_cloudflare(:delete, {}, "/client/v4/zones/#{CF_CONFIG[:zone_id]}/addressing/regional_hostnames/#{domain_name}")
      Rails.logger.info "Error in deleting regional hostname, response received - #{response.inspect}" if response.code != 200
    rescue => e
      Rails.logger.info "Error in deleting regional hostname, error is #{e.inspect}"
      NewRelic::Agent.notice_error(e)
    end
  end

  def fetch_cloudflare_record(domain_name)
    begin
      response = make_api_request_to_cloudflare(:get, {}, "/client/v4/zones/#{CF_CONFIG[:zone_id]}/dns_records?name=#{domain_name}&type=CNAME")
      return nil unless response.code == 200
      response = response.parsed_response
      return response["result"].first["id"] if response["success"] && response["result"].present?
      nil
    rescue => e
      Rails.logger.info "Error while fetching record from cloudflare, error is #{e.inspect}"
      NewRelic::Agent.notice_error(e)
    end
  end

  def self.sidekiq_retries_exhausted(msg, exp)
    notify_on_retries_exhausted('PodDnsUpdate retries exhausted', msg['args'].inspect)
  end

  def make_api_request_to_cloudflare(request_type, params, path)
    domain = CF_CONFIG[:api_domain]
    options = {}
    options[:timeout] = 10
    options[:headers] = { "Accept": "application/json", "Content-Type": "application/json", "X-Auth-Email": CF_CONFIG[:email], "X-Auth-Key": CF_CONFIG[:auth_key] }
    options[:body] = params.to_json
    req_type = Fdadmin::ApiCallConstants::HTTP_METHOD_TO_CLASS_MAPPING[request_type]
    request_url = "https://#{domain}#{path}"
    request = HTTParty::Request.new(req_type, request_url, options)
    begin
      response = request.perform
    rescue => e
      Rails.logger.info("Error while making request to Cloudflare - #{request_url} error: #{e.message}")
    end
    response
  end
  
end
