# frozen_string_literal: true
module Cmdb::SubnetSpecHelper
  def get_aws_subnet_payload
    aws_subnet = make_subnet_payload('AWS')
    aws_subnet[:metadata][:sub_category] = 'AWS'
    aws_subnet[:payload].each do |each_payload|
      each_payload.push(make_aws_subnet_payload)
    end
    aws_subnet
  end

  def make_subnet_payload(provider)
    @subnet_payload = {}
    @subnet_payload[:metadata] = common_metadata
    @subnet_payload[:metadata][:action] = 'UPSERT_SUBNET'
    @subnet_payload[:metadata][:payload_type] = 'SUBNET'
    @payload = []
    5.times do
      @current_subnet = []
      @subnet_props = { type: 'SUBNET' }
      @props = {}
      @props[:item_id] = SecureRandom.uuid
      @props[:item_name] = Faker::Name.name
      @props[:cidr_block] = Faker::Internet.ip_v4_address
      @subnet_props[:data] = @props
      @current_subnet.push(@subnet_props)
      @current_subnet.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      @payload.push(@current_subnet)
    end
    @subnet_payload[:payload] = @payload
    @subnet_payload
  end

  def make_aws_subnet_payload
    @aws_props = { type: 'AWS' }
    @props = {}
    @props[:available_ip_address_count] = Faker::Lorem.characters(number: 5)
    @props[:state] = %w(active provisioning active_impaired failed).sample
    @props[:vpc_id] = Faker::Name.name
    @props[:owner_id] = Faker::Name.name

    @aws_props[:data] = @props
    @aws_props
  end

  def get_azure_subnet_payload
    azure_subnet = make_subnet_payload('AZURE')
    azure_subnet[:metadata][:sub_category] = 'AZURE'
    azure_subnet[:payload].each do |each_payload|
      each_payload.push(make_azure_subnet_payload)
    end
    azure_subnet
  end

  def make_azure_subnet_payload
    @azure_props = { type: 'AZURE' }
    @props = {}
    @props[:provisioning_state] = %w(Deleting Failed Succeeded Updating).sample
    @props[:resource_type] = Faker::Name.name
    @props[:resource_group] = Faker::Name.name
    @props[:subscription_id] = SecureRandom.uuid
    @props[:network_name] = Faker::Internet.domain_name
    @azure_props[:data] = @props
    @azure_props
  end
end
