# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe Cmdb::Client::CloudCiService do
  include Cmdb::DiscoveryHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper

  context 'D42 Phase 1 flow' do
    before_all do
      Account.current.enable_advanced_cloud_hierarchy_migration!
      SeedFu::PopulateSeed.populate(Itil::FeatureConstants::FIXTURE_PATHS, new_cloud_hierarchy_fixtures)
    end

    after(:all) do
      Account.current.clear_advanced_cloud_hierarchy_migration!
    end

    it 'should enable ci type if disabled and asset under hardware' do
      allow_any_instance_of(Cmdb::CiType).to receive(:disabled?).and_return(true)
      test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
      sc_agent = create_scan_agent('windows', nil, true)
      agent_payload = discovery_device_data({ name: test_asset_name, 'computer_info': { 'bios': 'INTEL  - 6040000', 'netbiosDomain': 'FSCHILDDOMAIN0', 'total_virtual_memory': '9.24956130981445', 'total_physical_memory': '7.99956130981445'}, CloudInfo: { instance_id: "i-#{Time.now.to_i}", provider: 'AWS' } })
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: agent_payload['items'].last.deep_stringify_keys, discovery_author: sc_agent }).call
      asset = Cmdb::ConfigItem.find_by(name: test_asset_name)
      expect(asset.ci_type_id).to be_eql(@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_aws_vm]).id)
    end

    it 'should not create an asset if cloud provider is not supported by native discovery' do
      test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
      sc_agent = create_scan_agent('windows', nil, true)
      agent_payload = discovery_device_data({ name: test_asset_name, CloudInfo: { instance_id: "i-#{Time.now.to_i}", provider: 'GCP' } })
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: agent_payload['items'].last.deep_stringify_keys, discovery_author: sc_agent }).call
      asset = Cmdb::ConfigItem.find_by(name: test_asset_name)
      expect(asset).to be_nil
    end

    it 'log a message when upsert installations is not successful' do
      sc_agent = create_scan_agent('windows', nil, true)
      agent_payload = discovery_device_data({ name: "Test_Cloud_asset_#{Time.now.to_i}", CloudInfo: { instance_id: "i-#{Time.now.to_i}", provider: 'AWS' } })

      expect(Rails.logger).to receive(:error).with(/Error in updating software installation for cloud_ci with id/).at_least(:once)

      allow_any_instance_of(Cmdb::Discovery::InstalledApplicationsUpsert).to receive(:call).and_return({ success: false, error: StandardError })
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: agent_payload['items'].last.deep_stringify_keys, discovery_author: sc_agent }).call
    end

    %w(azure_vm aws_vm).each do |vm_type|
      it "should set provider and item_id field to nil on #{vm_type} asset update if level field attributes is not set during creation" do
        vm_ci_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES["compute_#{vm_type}".to_sym])
        test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
        test_asset = @account.config_items.create({ name: test_asset_name, ci_type_id: vm_ci_type.id, author_type: 'User' })
        sc_agent = create_scan_agent('windows', nil, true)
        agent_payload = discovery_device_data({ name: test_asset_name })
        Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: agent_payload['items'].last.deep_stringify_keys, discovery_author: sc_agent, ci_id: test_asset.id}).call
        expect(test_asset.reload.cmdb_ci_level_1_field.send(Cmdb::CiLevel_1Field.compute_item_id_field)).to be_nil
        expect(test_asset.reload.cmdb_ci_level_1_field.send(Cmdb::CiLevel_1Field.compute_provider_type_field)).to be_nil
      end
    end

    it "should set provider and item_id field to nil on vmware vcenter asset update if level field attributes is not set during creation" do
      vm_ci_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_vmware_vcenter_vm])
      test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
      test_asset = @account.config_items.create({ name: test_asset_name, ci_type_id: vm_ci_type.id, author_type: 'User' })
      sc_agent = create_scan_agent('windows', nil, true)
      agent_payload = discovery_device_data({ name: test_asset_name })
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: agent_payload['items'].last.deep_stringify_keys, discovery_author: sc_agent, ci_id: test_asset.id }).call
      expect(test_asset.reload.cmdb_ci_level_3_field.send(Cmdb::CiLevel_3Field.compute_vcenter_vm_bios_uuid_field)).to be_nil
      expect(test_asset.reload.cmdb_ci_level_1_field.send(Cmdb::CiLevel_1Field.compute_provider_type_field)).to be_nil
    end

    it "should set provider and item_id field to nil on vmware vcenter host update if level field attributes is not set during creation" do
      vm_ci_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_vmware_vcenter_host])
      test_asset_name = "fs-vm-server_#{Time.now.to_i}"
      test_asset = @account.config_items.create({ name: test_asset_name, ci_type_id: vm_ci_type.id, author_type: 'User' })
      probe_vmware_host_payload = { "items" => [{   "Device" => {"name" => test_asset_name, "model" => "PowerEdge R530", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4"},
                                                    "ComputerInfo" => { 'bios': 'INTEL  - 6040000', 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'total_virtual_memory': '9.24956130981445', 'total_physical_memory': '7.99956130981445'},
                                                    "OperatingSystem" => {"os" => "VMware ESXi", "os_version" => "6.5.0"},
                                                    "Components" => {"processor" => [{"model" => "Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz", "manufacturer" => "Dell Inc.", "cpu_speed" => "2.34 GHz", "no_of_cores" => "12", "socket" => "2", "cores_per_socket" => "6", "logical_processor" => "24", "hyperthread" => "Active"}], "datastore" => [{"name" => "FS-DC-DTS-102", "type" => "VMFS", "capacity" => "3901 GB", "freespace" => "156.43 GB", "location" => "/vmfs/volumes/55535534-f978eed5-c88e-44a84223fb5d"}]},
                                                    "virtual_machines" => [{"name" => "FService-Ubuntu-16.04", "ip" => "", "os" => "Ubuntu Linux (64-bit)", "uuid" => "564de541-737c-9397-5cff-fd175b31ff0f", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "10240", "memory_level" => "normal"}, {"name" => "FS-WIN8DOT1-64", "ip" => "", "os" => "Microsoft Windows Server 2008 R2 (64-bit)", "uuid" => "564d73a8-5558-4767-e7ce-2a3d0b9d5d45", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "40960", "memory_level" => "normal"}],
                                                    "CloudInfo" => {"instance_id" => "", "provider" => ""}
                                                }], "probe" => {} }
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: probe_vmware_host_payload['items'].last.deep_stringify_keys, discovery_author: get_probe, ci_id: test_asset.id }).call
      expect(test_asset.reload.cmdb_ci_level_3_field.send(Cmdb::CiLevel_3Field.compute_vcenter_host_bios_uuid_field)).to be_nil
      expect(test_asset.reload.cmdb_ci_level_1_field.send(Cmdb::CiLevel_1Field.compute_provider_type_field)).to be_nil
    end

    it "should set provider and item_id field to current value for vmware vcenter host if cloud info not present in discovery payload" do
      vm_ci_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_vmware_vcenter_host])
      test_asset_name, test_bios_uuid = "fs-vm-server_#{Time.now.to_i}", "vmware-#{Time.now.to_i}"
      test_asset = @account.config_items.create({ name: test_asset_name, ci_type_id: vm_ci_type.id, author_type: 'User', level_field_attributes: { "bios_uuid_#{vm_ci_type.id}" => test_bios_uuid } })
      probe_vmware_host_payload = { "items" => [{   "Device" => {"name" => test_asset_name, "model" => "PowerEdge R580", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4"},
                                                    "ComputerInfo" => {"total_physical_memory" => "127.91 GB"},
                                                    "OperatingSystem" => {"os" => "VMware ESXi", "os_version" => "6.5.0"},
                                                    "Components" => {"processor" => [{"model" => "Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz", "manufacturer" => "Dell Inc.", "cpu_speed" => "2.34 GHz", "no_of_cores" => "12", "socket" => "2", "cores_per_socket" => "6", "logical_processor" => "24", "hyperthread" => "Active"}], "datastore" => [{"name" => "FS-DC-DTS-102", "type" => "VMFS", "capacity" => "3901 GB", "freespace" => "156.43 GB", "location" => "/vmfs/volumes/55535534-f978eed5-c88e-44a84223fb5d"}]},
                                                    "virtual_machines" => [{"name" => "FService-Ubuntu-16.04", "ip" => "", "os" => "Ubuntu Linux (64-bit)", "uuid" => "564de541-737c-9397-5cff-fd175b31ff0f", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "10240", "memory_level" => "normal"}, {"name" => "FS-WIN8DOT1-64", "ip" => "", "os" => "Microsoft Windows Server 2008 R2 (64-bit)", "uuid" => "564d73a8-5558-4767-e7ce-2a3d0b9d5d45", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "40960", "memory_level" => "normal"}],
                                                    "CloudInfo" => {"instance_id" => "", "provider" => ""}
                                                }], "probe" => {} }
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: probe_vmware_host_payload['items'].last.deep_stringify_keys, discovery_author: get_probe, ci_id: test_asset.id }).call
      expect(test_asset.reload.cmdb_ci_level_3_field.send(Cmdb::CiLevel_3Field.compute_vcenter_host_bios_uuid_field)).to be_eql(test_bios_uuid)
    end

    it "should create asset" do
      allow_any_instance_of(Cmdb::CiType).to receive(:disabled).and_return(true)
      test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
      sc_agent = create_scan_agent('windows', nil, true)
      agent_payload = { "items" => [{   "Device" => {"name" => test_asset_name, "model" => "PowerEdge R730", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4", "last_audit_time" => "#{Time.zone.now.beginning_of_minute}", "cost" => "100", "location" => "Asia", "asset_tag" => "#{Time.zone.now.to_s}", "description" => "Test asset", "mac_address" => "00:15:5D:7D:BE:7B"},
                                        "OperatingSystem" => {"os" => "VMware ESXi", "os_version" => "6.5.0"},
                                        "Components" => { 'logical_drive': [{ 'drive_name': 'C', 'file_type': 'NTFS', 'capacity': '79', 'drive_type': 'Virtual', 'free_space': '5' }], 'processor': [{ 'model': 'Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz', 'manufacturer': 'GenuineIntel', 'no_of_cores': '1', 'cpu_speed': '2.397' }], 'network_adapter': [{ 'nic': ' Intel(R) 82574L Gigabit Network Connection', 'mac_address': '00:0C:29:8A:A7:2F', 'ip_addr': '192.168.5.22', 'dhcp_enabled': 'True' }], 'dummy_field': [] },
                                        "CloudInfo" => { "instance_id" => "i-#{Time.now.to_i}", "provider" => "AWS"}
                                    }], "scan_agent" => {} }
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: agent_payload['items'].last.deep_stringify_keys, discovery_author: sc_agent }).call
      asset = Cmdb::ConfigItem.find_by(name: test_asset_name)
      expect(asset.ci_type_id).to be_eql(@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_aws_vm]).id)
    end

    it "should update the asset" do
      allow_any_instance_of(Cmdb::CiType).to receive(:disabled).and_return(true)
      allow_any_instance_of(Cmdb::Component).to receive(:changed?).and_return(false)
      test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
      vm_ci_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_vmware_vcenter_host])
      product = create_itil_product(ci_type_id: vm_ci_type.id)
      hardware = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware])
      test_asset = @account.config_items.create({ name: test_asset_name, ci_type_id: vm_ci_type.id, author_type: 'User', assigned_on: Time.zone.now, level_field_attributes: { "asset_state_#{hardware.id}": 1 , "product_#{hardware.id}": "#{product.id}"}})
      test_asset.cmdb_components.create(component_type: Cmdb::Component::COMP_LABEL_BY_ID.invert['Processor'], data_set_attr: '')
      probe_vmware_host_payload = { "items" => [{   "Device" => {"name" => test_asset_name, "model" => "#{product.name}", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4", "asset_tag" => "#{Time.zone.now.to_s}", "description" => "Test asset" },
                                                    "ComputerInfo" => {},
                                                    "Components" => {"processor" => [{"model" => "Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz", "manufacturer" => "Dell Inc.", "cpu_speed" => "2.34 GHz", "no_of_cores" => "12", "socket" => "2", "cores_per_socket" => "6", "logical_processor" => "24", "hyperthread" => "Active"}], "datastore" => [{"name" => "FS-DC-DTS-102", "type" => "VMFS", "capacity" => "3901 GB", "freespace" => "156.43 GB", "location" => "/vmfs/volumes/55535534-f978eed5-c88e-44a84223fb5d"}]},
                                                    "virtual_machines" => [{"name" => "FService-Ubuntu-16.04", "ip" => "", "os" => "Ubuntu Linux (64-bit)", "uuid" => "564de541-737c-9397-5cff-fd175b31ff0f", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "10240", "memory_level" => "normal"}, {"name" => "FS-WIN8DOT1-64", "ip" => "", "os" => "Microsoft Windows Server 2008 R2 (64-bit)", "uuid" => "564d73a8-5558-4767-e7ce-2a3d0b9d5d45", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "40960", "memory_level" => "normal"}],
                                                    "CloudInfo" => {"instance_id" => "abc", "provider" => "VMWARE_VCENTER"}
                                                }], "probe" => {} }
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: probe_vmware_host_payload['items'].last.deep_stringify_keys, discovery_author: get_probe, ci_id: test_asset.id }).call
      expect(test_asset.reload.cmdb_ci_level_3_field.send(Cmdb::CiLevel_3Field.compute_vcenter_host_bios_uuid_field)).to be_eql('abc')
    end

    it 'log a message when picklist addition is not successful' do
      test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
      sc_agent = create_scan_agent('windows', nil, true)
      agent_payload = { "items" => [{   "Device" => {"name" => test_asset_name, "model" => "PowerEdge R530", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4", "asset_tag" => "#{Time.zone.now.to_s}", "description" => "Test asset" },
                                        "ComputerInfo" => {},
                                        "OperatingSystem" => {"os" => "VMware ESXi", "os_version" => "6.5.0"},
                                        "Components" => {"processor" => [{"model" => "Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz", "manufacturer" => "Dell Inc.", "cpu_speed" => "2.34 GHz", "no_of_cores" => "12", "socket" => "2", "cores_per_socket" => "6", "logical_processor" => "24", "hyperthread" => "Active"}], "datastore" => [{"name" => "FS-DC-DTS-102", "type" => "VMFS", "capacity" => "3901 GB", "freespace" => "156.43 GB", "location" => "/vmfs/volumes/55535534-f978eed5-c88e-44a84223fb5d"}]},
                                        "virtual_machines" => [{"name" => "FService-Ubuntu-16.04", "ip" => "", "os" => "Ubuntu Linux (64-bit)", "uuid" => "564de541-737c-9397-5cff-fd175b31ff0f", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "10240", "memory_level" => "normal"}, {"name" => "FS-WIN8DOT1-64", "ip" => "", "os" => "Microsoft Windows Server 2008 R2 (64-bit)", "uuid" => "564d73a8-5558-4767-e7ce-2a3d0b9d5d45", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "40960", "memory_level" => "normal"}],
                                        "CloudInfo" => {"instance_id" => "", "provider" => ""}
                                    }], "probe" => {} }

      expect(Rails.logger).to receive(:error).with(/Exception in adding as name choice/).at_least(:once)
      allow_any_instance_of(Cmdb::CiTypeField).to receive(:picklist_values).and_raise(StandardError)
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: agent_payload['items'].last.deep_stringify_keys, discovery_author: sc_agent }).call
    end

    it 'log a message when virtual machine creation is not successful' do
      allow_any_instance_of(Cmdb::CiType).to receive(:disabled).and_return(true)
      test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
      sc_agent = create_scan_agent('windows', nil, true)
      agent_payload = { "items" => [{   "Device" => {"name" => test_asset_name, "model" => "PowerEdge R230", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4", "asset_tag" => "#{Time.zone.now.to_s}", "description" => "Test asset" },
                                        "ComputerInfo" => {},
                                        "virtual_machines" => [{"name" => "FService-Ubuntu-16.04", "ip" => "", "os" => "Ubuntu Linux (64-bit)", "uuid" => "564de541-737c-9397-5cff-fd175b31ff0f", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "10240", "memory_level" => "normal"}, {"name" => "FS-WIN8DOT1-64", "ip" => "", "os" => "Microsoft Windows Server 2008 R2 (64-bit)", "uuid" => "564d73a8-5558-4767-e7ce-2a3d0b9d5d45", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "40960", "memory_level" => "normal"}],
                                        "CloudInfo" => {"instance_id" => "", "provider" => ""}
                                    }], "probe" => {} }
      expect(Rails.logger).to receive(:error).with(/Exception while creating virtual machines/).at_least(:once)
      allow_any_instance_of(Cmdb::VirtualMachine).to receive(:save!).and_raise(StandardError)
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: agent_payload['items'].last.deep_stringify_keys, discovery_author: sc_agent }).call
    end

    it 'log a message when component creation is not successful' do
      test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
      sc_agent = create_scan_agent('windows', nil, true)
      agent_payload = { "items" => [{   "Device" => {"name" => test_asset_name, "model" => "PowerEdge R530", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4", "asset_tag" => "#{Time.zone.now.to_s}", "description" => "Test asset" },
                                        "ComputerInfo" => {},
                                        "Components" => { 'logical_drive': [{ 'drive_name': 'C', 'file_type': 'NTFS', 'capacity': '79', 'drive_type': 'Virtual', 'free_space': '5' }], 'processor': [{ 'model': 'Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz', 'manufacturer': 'GenuineIntel', 'no_of_cores': '1', 'cpu_speed': '2.397' }], 'network_adapter': [{ 'nic': ' Intel(R) 82574L Gigabit Network Connection', 'mac_address': '00:0C:29:8A:A7:2F', 'ip_addr': '192.168.5.22', 'dhcp_enabled': 'True' }], 'dummy_field': [] },
                                        "virtual_machines" => [{"name" => "FService-Ubuntu-16.04", "ip" => "", "os" => "Ubuntu Linux (64-bit)", "uuid" => "564de541-737c-9397-5cff-fd175b31ff0f", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "10240", "memory_level" => "normal"}, {"name" => "FS-WIN8DOT1-64", "ip" => "", "os" => "Microsoft Windows Server 2008 R2 (64-bit)", "uuid" => "564d73a8-5558-4767-e7ce-2a3d0b9d5d45", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "40960", "memory_level" => "normal"}],
                                        "CloudInfo" => {"instance_id" => "", "provider" => ""}
                                    }], "probe" => {} }
      expect(Rails.logger).to receive(:error).with(/Exception while creating components/).at_least(:once)
      allow_any_instance_of(Cmdb::Component).to receive(:save!).and_raise(StandardError)
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: agent_payload['items'].last.deep_stringify_keys, discovery_author: sc_agent }).call
    end

    it 'return if asset save not successful' do
      test_asset_name = "test_asset_#{Time.now.to_i}"
      probe_vmware_host_payload = { "items" => [{   "Device" => {"name" => test_asset_name, "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4", "asset_tag" => "#{Time.zone.now.to_s}", "description" => "Test asset" },
                                                    "ComputerInfo" => {},
                                                    "CloudInfo" => {"instance_id" => "i-#{Time.now.to_i}", "provider" => "AWS"}
                                                }], "probe" => {} }
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:save!).and_return(false)
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: probe_vmware_host_payload['items'].last.deep_stringify_keys, discovery_author: get_probe }).call
      asset = Cmdb::ConfigItem.find_by(name: test_asset_name)
      expect(asset).to be_nil
    end

    it "should set vmware fields when asset is of type vmware server" do
      vm_ci_type = @account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:vmware_server])
      test_asset_name = "fs-vm-server_#{Time.now.to_i}"
      test_asset = @account.config_items.create({ name: test_asset_name, ci_type_id: vm_ci_type.id, author_type: 'User' })
      probe_vmware_host_payload = { "items" => [{   "Device" => {"name" => test_asset_name, "model" => "PowerEdge R530", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4"},
                                                    "ComputerInfo" => { 'bios': 'INTEL  - 6040000', 'fqdnDomain': 'fschilddomain.fsadforest.labs', 'total_virtual_memory': '9.24956130981445', 'total_physical_memory': '7.99956130981445'},
                                                    "OperatingSystem" => {"os" => "VMware ESXi", "os_version" => "6.5.0"},
                                                    "Components" => {"processor" => [{"model" => "Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz", "manufacturer" => "Dell Inc.", "cpu_speed" => "2.34 GHz", "no_of_cores" => "12", "socket" => "2", "cores_per_socket" => "6", "logical_processor" => "24", "hyperthread" => "Active"}], "datastore" => [{"name" => "FS-DC-DTS-102", "type" => "VMFS", "capacity" => "3901 GB", "freespace" => "156.43 GB", "location" => "/vmfs/volumes/55535534-f978eed5-c88e-44a84223fb5d"}]},
                                                    "virtual_machines" => [{"name" => "FService-Ubuntu-16.04", "ip" => "", "os" => "Ubuntu Linux (64-bit)", "uuid" => "564de541-737c-9397-5cff-fd175b31ff0f", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "10240", "memory_level" => "normal"}, {"name" => "FS-WIN8DOT1-64", "ip" => "", "os" => "Microsoft Windows Server 2008 R2 (64-bit)", "uuid" => "564d73a8-5558-4767-e7ce-2a3d0b9d5d45", "cpu_reservation" => "0 GHz", "cpu_limit" => "unlimited", "cpu_shares" => "1000", "cpu_level" => "normal", "memory_reservation" => "0 GB", "memory_limit" => "unlimited", "memory_shares" => "40960", "memory_level" => "normal"}],
                                                    "CloudInfo" => {"instance_id" => "", "provider" => ""}
                                                }], "probe" => {} }
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: probe_vmware_host_payload['items'].last.deep_stringify_keys, discovery_author: get_probe, ci_id: test_asset.id }).call
      expect(test_asset.reload.cmdb_ci_level_3_field.send('integer_ci_01')).to be_eql(probe_vmware_host_payload['items'][0]["Device"]["logical_cpu"].to_i)
      expect(test_asset.reload.cmdb_ci_level_3_field.send('integer_ci_02')).to be_eql(probe_vmware_host_payload['items'][0]["Device"]["nic_count"].to_i)
    end

    it "should create compute azure VM asset" do
      allow_any_instance_of(Cmdb::CiType).to receive(:disabled).and_return(true)
      test_asset_name = "Test_Cloud_asset_#{Time.now.to_i}"
      sc_agent = create_scan_agent('windows', nil, true)
      agent_payload = { "items" => [{   "Device" => {"name" => test_asset_name, "model" => "PowerEdge R730", "manufacturer" => "VMware, Inc.", "type" => "vmware server", "logical_cpu" => "24", "nic_count" => "4", "last_audit_time" => "#{Time.zone.now.beginning_of_minute}", "cost" => "100", "location" => "Asia", "asset_tag" => "#{Time.zone.now.to_s}", "description" => "Test asset", "mac_address" => "00:15:5D:7D:BE:7B"},
                                        "OperatingSystem" => {"os" => "VMware ESXi", "os_version" => "6.5.0"},
                                        "Components" => { 'logical_drive': [{ 'drive_name': 'C', 'file_type': 'NTFS', 'capacity': '79', 'drive_type': 'Virtual', 'free_space': '5' }], 'processor': [{ 'model': 'Intel(R) Xeon(R) CPU E5-2620 v3 @ 2.40GHz', 'manufacturer': 'GenuineIntel', 'no_of_cores': '1', 'cpu_speed': '2.397' }], 'network_adapter': [{ 'nic': ' Intel(R) 82574L Gigabit Network Connection', 'mac_address': '00:0C:29:8A:A7:2F', 'ip_addr': '192.168.5.22', 'dhcp_enabled': 'True' }], 'dummy_field': [] },
                                        "CloudInfo" => { "instance_id" => "i-#{Time.now.to_i}", "provider" => "AZURE"}
                                    }], "scan_agent" => {} }
      Cmdb::Client::CloudCiService.new({current_account: @account, client_data_hash: agent_payload['items'].last.deep_stringify_keys, discovery_author: sc_agent }).call
      asset = Cmdb::ConfigItem.find_by(name: test_asset_name)
      expect(asset.ci_type_id).to be_eql(@account.ci_types.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:compute_azure_vm]).id)
    end
  end
end
