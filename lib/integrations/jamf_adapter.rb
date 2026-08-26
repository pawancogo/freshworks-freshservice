# frozen_string_literal: true
module Integrations
  class JamfAdapter
    JAMF_TYPES = {
      computers: 'computers',
      mobile_devices: 'mobile_devices'
    }

    JAMF_API = {
      fetch_computers: {
        content_type: 'application/json',
        http_method: 'get',
        rest_url: 'JSSResource/computers'
      },
      fetch_mobile_devices: {
        content_type: 'application/json',
        http_method: 'get',
        rest_url: 'JSSResource/mobiledevices'
      },
      update_computers: {
        content_type: 'application/json',
        http_method: 'get',
        rest_url: 'JSSResource/computers/id/%{rest_url_param}'
      },
      update_mobile_devices: {
        content_type: 'application/json',
        http_method: 'get',
        rest_url: 'JSSResource/mobiledevices/id/%{rest_url_param}'
      },
      fetch_paginated_computers: {
        content_type: 'application/json',
        http_method: 'get',
        rest_url: '/api/v1/computers-inventory?page=0&page-size=1'
      },
      fetch_paginated_mobile_devices: {
        content_type: 'application/json',
        http_method: 'get',
        rest_url: '/api/v2/mobile-devices?page=0&page-size=1'
      }
    }

    PRODUCT_INFO = 'Freshservice/1.0'

    def initialize(credential = nil, credential_id = nil, overwrite_user_and_department = false)
      @account = Account.current
      @overwrite_user_and_department = overwrite_user_and_department
      @credential = credential || Account.current.itil_credentials.active_credentials.find_by(id: credential_id)
      RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::JAMF_AUTHOR]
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
        Rails.logger.error("Serial Number is Blank for device. Name: #{device.dig('general', 'name')} Account_id: #{@account.id}") and return if item.dig('Device', 'serial_number').blank?
        Cmdb::Client::DiscoveryHandler.new({current_account: @account, discovery_data: item, jamf_discovery: self}).process_data
      rescue => error
        Rails.logger.error "Jamf Error: Device id: #{device['id']}. #{error}"
      end
    end

    def overwrite_user?
      @overwrite_user_and_department
    end

    def get_jamf_error(response)
      if response[:status] == 400
        :syntax
      elsif response[:status] == 401 && response[:text].include?('authentication')
        :authenticate
      elsif [403, 404, 502].include?(response[:status])
        :domain
      elsif response[:status] == 409
        :conflict
      else
        :default
      end
    end

    def check_jamf_status
      JAMF_TYPES.each do |type, value|
        api_call = "fetch_paginated_#{value}".to_sym
        response = get_jamf_response(type, api_call)
        return { error: get_jamf_error(response), status: response[:status] } if(response[:status] != 200)
      end

      { success: true, status: 200 }
    end

    private

    def get_jamf_response(type, api_call = nil, custom_params = {})
      begin
        params = construct_params(api_call, custom_params)
        HttpRequestProxy.new.fetch_using_req_params(params, {})
      rescue => e
        Rails.logger.error("Error while calling the Jamf Pro for the account: #{@account.id}, type: #{type}, exception: #{e.backtrace[0..3].join("\n")}")
      end
    end

    def construct_params(api_call, custom_params)
      rest_url = JAMF_API[api_call][:rest_url] % custom_params

      {
        domain: @credential.credential_data['credentials']['token_url'].gsub('/api/oauth/token', ''),
        oauth_token: @credential.access_token,
        ssl_enabled: true,
        content_type: JAMF_API[api_call][:content_type],
        method: JAMF_API[api_call][:http_method],
        rest_url: rest_url,
        jamf_integration: true
      }
    end

    def generate_hash(type, device)
      begin
        parsed_asset_hash = {
          'Device' => {
            'name' => device.dig('general', 'name'),
            'type' => device_type(type, device),
            'asset_tag' => device.dig('general', 'asset_tag'),
            'serial_number' => device.dig('general', 'serial_number'),
            'model' => device_model(type, device),
            'location' => "#{device['location']['building']} #{device['location']['room']}",
            'last_audit_time' => Time.zone.now,
            'user' => device['location']['email_address'],
            'mac_address' => device_mac_address(type, device),
            'uuid' => device['general']['udid'],
          },
          'OperatingSystem' => {
            'os' => device_os(type, device),
            'os_version' => device_os_version(type, device),
            'os_service_pack' => device_os_service_pack(type, device)
          },
          'department' => device['location']['department']
        }

        acquisition_date(parsed_asset_hash, device)
        warranty_expiry_date(parsed_asset_hash, device)
        device_cost(parsed_asset_hash, device)

        if type == JAMF_TYPES[:computers]
          parsed_asset_hash.merge!(unique_computer_fields(device))
          parsed_asset_hash.merge!(software_hash(device))
        elsif type == JAMF_TYPES[:mobile_devices]
          parsed_asset_hash.merge!(unique_mobile_fields(device))
        end

        parsed_asset_hash
      rescue => e
        Rails.logger.error("Error while parsing Jamf device for the account: #{@account.id}, type: #{type}, exception: #{e.backtrace[0..3].join("\n")}, device: #{device.inspect}")
      end
    end

    def unique_mobile_fields(device)
      {
        'Mobile' => {
          'total_physical_memory' => "#{ device.dig('general', 'capacity_mb').to_i / 1024 }",
          'imei' => device.dig('network', 'imei')
        }
      }
    end

    def unique_computer_fields(device)
      {
        'ComputerInfo' => {
          'bios' => device.dig('hardware', 'boot_rom'),
          'total_physical_memory' => "#{ device.dig('hardware', 'total_ram_mb').to_i / 1024 }",
          'ip_address' => device.dig('hardware', 'last_reported_ip'),
          'fqdnDomain' => device.dig('hardware', 'active_directory_status'),
          'no_of_cores' => device.dig('hardware', 'number_cores'),
          'cpu_speed' => "#{ device.dig('hardware', 'processor_speed_mhz').to_i / 1024 }",
          'disk_space' => total_disk_space(device)
        }
      }
    end

    def total_disk_space(device)
      disk_space = 0
      device.dig('hardware', 'storage').each do |storage|
        disk_space += storage['drive_capacity_mb']
      end
      disk_space / 1024
    end

    def software_hash(device)
      application_list = device.dig('software', 'applications')
      application_list = application_list.map do |h|
        {
          "softwareName" => h['name'].chomp('.app'),
          "softwareVersion" => h['version'] ? h['version'] : '',
          "softwareLocation" => h['path'] ? h['path'] : ''
        }
      end

      {
        "Softwares" => {
          "applications" => application_list
        }
      }
    end

    def device_type(type, device)
      if type == JAMF_TYPES[:mobile_devices]
        model = device.dig('general', 'model')
        return 'Tablet' if model.present? && 'ipad'.in?(model.downcase)
        'Mobile'
      else
        model = device.dig('hardware', 'model')
        return 'Laptop' if model.present? && 'macbook'.in?(model.downcase)
        'Desktop'
      end
    end

    def device_model(type, device)
      return device.dig('general', 'model') if type == JAMF_TYPES[:mobile_devices]
      "#{device.dig('hardware', 'make')} #{device.dig('hardware', 'model')}"
    end

    def device_mac_address(type, device)
      return device.dig('general', 'mac_address') if type == JAMF_TYPES[:computers]
      nil
    end

    def device_os(type, device)
      return device.dig('general', 'os_type') if type == JAMF_TYPES[:mobile_devices]
      device.dig('hardware', 'os_name')
    end

    def device_os_version(type, device)
      return device.dig('general', 'os_version') if type == JAMF_TYPES[:mobile_devices]
      device.dig('hardware', 'os_version')
    end

    def device_os_service_pack(type, device)
      return device.dig('hardware', 'service_pack').presence || device.dig('hardware', 'os_build') if type == JAMF_TYPES[:computers]
      nil
    end

    def acquisition_date(parsed_asset_hash, device)
      begin
        po_date_utc = device.dig('purchasing', 'po_date_utc')
        parsed_asset_hash['Device']['acquisition_date'] = DateTime.parse(po_date_utc) if po_date_utc.present?
      rescue => error
        Rails.logger.error "Error parsing acquisition_date from Jamf #{error}"
      end
    end

    def warranty_expiry_date(parsed_asset_hash, device)
      begin
        warranty_expires_utc = device.dig('purchasing', 'warranty_expires_utc')
        parsed_asset_hash['Device']['warranty_expiry_date'] = DateTime.parse(warranty_expires_utc) if warranty_expires_utc.present?
      rescue => error
        Rails.logger.error "Error parsing warranty_expiry_date from Jamf #{error}"
      end
    end

    def device_cost(parsed_asset_hash, device)
      purchase_price = device.dig('purchasing', 'purchase_price')
      parsed_asset_hash['Device']['cost'] = purchase_price.to_i if purchase_price.present?
    end
  end
end
