# frozen_string_literal: true
module Asset::NiSpecHelper
  def get_aws_ni_payload
    aws_ni = make_ni_payload('AWS')
    aws_ni[:metadata][:sub_category] = 'AWS'
    aws_ni[:payload].each do |each_payload|
      each_payload.push(make_aws_ni_payload)
    end
    aws_ni
  end

  def make_ni_payload(provider)
    @ni_payload = {}
    @ni_payload[:metadata] = common_metadata
    @ni_payload[:metadata][:action] = 'UPSERT_NETWORK_INTERFACE'
    @ni_payload[:metadata][:payload_type] = 'NETWORK_INTERFACE'
    @payload = []
    5.times do
      @current_lb = []
      @ni_props = { type: 'NETWORK_INTERFACE' }
      @props = {}
      @props[:item_id] = SecureRandom.uuid
      @props[:item_name] = Faker::Name.first_name
      @props[:mac_address] = Faker::Internet.mac_address
      @props[:public_dns_name] = Faker::Internet.domain_word
      @props[:private_ip_address] = Faker::Internet.ip_v4_address
      # @props[:subnet_id] = SecureRandom.uuid
      @props[:public_dns] = Faker::Internet.domain_name
      @ni_props[:data] = @props
      @current_lb.push(@ni_props)
      @current_lb.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      @payload.push(@current_lb)
    end
    @ni_payload[:payload] = @payload
    @ni_payload
  end

  def make_aws_ni_payload
    @aws_props = { type: 'AWS' }
    @props = {}
    @props[:attachment_time] = Time.now.utc
    @props[:attachment_id] = SecureRandom.uuid
    @props[:delete_on_termination] = Time.now.utc
    @props[:network_card_index] = Random.rand(3)
    @props[:instance_id] = SecureRandom.uuid
    @props[:attachment_status] = %w(attaching attached detaching detached).sample
    @props[:ipv6_addresses] = Faker::Internet.ip_v6_address
    @props[:owner_id] = SecureRandom.uuid
    @props[:secondary_private_ip] = Faker::Internet.ip_v4_address
    @props[:private_dns_name] = Faker::Internet.domain_name
    @props[:secondary_private_dns_names] = Faker::Internet.domain_name
    # @props[:public_ip] = Faker::Internet.ip_v4_address
    @props[:requester_id] = SecureRandom.uuid
    @props[:requester_managed] = Random.rand(2) > 0
    @props[:source_destination_check] = Random.rand(2) > 0
    @props[:vpc_id] = SecureRandom.uuid
    @aws_props[:data] = @props
    @aws_props
  end

  def get_azure_ni_payload
    azure_sg = make_ni_payload('AZURE')
    azure_sg[:metadata][:sub_category] = 'AZURE'
    azure_sg[:payload].each do |each_payload|
      each_payload.push(make_azure_public_ip_payload)
    end
    azure_sg
  end

  def make_azure_ni_payload
    @azure_props = { type: 'AZURE' }
    @props = {}
    @props[:resource_uri] = Faker::Internet.url
    @props[:cd_provisioning_state] = %w(Deleting Failed Succeeded Updating).sample
    @props[:primary] = Random.rand(2) > 0
    @props[:nic_type] = %w(Standard, Global).sample
    @props[:resource_type] = 'Microsoft.Network/networkInterfaces'
    @props[:resource_group] = Faker::Name.first_name
    @props[:subscription_id] = SecureRandom.uuid
    @azure_props[:data] = @props
    @azure_props
  end
end
