# frozen_string_literal: true
module Asset::VmwareVcenterCloudDiscoveryDcDsNetRpSpecHelper
  def make_datacenter_payload(provider)
    datacenter_payload = {}
    datacenter_payload[:metadata] = common_metadata
    datacenter_payload[:metadata][:action] = 'UPSERT_DATACENTER'
    datacenter_payload[:metadata][:payload_type] = 'CD_DATACENTER'

    payload = []
    5.times do
      id = SecureRandom.base64(8).gsub('/', '_').gsub(/=+$/, '')
      current_datacenter = []
      datacenter_props = {type: 'CD_DATACENTER'}
      props = {}
      props[:item_id] = id
      props[:item_name] = id
      props[:state] = Faker::Name.name
      datacenter_props[:data] = props
      current_datacenter.push(datacenter_props)
      current_datacenter.push({type: 'CLOUD', data: make_cloud_props(provider)})
      payload.push(current_datacenter)
    end
    datacenter_payload[:payload] = payload
    datacenter_payload
  end

  def make_vmware_vcenter_datacenter_payload
    vmware_vcenter_props = {type: 'VMWARE_VCENTER'}
    props = {}
    props[:datastores] = Random.rand(100)
    props[:networks] = Random.rand(100)
    props[:clusters] = Random.rand(100)
    props[:hosts] = Random.rand(100)
    props[:virtual_machines] = Random.rand(100)
    props[:datastore_folder] = Faker::Name.name
    props[:network_folder] = Faker::Name.name
    props[:host_folder] = Faker::Name.name
    props[:virtual_machine_folder] = Faker::Name.name
    props[:total_cpu] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
    props[:total_memory] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
    props[:total_storage] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
    props[:moid] = Faker::Name.name
    vmware_vcenter_props[:data] = props
    vmware_vcenter_props
  end

  def get_vmware_vcenter_datacenter_payload
    vmware_vcenter_datacenter = make_datacenter_payload('VMWARE_VCENTER')
    vmware_vcenter_datacenter[:metadata][:sub_category] = 'VMWARE_VCENTER'
    vmware_vcenter_datacenter[:payload].each do |each_payload|
      each_payload.push(make_vmware_vcenter_datacenter_payload)
    end
    vmware_vcenter_datacenter
  end

  def make_datastore_payload(provider)
    datastore_payload = {}
    datastore_payload[:metadata] = common_metadata
    datastore_payload[:metadata][:action] = 'UPSERT_DATASTORE'
    datastore_payload[:metadata][:payload_type] = 'DATASTORE'

    payload = []
    5.times do
      id = SecureRandom.base64(8).gsub('/', '_').gsub(/=+$/, '')
      current_datastore = []
      datastore_props = {type: 'DATASTORE'}
      props = {}
      props[:item_id] = id
      props[:item_name] = id
      props[:state] = Faker::Name.name
      props[:capacity] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
      props[:free_space] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
      props[:connection_state] = Faker::Name.name
      datastore_props[:data] = props
      current_datastore.push(datastore_props)
      current_datastore.push({type: 'CLOUD', data: make_cloud_props(provider)})
      payload.push(current_datastore)
    end
    datastore_payload[:payload] = payload
    datastore_payload
  end

  def make_vmware_vcenter_datastore_payload
    vmware_vcenter_props = {type: 'VMWARE_VCENTER'}
    props = {}
    props[:hosts] = Random.rand(100)
    props[:virtual_machines] = Random.rand(100)
    props[:datastore_type] = Faker::Name.name
    props[:url] = Faker::Name.name
    props[:max_virtual_disk_capacity] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
    props[:multiple_host_access] = Random.rand(2) > 0
    props[:last_updated] = Date.current.iso8601
    props[:max_memory_file_size] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
    props[:max_file_size] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
    props[:container_id] = SecureRandom.uuid
    props[:moid] = Faker::Name.name
    vmware_vcenter_props[:data] = props
    vmware_vcenter_props
  end

  def get_vmware_vcenter_datastore_payload
    vmware_vcenter_datastore = make_datastore_payload('VMWARE_VCENTER')
    vmware_vcenter_datastore[:metadata][:sub_category] = 'VMWARE_VCENTER'
    vmware_vcenter_datastore[:payload].each do |each_payload|
      each_payload.push(make_vmware_vcenter_datastore_payload)
    end
    vmware_vcenter_datastore
  end

  # Datacenter Datastore relation payload
  def get_datacenter_datastore_relations_payload(datacenter_payload, datastore_payload)
    datacenter_ids = datacenter_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    datastore_ids = datastore_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    datacenter_ids.each_index do |count|
      payload.push(build_datacenter_datastore_relations_payload datacenter_ids[count], datastore_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  def build_datacenter_datastore_relations_payload(datacenter_id, datastore_id)
    current_relation = {}
    current_relation[:parent] = {type: 'CD_DATACENTER', id: datacenter_id}
    current_relation[:forward_relation] = 'Used By'
    current_relation[:backward_relation] = 'Uses'
    current_relation[:child] = [{type: 'DATASTORE', id: datastore_id}]
    current_relation
  end

  # Datacenter VM relation payload
  def get_datacenter_vm_relations_payload(datacenter_payload, vm_payload)
    datacenter_ids = datacenter_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    vm_ids = vm_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    datacenter_ids.each_index do |count|
      payload.push(build_datacenter_vm_relations_payload datacenter_ids[count], vm_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  def build_datacenter_vm_relations_payload(datacenter_id, vm_id)
    current_relation = {}
    current_relation[:parent] = {type: 'CD_DATACENTER', id: datacenter_id}
    current_relation[:forward_relation] = 'Contains'
    current_relation[:backward_relation] = 'Contained By'
    current_relation[:child] = [{type: 'VIRTUAL_MACHINE', id: vm_id}]
    current_relation
  end

  # Datacenter Host relation payload
  def get_datacenter_host_relations_payload(datacenter_payload, host_payload)
    datacenter_ids = datacenter_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    host_ids = host_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    datacenter_ids.each_index do |count|
      payload.push(build_datacenter_host_relations_payload datacenter_ids[count], host_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  def build_datacenter_host_relations_payload(datacenter_id, host_id)
    current_relation = {}
    current_relation[:parent] = {type: 'CD_DATACENTER', id: datacenter_id}
    current_relation[:forward_relation] = 'Contains'
    current_relation[:backward_relation] = 'Contained By'
    current_relation[:child] = [{type: 'HOST', id: host_id}]
    current_relation
  end

  # Datastore Host relation payload
  def get_datastore_host_relations_payload(datastore_payload, host_payload)
    datastore_ids = datastore_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    host_ids = host_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    datastore_ids.each_index do |count|
      payload.push(build_datacenter_host_relations_payload datastore_ids[count], host_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  def build_datastore_host_relations_payload(datastore_id, host_id)
    current_relation = {}
    current_relation[:parent] = {type: 'DATASTORE', id: datastore_id}
    current_relation[:forward_relation] = 'Used By'
    current_relation[:backward_relation] = 'Uses'
    current_relation[:child] = [{type: 'HOST', id: host_id}]
    current_relation
  end

  # Datastore Host relation payload
  def get_datastore_vm_relations_payload(datastore_payload, vm_payload)
    datastore_ids = datastore_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    vm_ids = vm_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    datastore_ids.each_index do |count|
      payload.push(build_datastore_vm_relations_payload datastore_ids[count], vm_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  def build_datastore_vm_relations_payload(datastore_id, vm_id)
    current_relation = {}
    current_relation[:parent] = {type: 'DATASTORE', id: datastore_id}
    current_relation[:forward_relation] = 'Provides storage for'
    current_relation[:backward_relation] = 'Stored on'
    current_relation[:child] = [{type: 'VIRTUAL_MACHINE', id: vm_id}]
    current_relation
  end

  def make_network_payload(provider)
    network_payload = {}
    network_payload[:metadata] = common_metadata
    network_payload[:metadata][:action] = 'UPSERT_NETWORK'
    network_payload[:metadata][:payload_type] = 'CD_NETWORK'

    payload = []
    5.times do
      id = SecureRandom.base64(8).gsub('/', '_').gsub(/=+$/, '')
      current_network = []
      network_props = {type: 'CD_NETWORK'}
      props = {}
      props[:item_id] = id
      props[:item_name] = id
      props[:state] = Faker::Name.name
      props[:connection_state] = Faker::Name.name
      network_props[:data] = props
      current_network.push(network_props)
      current_network.push({type: 'CLOUD', data: make_cloud_props(provider)})
      payload.push(current_network)
    end
    network_payload[:payload] = payload
    network_payload
  end

  def make_vmware_vcenter_network_payload
    vmware_vcenter_props = {type: 'VMWARE_VCENTER'}
    props = {}
    props[:hosts] = Random.rand(100)
    props[:virtual_machines] = Random.rand(100)
    props[:ip_pool_id] = Faker::Name.name
    props[:ip_pool_name] = Faker::Name.name
    props[:moid] = Faker::Name.name
    vmware_vcenter_props[:data] = props
    vmware_vcenter_props
  end

  def get_vmware_vcenter_network_payload
    vmware_vcenter_network = make_network_payload('VMWARE_VCENTER')
    vmware_vcenter_network[:metadata][:sub_category] = 'VMWARE_VCENTER'
    vmware_vcenter_network[:payload].each do |each_payload|
      each_payload.push(make_vmware_vcenter_network_payload)
    end
    vmware_vcenter_network
  end

  # Datacenter Network relation payload
  def get_datacenter_network_relations_payload(datacenter_payload, network_payload)
    datacenter_ids = datacenter_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    network_ids = network_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    datacenter_ids.each_index do |count|
      payload.push(build_datacenter_network_relations_payload datacenter_ids[count], network_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  def build_datacenter_network_relations_payload(datacenter_id, network_id)
    current_relation = {}
    current_relation[:parent] = {type: 'CD_DATACENTER', id: datacenter_id}
    current_relation[:forward_relation] = 'Contains'
    current_relation[:backward_relation] = 'Contained By'
    current_relation[:child] = [{type: 'CD_NETWORK', id: network_id}]
    current_relation
  end

  # Network Host relation payload
  def get_network_host_relations_payload(network_payload, host_payload)
    network_ids = network_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    host_ids = host_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    network_ids.each_index do |count|
      payload.push(build_network_host_relations_payload network_ids[count], host_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  def build_network_host_relations_payload(network_id, host_id)
    current_relation = {}
    current_relation[:parent] = {type: 'CD_NETWORK', id: network_id}
    current_relation[:forward_relation] = 'Provides'
    current_relation[:backward_relation] = 'Provided By'
    current_relation[:child] = [{type: 'HOST', id: host_id}]
    current_relation
  end

  # Network VM relation payload
  def get_network_vm_relations_payload(network_payload, vm_payload)
    network_ids = network_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    vm_ids = vm_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    network_ids.each_index do |count|
      payload.push(build_network_vm_relations_payload network_ids[count], vm_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  def build_network_vm_relations_payload(network_id, vm_id)
    current_relation = {}
    current_relation[:parent] = {type: 'CD_NETWORK', id: network_id}
    current_relation[:forward_relation] = 'Connects'
    current_relation[:backward_relation] = 'Connected By'
    current_relation[:child] = [{type: 'VIRTUAL_MACHINE', id: vm_id}]
    current_relation
  end

  # ResourcePool Payload
  def make_resourcepool_payload(provider)
    resourcepool_payload = {}
    resourcepool_payload[:metadata] = common_metadata
    resourcepool_payload[:metadata][:action] = 'UPSERT_RESOURCEPOOL'
    resourcepool_payload[:metadata][:payload_type] = 'RESOURCEPOOL'
    resourcepool_payload[:metadata][:subcategory] = provider

    payload = []
    5.times do
      id = SecureRandom.base64(8).gsub('/', '_').gsub(/=+$/, '')
      current_resourcepool = []
      resourcepool_props = {type: 'RESOURCEPOOL'}
      props = {}
      props[:item_id] = id
      props[:item_name] = id
      props[:state] = Faker::Name.name
      props[:last_updated] = Date.current.iso8601
      resourcepool_props[:data] = props
      current_resourcepool.push(resourcepool_props)
      current_resourcepool.push({type: 'CLOUD', data: make_cloud_props(provider)})
      payload.push(current_resourcepool)
    end
    resourcepool_payload[:payload] = payload
    resourcepool_payload
  end

  def make_vmware_vcenter_resourcepool_payload
    vmware_vcenter_props = {type: 'VMWARE_VCENTER'}
    props = {}
    props[:cpu_max_usage] = Faker::Name.name
    props[:cpu_reservation_usage] = Faker::Name.name
    props[:memory_max_usage] = Faker::Name.name
    props[:memory_reservation_usage] = Faker::Name.name
    props[:moid] = Faker::Name.name

    vmware_vcenter_props[:data] = props
    vmware_vcenter_props
  end

  def get_vmware_vcenter_resourcepool_payload
    vmware_vcenter_resourcepool = make_resourcepool_payload('VMWARE_VCENTER')
    vmware_vcenter_resourcepool[:metadata][:sub_category] = 'VMWARE_VCENTER'
    vmware_vcenter_resourcepool[:payload].each do |each_payload|
      each_payload.push(make_vmware_vcenter_resourcepool_payload)
    end
    vmware_vcenter_resourcepool
  end

  # ResourcePool VM relation payload
  def get_resourcepool_vm_relations_payload(resourcepool_payload, vm_payload)
    resourcepool_ids = resourcepool_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    vm_ids = vm_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    resourcepool_ids.each_index do |count|
      payload.push(build_resourcepool_vm_relations_payload resourcepool_ids[count], vm_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  def build_resourcepool_vm_relations_payload(resourcepool_id, vm_id)
    current_relation = {}
    current_relation[:parent] = {type: 'RESOURCEPOOL', id: resourcepool_id}
    current_relation[:forward_relation] = 'Defines Resources for'
    current_relation[:backward_relation] = 'Gets Resources from'
    current_relation[:child] = [{type: 'VIRTUAL_MACHINE', id: vm_id}]
    current_relation
  end

  # ResourcePool Child-ResourcePool relation payload
  def get_resourcepool_child_resourcepool_relations_payload(resourcepool_payload, child_resourcepool_payload)
    resourcepool_ids = resourcepool_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    child_resourcepool_ids = child_resourcepool_payload[:payload].first(2).map { |s| s[0][:data][:item_id] }
    relations_payload = build_relations_metadata
    payload = []
    resourcepool_ids.each_index do |count|
      payload.push(build_resourcepool_child_resourcepool_relations_payload resourcepool_ids[count], child_resourcepool_ids[count])
    end
    relations_payload[:payload] = payload
    relations_payload
  end

  def build_resourcepool_child_resourcepool_relations_payload(resourcepool_id, child_resourcepool_id)
    current_relation = {}
    current_relation[:parent] = {type: 'RESOURCEPOOL', id: resourcepool_id}
    current_relation[:forward_relation] = 'Contains'
    current_relation[:backward_relation] = 'Contained By'
    current_relation[:child] = [{type: 'RESOURCEPOOL', id: child_resourcepool_id}]
    current_relation
  end
end
