class Integrations::JamfConnector

  JAMF_TYPES = {
    computers: 'computers',
    mobile_devices: 'mobile_devices',
    webhooks: 'webhooks'
  }
  WEBHOOK_EVENTS = [
    {event: "ComputerInventoryCompleted", name: "FS_COMP_UPDATE"},
    {event: "MobileDeviceCheckIn", name: "FS_DEV_UPDATE"}
  ]
  JAMF_API = {
    fetch_computers: {
      content_type: "application/json",
      http_method: "get",
      rest_url: "JSSResource/computers"
    },
    fetch_mobile_devices: {
      content_type: "application/json",
      http_method: "get",
      rest_url: "JSSResource/mobiledevices"
    },
    update_computers: {
      content_type: "application/json",
      http_method: "get",
      rest_url: "JSSResource/computers/id/%{rest_url_param}"
    },
    update_mobile_devices: {
      content_type: "application/json",
      http_method: "get",
      rest_url: "JSSResource/mobiledevices/id/%{rest_url_param}"
    },
    fetch_webhooks:{
      content_type: "application/json",
      http_method: "get",
      rest_url: "JSSResource/webhooks"
    },
    create_webhook: {
      content_type: "text/xml",
      http_method: "post",
      rest_url: "JSSResource/webhooks/id/0"
    },
    remove_webhook: {
      content_type: "application/json",
      http_method: "delete",
      rest_url: "JSSResource/webhooks/name/%{rest_url_param}"
    },
    fetch_bearer_token: {
      content_type: "application/json",
      http_method: "post",
      rest_url: "api/v1/auth/token"
    }
  }

  def initialize(installed_app)
    @installed_app = installed_app
    @account = installed_app.account
		RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[self.class.to_s]
	end

	def fetch_devices(type)
    begin
      api_call = "fetch_#{type}".to_sym
      response = get_jamf_response(type, api_call)
      devices = JSON.parse(response[:text])[type]
      devices
    rescue => error
      Rails.logger.error "Jamf Fetch Error (#{type}). #{error}"
    end
	end

  def update_device(type, device)
    begin
      api_call = "update_#{type}".to_sym
      response = get_jamf_response(type, api_call, {rest_url_param: device['id']})
      response_device = JSON.parse(response[:text])[type.singularize]
      item = generate_hash(type, response_device)
      if item['Device']['serial_number'].blank?
        Rails.logger.error("Serial Number is Blank for device. Name: #{device['general']['name']} Account_id: #{@account.id}")
        return
      end
      Cmdb::Client::DiscoveryHandler.new({current_account: @account, discovery_data: item, jamf_discovery: self}).process_data
    rescue => error
      Rails.logger.error "Jamf Error: Device id: #{device['id']}. #{error}"
    end
  end

  def create_webhooks
    begin
      WEBHOOK_EVENTS.each do |webhook|
        custom_params = webhook_params(webhook[:event], webhook[:name])
        response = get_jamf_response(JAMF_TYPES[:webhooks], :create_webhook, custom_params)
      end
    rescue => error
      Rails.logger.error "Jamf Error: Error in creating webhook. #{error}"
    end
  end

  def remove_webhooks
    begin
      WEBHOOK_EVENTS.each do |webhook|
        response = get_jamf_response(JAMF_TYPES[:webhooks], :remove_webhook, {rest_url_param: webhook[:name]})
      end
    rescue => error
      Rails.logger.error "Jamf Error: Error in creating webhook. #{error}"
    end
  end

  def overwrite_user?
    @installed_app.configs[:inputs]['user_update'] == '1' ? true : false
  end

  def get_jamf_error(response)
    if response[:status] == 401 && response[:text].include?('authentication')
      :authenticate
    elsif response[:status] == 403 || response[:status] == 404 || response[:status] == 502
      :domain
    elsif response[:status] == 400
      :syntax
    elsif response[:status] == 409
      :conflict
    else
      :default
    end
  end

  def check_jamf_status
    JAMF_TYPES.each do |type, value|
      api_call = "fetch_#{value}".to_sym
      response = get_jamf_response(type, api_call)
      return {:error => get_jamf_error(response), :status => response[:status]} if(response[:status] != 200)  
    end
    {:success => true, :status => 200}
  end

	private

  def get_jamf_response(type, api_call = nil, custom_params = {})
    begin
      params = construct_params(api_call, custom_params)
      req_params = api_call.eql?(:fetch_bearer_token) ? {} : { auth_header: "Bearer #{get_bearer_token}" }
      HttpRequestProxy.new.fetch_using_req_params(params, req_params)
    rescue => error
      @installed_app.configs[:sync_status] = :error
      @installed_app.configs[:error] = get_jamf_error({status: 500})
      @installed_app.save
      Rails.logger.error "Jamf Device fetch Error. #{error}"
    end
  end

  def webhook_params(event, name)
    params = {}
    url = "#{@account.url_protocol}://#{@account.host}/integrations/adapter/jamf?auth_key=#{@installed_app.generate_jwt_token}"
    params[:body] = "<?xml version='1.0' encoding='UTF-8'?>
                      <webhook>
                        <id>0</id>
                        <name>#{name}</name>
                        <enabled>true</enabled>
                        <url>#{url}</url>
                        <content_type>application/json</content_type>
                        <event>#{event}</event>
                      </webhook>"
    params
  end

  def construct_params(api_call, custom_params)
    rest_url = JAMF_API[api_call][:rest_url] % custom_params
    params = {
      domain: @installed_app.configs[:inputs]['domain'],
      ssl_enabled: true,
      content_type: JAMF_API[api_call][:content_type],
      method: JAMF_API[api_call][:http_method],
      rest_url: rest_url
    }
    params.merge!(custom_params) if [:create_webhook, :fetch_bearer_token].include?(api_call)
    params
  end

  def generate_hash(type, device)
    begin
      parsed_asset_hash = {
        'Device' => {
          'name' => device['general']['name'],
          'type' => get_device_ci(type,device),
          'asset_tag' => device['general']['asset_tag'],
          'serial_number' => device['general']['serial_number'],
          'model' =>get_device_model(type, device),
          'location' => "#{device['location']['building']} #{device['location']['room']}",
          'last_audit_time' => Time.zone.now,
          'user' => device['location']['email_address'],
          'mac_address' => get_device_mac(type, device),
          'uuid' => device['general']['udid'],
        },
        'OperatingSystem' => {
          'os' => get_device_os(type,device),
          'os_version' => get_device_os_version(type,device),
          'os_service_pack' => get_device_os_service_pack(type,device)
        },
        'department' => device['location']['department']
      }
      if type == JAMF_TYPES[:computers]
        parsed_asset_hash.merge!(unique_computer_fields(device))
        parsed_asset_hash.merge!(software_hash(device))
      elsif type == JAMF_TYPES[:mobile_devices]
        parsed_asset_hash.merge!(unique_mobile_fields(device)) 
      end
      begin
        parsed_asset_hash['Device']['acquisition_date'] = DateTime.parse(device['purchasing']['po_date_utc']) unless device['purchasing']['po_date_utc'].blank? 
        parsed_asset_hash['Device']['warranty_expiry_date'] = DateTime.parse(device['purchasing']['warranty_expires_utc']) unless device['purchasing']['warranty_expires_utc'].blank?
      rescue => error
        Rails.logger.error "Error parsing date from Jamf #{error}"
      end
      parsed_asset_hash['Device']['cost'] = device['purchasing']['purchase_price'].to_i unless device['purchasing']['purchase_price'].blank?
      parsed_asset_hash
    rescue => error
        Rails.logger.error "Error while parsing Jamf device (#{type}). #{error}"
    end
  end

  def unique_mobile_fields(device)
    mobile_hash = {
      'Mobile' => {
        'total_physical_memory' => "#{device['general']['capacity_mb'].to_i/1024}",
        'imei' => device['network']['imei']
      }
    }
    mobile_hash
  end

  def unique_computer_fields(device)
    computer_hash = {
      'ComputerInfo' => {
        'bios' => device['hardware']['boot_rom'],
        'total_physical_memory' => "#{device['hardware']['total_ram_mb'].to_i/1024}",
        'ip_address' => device['general']['last_reported_ip'],
        'fqdnDomain' => device['hardware']['active_directory_status'],
        'no_of_cores' => device['hardware']['number_cores'],
        'cpu_speed' => "#{device['hardware']['processor_speed_mhz'].to_i/1024}",
        'disk_space' => total_disk_space(device)
      }
    }
  end

  def software_hash(device)
    application_list = device['software']['applications']
    application_list = application_list.map { |h| {"softwareName" => h['name'].chomp('.app'), "softwareVersion" => h['version'] ? h['version'] : '', "softwareLocation" => h['path'] ? h['path'] : ''} }
    software_hash = {
      "Softwares" => {
        "applications" => application_list
      }
    }
    software_hash
  end

  def total_disk_space(device)
    disk_space = 0
    device['hardware']['storage'].each do |storage|
      disk_space += storage['drive_capacity_mb']
    end
    disk_space/1024
  end

  def get_device_ci(type,device)
    if type == JAMF_TYPES[:mobile_devices]
      return 'Tablet' if 'ipad'.in?(device['general']['model'].downcase)
      'Mobile'
    else
      return 'Laptop' if 'macbook'.in?(device['hardware']['model'].downcase)
      'Desktop'
    end
  end

  def get_device_model(type, device)
    return device['general']['model'] if type == JAMF_TYPES[:mobile_devices]
    "#{device['hardware']['make']} #{device['hardware']['model']}"
  end

  def get_device_mac(type, device)
    return device['general']['mac_address'] if type == JAMF_TYPES[:computers]
    nil
  end

  def get_device_os(type, device)
    return device['general']['os_type'] if type == JAMF_TYPES[:mobile_devices]
    device['hardware']['os_name']
  end

  def get_device_os_version(type, device)
    return device['general']['os_version'] if type == JAMF_TYPES[:mobile_devices]
    device['hardware']['os_version']
  end

  def get_device_os_service_pack(type, device)
    return device['hardware']['service_pack'].presence || device['hardware']['os_build'] if type == JAMF_TYPES[:computers]
    nil
  end

  def get_bearer_token
    bearer_token_from_redis || generate_bearer_token
  end

  def bearer_token_from_redis
    BaseRedis.get_key(auth_token_key)
  end

  def generate_bearer_token
    token = nil
    username = @installed_app.configs[:inputs]['username']
    password = @installed_app.configsdecrypt_password
    begin
      response = get_jamf_response('fetch_bearer_token', :fetch_bearer_token, {username: username, password: password})
      parsed_response = JSON.parse(response[:text])
      token = parsed_response['token']
      set_token_in_redis(token, parsed_response['expires'])
    rescue => err
      Rails.logger.error "Error while generating bearer token for account #{Account.current.id} : #{err}"
    end
    token
  end

  def set_token_in_redis(token, expires_in)
    expiry = (Time.parse(expires_in).utc - 1.minute).to_i - Time.now.utc.to_i
    BaseRedis.set_key_and_expiry(auth_token_key, token, expiry)
  end

  def auth_token_key
    Itil::RedisKeys::JAMF_AUTH_TOKEN % {account_id: Account.current.id}
  end
end
