# frozen_string_literal: true
module Asset::ImageSpecHelper
  def get_aws_image_payload
    aws_image = make_image_payload('AWS')
    aws_image[:metadata][:sub_category] = 'AWS'
    aws_image[:payload].each do |each_payload|
      each_payload.push(make_aws_image_payload)
    end
    aws_image
  end

  def make_image_payload(provider)
    @image_payload = {}
    @image_payload[:metadata] = common_metadata
    @image_payload[:metadata][:action] = 'UPSERT_IMAGE'
    @image_payload[:metadata][:payload_type] = 'IMAGE'
    @payload = []
    5.times do
      @current_image = []
      @image_props = { type: 'IMAGE' }
      @props = {}
      @props[:item_id] = SecureRandom.uuid
      @props[:item_name] = Faker::Name.name
      @props[:image_source] = Faker::Lorem.characters(number: 30)
      @props[:guest_os] = ['Windows', 'Linux', ''].sample
      @image_props[:data] = @props
      @current_image.push(@image_props)
      @current_image.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      @payload.push(@current_image)
    end
    @image_payload[:payload] = @payload
    @image_payload
  end

  def make_aws_image_payload
    @aws_props = { type: 'AWS' }
    @props = {}
    @props[:creation_date] = Date.current.iso8601
    @props[:image_type] = Faker::Name.name
    @props[:state] = %w(available pending failed).sample
    @props[:hypervisor] = Faker::Name.name
    @props[:root_device_name] = Faker::Name.name
    @props[:root_device_type] = Faker::Name.name
    @props[:virtualization_type] = Faker::Name.name
    @props[:public] = [true, false].sample
    @aws_props[:data] = @props
    @aws_props
  end

  def get_azure_image_payload
    azure_image = make_image_payload('AZURE')
    azure_image[:metadata][:sub_category] = 'AZURE'
    azure_image[:payload].each do |each_payload|
      each_payload.push(make_azure_image_payload)
    end
    azure_image
  end

  def make_azure_image_payload
    @azure_props = { type: 'AZURE' }
    @props = {}
    @props[:resource_type] = Faker::Name.name
    @props[:os_state] = %w(Generalized Specialized).sample
    @props[:provisioning_state] =  Faker::Name.name
    @props[:resource_group] = Faker::Name.name
    @props[:subscription_id] = Faker::Name.name
    @azure_props[:data] = @props
    @azure_props
  end

  def get_vmware_vcenter_image_payload
    vmware_vcenter_image = make_image_payload('VMWARE_VCENTER')
    vmware_vcenter_image[:metadata][:sub_category] = 'VMWARE_VCENTER'
    vmware_vcenter_image[:payload].each do |each_payload|
      each_payload.push(make_vmware_vcenter_image_payload)
    end
    vmware_vcenter_image
  end

  def make_vmware_vcenter_image_payload
    @vmware_vcenter_props = { type: 'VMWARE_VCENTER' }
    @props = vmware_image_payload_string
    @vmware_vcenter_props[:data] = @props
    @vmware_vcenter_props
  end

  def vmware_image_payload_string
    @props = vmware_image_payload_num
    @props[:hostname] = Faker::Internet.url
    @props[:datacenter] = Faker::Name.name
    @props[:cluster] = Faker::Name.name
    @props[:resource_group] = Faker::Name.name
    @props[:folder] = Faker::Name.name
    @props[:datastore] = Faker::Name.name
    @props[:guest_full_name] = Faker::Name.name
    @props[:version] = Faker::Name.name
    @props
  end

  def vmware_image_payload_num
    @props = {}
    @props[:num_of_cpu] = Random.rand(100)
    @props[:cd_memory_size] = Faker::Number.decimal(l_digits: 3, r_digits: 2)
    @props[:bios_uuid] = SecureRandom.uuid
    @props[:moid] = SecureRandom.uuid
    @props[:instance_uuid] = SecureRandom.uuid
    @props[:vcenter_instance_uuid] = SecureRandom.uuid
    @props
  end
end
