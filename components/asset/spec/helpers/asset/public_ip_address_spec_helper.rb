# frozen_string_literal: true
module Asset::PublicIpAddressSpecHelper
  def get_aws_public_ip_payload
    aws_public_ip = make_public_ip_payload('AWS')
    aws_public_ip[:metadata][:sub_category] = 'AWS'
    aws_public_ip[:payload].each do |each_payload|
      each_payload.push(make_aws_public_ip_payload)
    end
    aws_public_ip
  end

  def make_public_ip_payload(provider)
    @sg_payload = {}
    @sg_payload[:metadata] = common_metadata
    @sg_payload[:metadata][:action] = 'UPSERT_PUBLIC_IP_ADDRESS'
    @sg_payload[:metadata][:payload_type] = 'PUBLIC_IP_ADDRESS'
    @payload = []
    5.times do
      @current_lb = []
      @sg_props = { type: 'PUBLIC_IP_ADDRESS' }
      @props = {}
      @props[:item_id] = SecureRandom.uuid
      @props[:item_name] = Faker::Name.name
      @props[:public_ip] = Faker::Internet.ip_v6_address
      @props[:state] = %w(Attached Detached).sample
      @props[:public_dns] = Faker::Internet.domain_name
      @sg_props[:data] = @props
      @current_lb.push(@sg_props)
      @current_lb.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      @payload.push(@current_lb)
    end
    @sg_payload[:payload] = @payload
    @sg_payload
  end

  def make_aws_public_ip_payload
    @aws_props = { type: 'AWS' }
    @props = {}
    @props[:instance_id] = SecureRandom.uuid
    @props[:allocation_id] = SecureRandom.uuid
    @props[:domain] = Faker::Internet.domain_word
    @props[:nic_id] = SecureRandom.uuid
    @props[:owner_id] = SecureRandom.uuid
    @props[:public_ipv4_pool] = Faker::Name.last_name
    @props[:account_id] = Faker::Number.number(digits: 11)
    @props[:private_ip] = Faker::Internet.ip_v4_address
    @aws_props[:data] = @props
    @aws_props
  end

  def get_azure_public_ip_payload
    azure_sg = make_public_ip_payload('AZURE')
    azure_sg[:metadata][:sub_category] = 'AZURE'
    azure_sg[:payload].each do |each_payload|
      each_payload.push(make_azure_public_ip_payload)
    end
    azure_sg
  end

  def make_azure_public_ip_payload
    @azure_props = { type: 'AZURE' }
    @props = {}
    @props[:resource_uri] = Faker::Name.name
    @props[:cd_provisioning_state] = %w(Deleting Failed Succeeded Updating).sample
    @props[:ip_address_version] = %w(IPv4 IPv6).sample
    @props[:allocation_method] = %w(Static Dynamic).sample
    @props[:idle_timeout_minutes] =
      @props[:resource_type] = Faker::Lorem.characters(number: 8)
    @props[:sku_name] = Faker::Name.last_name
    @props[:sku_tier] = %w(Global Regional).sample
    @props[:resource_group] = Faker::Name.first_name
    @props[:subscription_id] = SecureRandom.uuid
    @azure_props[:data] = @props
    @azure_props
  end
end
