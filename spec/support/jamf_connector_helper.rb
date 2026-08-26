# frozen_string_literal: true
module JamfConnectorHelper
  SERVICE_CONFIGS = Psych.load_file(Rails.root.join('config/service_configs.yml'))[Rails.env]['service_configs'].deep_symbolize_keys!

  def jamf_discovery_payload(args = {})
    device_payload(args).merge(
      OperatingSystem: operating_system_payload,
      department: args[:department] || '',
      ComputerInfo: computer_info_payload,
      Softwares: softwares_payload
    ).with_indifferent_access
  end

  def auth_token
    token = SERVICE_CONFIGS[:oauth2_callback]
    jwt_token = JWT.encode({iss: :oauth2_callback, exp: 2.days.from_now.to_i, iat: Time.now.to_i}, token)
    "Token #{jwt_token}"
  end

  private

  def bearer_token_response
    {  text: {
         token: 'eyJhbGciOiJIUzI1NiJ9.eyJhdXRoZW50aWNhdGVkLWFwcCI6IkdFTkVSSUMiLCJhdXRoZW50aWNhdGlvbi10eXBlIjoiSlNTIiwiZ3JvdXBzIjpbXSwic3ViamVjdC10eXBlIjoiSlNTX1VTRVJfSUQiLCJ0b2tlbi11dWlkIjoiMzdiODg4YmItOGM1OS00NzNlLWE0NWItYmI2YmNiNjc2YmNmIiwibGRhcC1zZXJ2ZXItaWQiOi0xLCJzdWIiOiIxIiwiZXhwIjoxNzA4NTAyNDAwfQ.9LjnAi71s1EivBPk2OuKg3WJzrX-i9fj14EEOLQhiBI',
         expires: Time.now.utc + 20.minutes
       }.to_json
    }
  end

  def bearer_token_redis_key(account_id)
    Itil::RedisKeys::JAMF_AUTH_TOKEN % {account_id: account.id}
  end

  def device_payload(args)
    {
      Device: {
        name: args[:name] || "John's Mac",
        type: 'Laptop',
        asset_tag: args[:asset_tag] || '',
        serial_number: args[:serial_number],
        model: 'Apple 15-inch Retina MacBook Pro (Mid 2015)',
        location: 'Sp infocity',
        last_audit_time: Time.now.utc,
        user: args[:user] || '',
        mac_address: '64:5A:ED:E8:D0:BD',
        uuid: 'E003DEE0-B1B3-5E97-80CC-6F884BE7BCFC'
      }
    }
  end

  def operating_system_payload
    {
      os: 'Mac OS X',
      os_version: '10.14.2',
      os_service_pack: '18C54'
    }
  end

  def computer_info_payload
    {
      bios: '187.0.0.0.0',
      total_physical_memory: '16',
      ip_address: '192.168.51.63',
      fqdnDomain: 'freshworks.int',
      no_of_cores: 4,
      cpu_speed: '2',
      disk_space: 251
    }
  end

  def softwares_payload
    {
      applications: [
        { softwareName: 'Activity Monitor', softwareVersion: '10.14', softwareLocation: '/Applications/Utilities/Activity Monitor.app' },
        { softwareName: 'AirPort Utility', softwareVersion: '6.3.9', softwareLocation: '/Applications/Utilities/AirPort Utility.app' },
        { softwareName: 'Android Studio', softwareVersion: '3.3', softwareLocation: '/Applications/Android Studio.app' },
        { softwareName: 'App Store', softwareVersion: '3.0', softwareLocation: '/Applications/App Store.app' },
        { softwareName: 'Audio MIDI Setup', softwareVersion: '3.3', softwareLocation: '/Applications/Utilities/Audio MIDI Setup.app' }
      ]
    }
  end
end
