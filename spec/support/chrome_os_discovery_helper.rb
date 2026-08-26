# frozen_string_literal: true
module ChromeOsDiscoveryHelper
  def chrome_discovery_payload(args = {})
    begin
      discovered_hash = {
        'type' => 'Laptop',
        'serialNumber' => args[:serial_number] || '23H54Q2',
        'model' => 'Dell Chromebook 11 (3180)',
        'lastEnrollmentTime' => DateTime.parse('2018-06-27T04:02:22.687Z').to_s,
        'deviceId' => "Device ID: RAND0MDEV1C3\nNotes: T35TN0T3",
        'annotatedLocation' => 'England',
        'status' => args[:status] || 'ACTIVE',
        'last_audit_time' => Time.zone.now.to_s,
        'annotatedUser' => args[:annotatedUser] || 'saranya@yopmail.com',
        'macAddress' => '38dead11009e',
        'os' => 'ChromeOS',
        'osVersion' => args[:osVersion] || '103.0.5060.132',
        'diskVolumeReports' => args[:disk_space],
        'systemRamTotal' => args[:memory],
        'recentUsers' => args[:last_login_by] || 'admin@yopmail.com'
      }
      discovered_hash['lastSync'] = args[:last_sync] || Time.zone.now.to_s if Account.current.itam_rate_limit?
    rescue => error
      Rails.logger.error "Error while parsing Chrome device data. #{error}"
    end
    discovered_hash.as_json
  end
end
