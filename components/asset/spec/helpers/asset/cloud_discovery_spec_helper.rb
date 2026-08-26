# frozen_string_literal: true
require_relative 'image_spec_helper'
require_relative 'node_spec_helper'
require_relative 'load_balancer_spec_helper'
require_relative 'public_ip_address_spec_helper'
require_relative 'ni_spec_helper'
require_relative 'vpc_spec_helper'
require_relative 'subnet_spec_helper'
require_relative 'security_group_spec_helper'
require_relative 'rds_spec_helper'
require_relative 'vmware_vcenter_cloud_discovery_dc_ds_net_rp_spec_helper'
require_relative 'key_pair_spec_helper'
require_relative 's3_bucket_spec_helper'
require_relative 'azure_discovery_spec_helper'

module Asset::CloudDiscoverySpecHelper
  include Asset::ImageSpecHelper
  include Asset::LoadBalancerSpecHelper
  include Asset::PublicIpAddressSpecHelper
  include Asset::NiSpecHelper
  include Asset::VpcSpecHelper
  include Cmdb::SubnetSpecHelper
  include Cmdb::CmdbConstants
  include Asset::CloudDiscoveryDataConstants
  include Asset::SecurityGroupSpecHelper
  include Asset::RdsSpecHelper
  include Asset::VmwareVcenterCloudDiscoveryDcDsNetRpSpecHelper
  include Asset::KeyPairSpecHelper
  include Asset::S3BucketSpecHelper
  include Asset::NodeSpecHelper
  include Asset::AzureDiscoverySpecHelper

  def common_metadata
    @common_metadata = {}
    @common_metadata[:origin] = 'ORCHESTRATOR'
    @common_metadata[:category] = 'CLOUD_DISCOVERY'
    @common_metadata[:trace_id] = Faker::Lorem.characters(number: 12)
    @common_metadata[:started_at] = Date.current.iso8601
    @common_metadata[:account_id] = 1
    @common_metadata[:org_id] = Faker::Lorem.characters(number: 5)
    @common_metadata[:page_index] = 'END'
    @common_metadata[:payload_id] = Faker::Lorem.characters(number: 24)
    @common_metadata[:app_id] = Faker::Lorem.characters(number: 24)
    @common_metadata[:config_id] = Faker::Lorem.characters(number: 24)
    @common_metadata
  end

  def make_cloud_props(provider_type)
    @cloud_payload = { region: Asset::CloudDiscoveryDataConstants::REGIONS.sample, cd_availability_zone: Asset::CloudDiscoveryDataConstants::AZ_LIST.sample, provider_type: provider_type.tr('_', ' ') }
  end

  def get_ci_type_id(asset_type)
    Cmdb::CiType.find_from_cache({ ref_id: Cmdb::CmdbConstants::CI_TYPES[asset_type] })&.id.to_s
  end

  # rubocop:disable Metrics/AbcSize
  def make_vm_payload(provider)
    # Azure specific metadata
    @vm_payload = {}
    @vm_payload[:metadata] = common_metadata
    @vm_payload[:metadata][:action] = 'UPSERT_VM'
    @vm_payload[:metadata][:payload_type] = 'VIRTUAL_MACHINE'

    @payload = []
    5.times do
      @current_vm = []
      @vm_machine_props = { type: 'VIRTUAL_MACHINE' }
      @props = {}
      @props[:item_id] = SecureRandom.uuid
      @props[:cd_instance_type] = Asset::CloudDiscoveryDataConstants::INSTANCE_TYPE_LIST.sample
      @props[:public_address] = Faker::Internet.ip_v6_address
      @props[:vm_state] = %w(Failed Running Disabled Stopped).sample
      @props[:private_address] = Faker::Internet.ip_v4_address
      @props[:item_name] = Faker::Name.last_name
      @props[:os_name] = %w(Windows Linux).sample
      @vm_machine_props[:data] = @props
      @current_vm.push(@vm_machine_props)
      @current_vm.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      @payload.push(@current_vm)
    end
    @vm_payload[:payload] = @payload
    @vm_payload
  end
  # rubocop:enable Metrics/AbcSize
  def make_azure_vm_payload
    @azure_props = { type: 'AZURE' }
    @props = {}
    @props[:subscription_id] = SecureRandom.uuid
    @props[:publisher] = Faker::Lorem.characters(number: 5)
    @props[:offer] = Faker::Lorem.characters(number: 6)
    @props[:sku] = Faker::Lorem.characters(number: 4)
    @props[:os_disk_name] = Faker::Name.last_name
    @props[:computer_name] = Faker::Name.first_name
    @props[:resource_uri] = Faker::Internet.url
    @azure_props[:data] = @props
    @azure_props
  end

  def get_azure_vm_payload
    azure_vm = make_vm_payload('AZURE')
    azure_vm[:metadata][:sub_category] = 'AZURE'
    azure_vm[:payload].each do |each_payload|
      each_payload.push(make_azure_vm_payload)
    end
    azure_vm
  end

  def make_aws_vm_payload
    @aws_props = { type: 'AWS' }
    @props = {}
    @props[:instance_id] = SecureRandom.base64(8).gsub('/', '_').gsub(/=+$/, '')
    @props[:account_id] = Faker::Lorem.characters(number: 5)
    @props[:ami_launch_index] = Random.rand(1)
    @props[:image_id] = Faker::Lorem.characters(number: 6)
    @props[:monitoring_state] = Faker::Lorem.characters(number: 5)
    @props[:private_dns_name] = Faker::Lorem.characters(number: 10)
    @props[:public_dns_name] = Faker::Lorem.characters(number: 200)
    @aws_props[:data] = @props
    @aws_props
  end

  def get_aws_vm_payload
    aws_vm = make_vm_payload('AWS')
    aws_vm[:metadata][:sub_category] = 'AWS'
    aws_vm[:payload].each do |each_payload|
      each_payload.push(make_aws_vm_payload)
    end
    aws_vm
  end

  def get_vmware_vcenter_vm_payload
    vmware_vcenter = make_vm_payload('VMWARE_VCENTER')
    vmware_vcenter[:metadata][:sub_category] = 'VMWARE_VCENTER'
    vmware_vcenter[:payload].each do |each_payload|
      each_payload.push(make_vmware_vcenter_vm_payload)
    end
    vmware_vcenter
  end

  def make_vmware_vcenter_vm_payload
    @vmware_vcenter_props = { type: 'VMWARE_VCENTER'}
    @props = {}
    @props[:hostname] = Faker::Internet.url
    @props[:datacenter] = Faker::Name.name
    @props[:cluster] = Faker::Name.name
    @props[:resource_group] = Faker::Name.name
    @props[:folder] = Faker::Name.name
    @props[:datastore] = Faker::Name.name
    @props[:num_of_cpu] = Random.rand(100)
    @props[:cd_memory_size] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
    @props[:bios_uuid] = SecureRandom.uuid
    @props[:moid] = SecureRandom.uuid
    @props[:instance_uuid] = SecureRandom.uuid
    @props[:vcenter_instance_uuid] = SecureRandom.uuid
    @props[:guest_full_name] = Faker::Name.name
    @props[:version] = Faker::Name.name
    @props[:template] = Random.rand(2) > 0
    @vmware_vcenter_props[:data] = @props
    @vmware_vcenter_props
  end

  # rubocop:disable Metrics/AbcSize
  def make_disk_payload(provider)
    @disk_payload = {}
    @disk_payload[:metadata] = common_metadata
    @disk_payload[:metadata][:action] = 'UPSERT_DISK'
    @disk_payload[:metadata][:payload_type] = 'DISK'
    @payload = []
    5.times do
      id = SecureRandom.base64(8).gsub('/', '_').gsub(/=+$/, '')
      @current_disk = []
      @disk_machine_props = { type: 'VOLUME' }
      @props = {}
      @props[:item_name] = id
      @props[:item_id] = id
      @props[:volume_type] = Faker::Name.name
      @props[:region] = Faker::Name.name
      @props[:cd_availability_zone] = Faker::Name.name
      @props[:volume_size] = Random.rand(100)
      @props[:volume_state] = Faker::Name.name
      @props[:iops] = Random.rand(3)
      @props[:creation_timestamp] = Date.current.iso8601
      @disk_machine_props[:data] = @props
      @current_disk.push(@disk_machine_props)
      @current_disk.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      @payload.push(@current_disk)
    end
    @disk_payload[:payload] = @payload
    @disk_payload
  end
  # rubocop:enable Metrics/AbcSize

  def make_azure_disk_payload
    @azure_props = { type: 'AZURE' }
    @props = {}
    @props[:resource_uri] = Faker::Lorem.characters(number: 200)
    @props[:name] = Faker::Name.name
    @props[:subscription_id] = SecureRandom.base64(8).gsub('/', '_').gsub(/=+$/, '')
    @props[:zones] = Faker::Name.name
    @props[:sku_name] = Faker::Name.name
    @props[:disk_mbps_read_write] = Random.rand(3)
    @props[:max_shares] = Random.rand(1)
    @props[:disk_tier] = Faker::Name.name
    @azure_props[:data] = @props
    @azure_props
  end

  def make_vmware_vcenter_disk_payload
    @vmware_vcenter_props = { type: 'VMWARE_VCENTER' }
    @props = {}
    @props[:datacenter] = Faker::Name.name
    @props[:cluster] = Faker::Name.name
    @props[:cd_status] = Faker::Name.name
    @props[:vdisk_id] = SecureRandom.uuid
    @props[:key] = Random.rand(100)
    @props[:unit_number] = Random.rand(100)
  end

  def get_azure_disk_payload
    azure_disk = make_disk_payload('AZURE')
    azure_disk[:metadata][:sub_category] = 'AZURE'
    azure_disk[:payload].each do |each_payload|
      each_payload.push(make_azure_disk_payload)
    end
    azure_disk
  end

  def get_vmware_vcenter_disk_payload
    vmware_vcenter_disk = make_disk_payload('VMWARE_VCENTER')
    vmware_vcenter_disk[:metadata][:sub_category] = 'VMWARE_VCENTER'
    vmware_vcenter_disk[:payload].each do |each_payload|
      each_payload.push(make_vmware_vcenter_disk_payload)
    end
    vmware_vcenter_disk
  end

  def make_host_payload(provider)
    @host_payload = {}
    @host_payload[:metadata] = common_metadata
    @host_payload[:metadata][:action] = 'UPSERT_HOST'
    @host_payload[:metadata][:payload_type] = 'HOST'
    @payload = []
    5.times do
      @current_host = []
      @host_machine_props = { type: 'HOST' }
      @props = {}
      @props[:item_id] = SecureRandom.uuid
      @props[:item_name] = Faker::Name.name
      @props[:cd_memory_size] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
      @props[:cpu_core_count] = Random.rand(100)
      @props[:state] = ['Powered Off', 'Powered On', 'Stand By', 'Unknown'].sample
      @props[:ip_address] = Faker::Internet.ip_v4_address
      @props[:creation_timestamp] = Date.current.iso8601
      @host_machine_props[:data] = @props
      @current_host.push(@host_machine_props)
      @current_host.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      @payload.push(@current_host)
    end
    @host_payload[:payload] = @payload
    @host_payload
  end

  def make_vmware_vcenter_host_payload
    @vmware_vcenter_props = { type: 'VMWARE_VCENTER'}
    @props = {}
    @props[:datacenter] = Faker::Name.name
    @props[:cluster] = Faker::Name.name
    @props[:resource_group] = Faker::Name.name
    @props[:folder] = Faker::Name.name
    @props[:datastore] = Faker::Name.name
    @props[:hypervisor] = Faker::Name.name
    @props[:connection_state] = ['Connected', 'Disconnected', 'Not Responding'].sample
    @props[:cd_cpu_speed] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
    @props[:os_type] = Faker::Name.name
    @props[:bios_uuid] = SecureRandom.uuid
    @props[:moid] = SecureRandom.uuid
    @props[:instance_uuid] = SecureRandom.uuid
    @props[:cd_serial_number] = Faker::Name.name
    @props[:product_line_id] = Faker::Name.name
    @props[:cd_vendor] = Faker::Name.name
    @vmware_vcenter_props[:data] = @props
    @vmware_vcenter_props
  end

  def get_vmware_vcenter_host_payload
    vmware_vcenter_host = make_host_payload('VMWARE_VCENTER')
    vmware_vcenter_host[:metadata][:sub_category] = 'VMWARE_VCENTER'
    vmware_vcenter_host[:payload].each do |each_payload|
      each_payload.push(make_vmware_vcenter_host_payload)
    end
    vmware_vcenter_host
  end

  def get_relations_payload(vm_payload, disk_payload)
    vm_ids = vm_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    disk_ids = disk_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    vm_ids.each_index do |count|
      payload.push(build_relations_payload vm_ids[count], disk_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  # Relations payload
  def build_relations_metadata
    @relations_payload = {}
    @relations_payload[:metadata] = common_metadata
    @relations_payload[:metadata][:action] = 'CREATE_RELATION'
    @relations_payload[:metadata][:payload_type] = 'ASSET RELATIONS'
    @relations_payload
  end

  def build_relations_payload(vm_id, disk_id)
    @current_relation = {}
    @current_relation[:parent] = { type: 'VIRTUAL_MACHINE', id: vm_id }
    @current_relation[:forward_relation] = 'HAS'
    @current_relation[:backward_relation] = 'Is Attached To'
    @current_relation[:child] = [{ type: 'VOLUME', id: disk_id }]
    @current_relation
  end

  # Deletion flow payload
  def build_delete_assets_payload(assets_list)
    deleted_assets_payload = {}
    deleted_assets_payload[:metadata] = common_metadata
    deleted_assets_payload[:metadata][:action] = 'DELETE_ASSET'
    deleted_assets_payload[:metadata][:sub_category] = 'AZURE'
    deleted_assets_payload[:metadata][:payload_type] = 'VIRTUAL_MACHINE'
    deleted_assets_payload[:payload] = assets_list
    deleted_assets_payload
  end

  # Host VM relation payload
  def get_host_vm_relations_payload(host_payload, vm_payload)
    host_ids = host_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    vm_ids = vm_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    host_ids.each_index do |count|
      payload.push(build_host_vm_relations_payload host_ids[count], vm_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  def build_host_vm_relations_payload(host_id, vm_id)
    @current_relation = {}
    @current_relation[:parent] = { type: 'HOST', id: host_id }
    @current_relation[:forward_relation] = 'Has Registered'
    @current_relation[:backward_relation] = 'Is Registered On'
    @current_relation[:child] = [{ type: 'VIRTUAL_MACHINE', id: vm_id }]
    @current_relation
  end

  def get_rel_map
    relation_map = {
      'Has' => 'Is Attached To',
      'Has Registered' => 'Is Registered On'
    }.freeze
    relation_map.freeze
  end

  def fetch_relation_type_ids(relation_type_ids)
    get_rel_map.map { |k, v| relation_type_ids["#{k.parameterize.underscore}-#{v.parameterize.underscore}"] = Account.current.relationship_types.where('forward_relationship in (?) AND backward_relationship in (?)', k, v).first.id }
    relation_type_ids
  end

  def construct_probe_asset_payload(args)
    {
          'items' => [
            {
              'Device' => {'uuid' => '4C4C4544-0059-3010-8031-B6C04F474332', 'serial_number' => args[:serial_number] || Time.zone.now.strftime('%s%L'), 'model' => 'Latitude E5470', 'manufacturer' => 'Dell Inc.', 'type' => 'Laptop', 'name' => "DESKTOP-#{Faker::Name.name}" + Time.zone.now.strftime('%s'), 'has_agent' => false, 'display_id' => '0'},
              'ComputerInfo' => {'bios' => 'DELL - 1072009', 'fqdnDomain' => 'WORKGROUP', 'netbiosDomain' => 'DESKTOP-NTQD9V4', 'total_virtual_memory' => '9.13568878173828', 'total_physical_memory' => '7.88568878173828'},
              'OperatingSystem' => {'os_version' => '10.0.15063', 'os' => 'Microsoft Windows 10 Pro', 'os_service_pack' => '0.0'},
              'user' => {'fqdnDomain' => 'WORKGROUP', 'netbiosDomain' => 'DESKTOP-NTQD9V4', 'sAMAccountName' => 'User'},
              'Components' => {
                 'logical_drive' => [{'drive_name' => 'C', 'file_type' => 'NTFS', 'capacity' => '465', 'drive_type' => 'Local', 'free_space' => '378'}],
                 'processor' => [{'model' => 'Intel(R) Core(TM) i5-6200U CPU @ 2.30GHz', 'manufacturer' => 'GenuineIntel', 'no_of_cores' => '2', 'cpu_speed' => '2.4'}],
                 'network_adapter' => [{'nic' => ' Intel(R) Dual Band Wireless-AC 8260', 'mac_address' => 'F0:D5:BF:FB:97:E4', 'ip_addr' => '192.168.63.65', 'dhcp_enabled' => 'True'}],
                 'memory' => [{'speed' => '2133 Mhz', 'capacity' => '8', 'socket' => 'DIMM A', 'memory_type' => 'RDRAM'}]
              },
              'Softwares' => {
                'applications' => [{'softwareLocation' => 'C:Program Files (x86)GoogleChromeApplication', 'softwarePublisher' => 'Google Inc.', 'softwareName' => args[:software_name] || 'Google Chrome', 'softwareInstallDate' => '20161220', 'softwareVersion' => '59.0.3071.115', 'operatingSystem' => 'false' }]
              },
              'AuditInfo' => {
                'last_scan_time' => '1502188217495', 'last_scan_status' => '0', 'last_successful_audit_time' => '1502188217495'
              },
              'CloudInfo' => {
                'provider' => args[:cloud_info][:provider], 'instance_id' => args[:cloud_info][:instance_id]
              }
            }
          ],
          'probe' => {}
    }
  end

  def swap_cloud_and_vcenter_index(vmware_vcenter_payload)
    temp = vmware_vcenter_payload[:payload][0][1]
    vmware_vcenter_payload[:payload][0][1] = vmware_vcenter_payload[:payload][0][2]
    vmware_vcenter_payload[:payload][0][2] = temp
  end

  def get_asset_cleanup_payload(payload, start_time)
    asset_cleanup_payload = {}
    asset_cleanup_payload[:metadata] = payload[:metadata]
    asset_cleanup_payload[:metadata][:action] = 'CLEANUP_ASSET'
    asset_cleanup_payload[:metadata][:payload_type] = 'CLEANUP_ASSET'
    asset_cleanup_payload[:payload] = {
      data: {
        transaction_id: payload[:metadata][:trace_id],
        account_id: payload[:metadata][:account_id],
        config_id: payload[:metadata][:config_id],
        transaction_start_time: start_time
      }
    }
    asset_cleanup_payload
  end
end
