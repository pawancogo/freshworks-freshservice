module Cmdb::DiscoveryHelper
	
	TEST_PROBE_SNO = "test_probe_serial_number"

	TEST_ADMIN_EMAIL = "sample@freshservice.com"
	TEST_ADMIN_PASSWORD = "test"

	REQUEST_HEADERS = {
		:http_auth => "HTTP_AUTHORIZATION",
		:http_referer => "HTTP_REFERER",
		:probe_version => "HTTP_PROBEVERSION"
	}

	PROBE_USER_AGENT = "FreshServiceProbe"
	SCAN_AGENT_USER_AGENT = "FreshServiceAgent"

	PROBE_ACCESS_DENIED = "access_denied"

	PROBE_DUMMY_KEY = "probe_dummy_key"

	INVALID_STATUS_CODE = "Invalid Status Code"	

	TEST_SCAN_AGENT_SNO = "test_scan_agent_sno"

	def get_scan_agent(clean_slate = false)
		@account ||= create_test_account
		scan_agent = @account.scan_agents.find_by(serial_number: TEST_SCAN_AGENT_SNO)
		if scan_agent.blank?
			probe = get_probe
			scan_agent = @account.scan_agents.new(:probe_id => probe.id, :serial_number => TEST_SCAN_AGENT_SNO)
			scan_agent.save!
		elsif clean_slate && (scan_agent.uninstalled || scan_agent.disabled || scan_agent.status.is_a?(Integer))
			scan_agent.uninstalled = scan_agent.disabled = false
			scan_agent.status = nil
			scan_agent.save!
		end
		scan_agent
	end

	def get_probe(clean_slate = false)
		@account ||= create_test_account
	    probe = @account.probes.find_by(serial_number: TEST_PROBE_SNO) || FactoryBot.create(:itil_probe, serial_number: TEST_PROBE_SNO, account_id: @account.id)
	    if (clean_slate && (!probe.active || probe.deleted || probe.uninstall_agents || probe.disable_agents))
		    probe.active = !(probe.deleted = probe.uninstall_agents = probe.disable_agents = false)
		    probe.save!
		end
	    probe.reload
	end

  def add_reports_config(probe, config = {})
    hash = HashWithIndifferentAccess.new
    hash[:send_error_report] = config[:send_error_report] || { is_enabled: true }
    hash[:reports_user_ids] = config[:reports_user_ids] || [1]
    hash[:send_inactive_report] = config[:send_inactive_report] || { is_enabled: true, report_days: 4 }
    hash[:send_scan_report] = config[:send_scan_report] || { is_enabled: true, report_day: 4, report_at: "17:00", report_frequency: "weekly" }
    probe.update(reports_configuration: hash)
  end

	def create_scan_agents(n)
		probe = get_probe
		items = []
		n.times do |i|
			ci = create_config_item({:name => "test_agent #{i}", :ci_type_id => @account.ci_types.computer.id})
			scan_agent = FactoryBot.create(:itil_scan_agent, probe: probe ,
						config_item: ci, serial_number: SecureRandom.hex(10))
			ci.update({:description => "Itil::ScanAgent", :scan_agent => scan_agent})
			ci.save
			items << scan_agent
	 	end
	 	items
	end

	def create_scan_agent(os_type = nil, config_item = nil, skip_config_item = false, serial_number = nil)
		config_item = create_config_item if config_item.nil? && !skip_config_item
		FactoryBot.create(:itil_scan_agent, probe: nil, config_item: config_item, serial_number: serial_number || SecureRandom.hex(10), os_type: os_type ? Itil::ScanAgent::OS_TYPES[os_type.to_sym] : nil)
	end

	def create_scan_agent_and_hardware_ci(os_type = nil, ci_options = {ci_type_id: @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]).id})
    	FactoryBot.create(:itil_scan_agent, probe: nil, config_item: create_config_item(ci_options), serial_number: SecureRandom.hex(10), os_type: os_type ? Itil::ScanAgent::OS_TYPES[os_type.to_sym] : nil)
	end

  def discovery_device_data(options = {})
    {
      'items' => [
        { 'Device': device_payload(options),
          'ComputerInfo': options[:computer_info] || computer_info,
          'OperatingSystem': options[:OperatingSystem] || os_payload,
          'user': options[:user] || user_payload,
          'Components': options[:Components] || components_payload,
          'Softwares': options[:Softwares] || software_payload,
          'AuditInfo': options[:AuditInfo] || audit_info,
          'CloudInfo': cloud_info(options)
          }
        ],
      'scan_agent' => {}
    }
  end

  def probe_discovery_device_data(options = {})
    {
      'items' => [
        { 'Device': device_payload(options),
          'ComputerInfo': options[:computer_info] || computer_info,
          'OperatingSystem': options[:OperatingSystem] || os_payload,
          'user': options[:user] || user_payload,
          'Components': options[:Components] || components_payload,
          'Softwares': options[:Softwares] || software_payload,
          'AuditInfo': options[:AuditInfo] || audit_info,
          'CloudInfo': cloud_info(options)
          }
        ],
      'probe' => {
        'id': get_probe}
    }
  end

  def snmp_device_data(options = {})
    payload = { 'items' => [
        { 'Device' => { 'serial_number' => options[:serial_number] || '4CE0460D0G', 'ip_address' => options[:ip_address] || '192.168.0.1', 'model' => options[:model] || nil, 'manufacturer' => options[:manufacturer] || nil , 'name' => options[:name] || 'Test SNMP data', 'type' => options[:type] || 'Switch', 'display_id' => options[:display_id] || '0' },
          'system' => { 'name' => 'IND-CHE-FD-NX_CORESW-1', 'description' => 'Cisco NX-OS(tm) nxos.7.0.3.I5.1.bin, Software (nxos), Version 7.0(3)I5(1), RELEASE SOFTWARE Copyright (c) 2002-2016 by Cisco Systems, Inc. Compiled 10/29/2016 8:00:00', 'oid' => options[:oid] || '1.3.6.1.4.1.9.12.3.1.3.1712', 'location' => options[:location] || 'FRESHDESK - SP infocity' },
          'Components' => { 'interface' => [ { 'mac_address' => options[:mac_address] || '1234.3456.5678' } ] },
          'AuditInfo' => { 'last_scan_time' => '1502188979591', 'last_scan_status' => '0', 'last_successful_audit_time' => '1502188979591' } } ],
      'probe' => { }
    }
    payload['items'][0]['Components'] = options[:components] if options[:components].present?
    payload
  end

  def device_payload(options)
    { 'uuid': options[:uuid] || '1C724D56-3557-072B-7C74-89338C8AA72F',
      'serial_number': options[:serial_number] || 'JQN8VJ2',
      'model': options[:model] || 'ThinkVision',
      'manufacturer': options[:manufacturer] || 'Lenovo',
      'type': options[:type] || 'Computer',
      'name': options[:name] || 'DESKTOP-HG92BSH-updated',
      'model_identifier': options[:model_identifier] || ''
    }
  end

  def computer_info
    { 'bios': 'INTEL  - 6040000',
      'fqdnDomain': 'fschilddomain.fsadforest.labs',
      'netbiosDomain': 'FSCHILDDOMAIN0',
      'total_virtual_memory': '9.24956130981445',
      'total_physical_memory': '7.99956130981445'
    }
  end

  def os_payload
    { 'os_version': '10.0.19042',
      'os': 'Microsoft Windows 10 Enterprise',
      'os_service_pack': '0.0'
    }
  end

  def user_payload
    { 'fqdnDomain': 'fschilddomain.fsadforest.labs',
      'netbiosDomain': 'FSCHILDDOMAIN0',
      'sAMAccountName': 'Administrator'
    }
  end

  def components_payload
    { 'logical_drive': [{ 'drive_name': 'C', 'file_type': 'NTFS', 'capacity': '79', 'drive_type': 'Local', 'free_space': '5' }],
      'processor': [{ 'model': 'Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz', 'manufacturer': 'GenuineIntel', 'no_of_cores': '1', 'cpu_speed': '2.397' }],
      'network_adapter': [{ 'nic': ' Intel(R) 82574L Gigabit Network Connection', 'mac_address': '00:0C:29:8A:A7:2F', 'ip_addr': '192.168.5.22', 'dhcp_enabled': 'True' }]
    }
  end

  def software_payload
    { 'applications':
        [{ 'softwareLocation': 'C:', 'softwarePublisher': 'Microsoft Corporation', 'softwareName': 'Microsoft Windows 10 Enterprise', 'softwareInstallDate': '20210505', 'softwareVersion': '10.0.19042', 'operatingSystem': 'true' },
         { 'softwareLocation': '', 'softwarePublisher': 'Nmap Project', 'softwareName': 'Npcap 0.996', 'softwareInstallDate': '2021/09/23', 'softwareVersion': '0.996', 'operatingSystem': 'false' }
        ]
    }
  end

  def audit_info
    {
      'last_scan_time': '1635757020806',
      'last_scan_status': '0',
      'last_successful_audit_time': '1635757020806'
    }
  end

  def cloud_info(options)
    options[:CloudInfo] = {} unless options.key?(:CloudInfo)
    {
      'instance_id': options[:CloudInfo][:instance_id] || '',
      'provider': options[:CloudInfo][:provider] || ''
    }
  end

  def device_errors_log_text(devices_payload, probe_id)
    devices_payload.deep_symbolize_keys!
    log_text = nil
    devices_payload[:devices].each do |device|
      device_data = {}
      %i(name dns_name ip_address last_scan_time last_successful_audit_time scan_mode).each do |prop|
        device_data[prop] = device[prop]
      end
      log_text = "account_id:#{Account.current.id}, probe_id:#{probe_id}, type:'device', last_scan_status_code:#{device[:last_scan_status]}, error_code:#{device[:error_code]}, device_data:#{device_data.to_json}, error_trace:#{device[:error_trace].gsub(/\n/, ';')}"
    end
    log_text
  end

  def agent_tasks_log_text(tasks_payload, probe_id)
    tasks_payload.deep_symbolize_keys!
    log_text = nil
    tasks_payload[:agent_tasks].each do |task|
      agent_task_data = {}
      %i(operation_status operation_type count_total count_success count_failure scan_technique created_time).each do |prop|
        agent_task_data[prop] = task[prop]
      end
      log_text = "account_id:#{Account.current.id}, probe_id:#{probe_id}, type:'agent_task', at_start_time:#{task[:start_time]}, at_end_time:#{task[:end_time]}, agent_task_data:#{agent_task_data.to_json}"
    end
    log_text
  end

  def create_esm_test_scan_agents(config_item_params = [])
    # Create scan agents in different workspaces and groups for ESM testing
    Sidekiq::Testing.inline! do
      config_item_params.map do |config_item_param|
        create_scan_agent_and_hardware_ci(nil, config_item_param)
      end
    end
  end

  def mock_search_service_response(search_asset_ids)
    # Mock ElasticSearch response for scan agent search functionality
    result = search_asset_ids.map { |search_asset_id| { id: search_asset_id, document: 'configitem'} }
    result_hash = { total: 1, results: result }.to_json
    req_client = Response.new('')
    req_client.status = 200
    req_client.body = result_hash
    allow_any_instance_of(SearchService::Client).to receive(:query).and_return(SearchService::Response.new(req_client))
  end

  def validate_scan_agents_response(json_response, agent, expected_asset_names = nil)
    expected_asset_names = @account.config_items.permissible(agent).map(&:name) if expected_asset_names.nil?

    # Validate basic response structure
    expected_count = expected_asset_names.length
    expect(json_response['iTotalRecords']).to eq(expected_count)
    expect(json_response['aaData'].length).to eq(expected_count)

    # Validate asset names match permissions
    actual_asset_names = json_response['aaData'].map { |item| item['Machine Name']['machine_name'] }
    expect(actual_asset_names).to match_array(expected_asset_names)
  end
end
