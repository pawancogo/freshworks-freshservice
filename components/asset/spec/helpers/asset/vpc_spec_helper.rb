# frozen_string_literal: true
module Asset::VpcSpecHelper
  def get_aws_vpc_payload
    aws_vpc = make_vpc_payload('AWS')
    aws_vpc[:metadata][:sub_category] = 'AWS'
    aws_vpc[:payload].each do |each_payload|
      each_payload.push(make_aws_vpc_payload)
    end
    aws_vpc
  end

  def make_vpc_payload(provider)
    @vpc_payload = {}
    @vpc_payload[:metadata] = common_metadata
    @vpc_payload[:metadata][:action] = 'UPSERT_VPC'
    @vpc_payload[:metadata][:payload_type] = 'VPC'
    @payload = []
    5.times do
      @current_vpc = []
      @vpc_props = { type: 'VPC' }
      @props = {}
      @props[:item_id] = SecureRandom.uuid
      @props[:item_name] = Faker::Name.name
      @props[:cidr_block] = Faker::Internet.ip_v4_address
      @vpc_props[:data] = @props
      @current_vpc.push(@vpc_props)
      @current_vpc.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      @payload.push(@current_vpc)
    end
    @vpc_payload[:payload] = @payload
    @vpc_payload
  end

  def make_aws_vpc_payload
    @aws_props = { type: 'AWS' }
    @props = {}
    @props[:owner_id] = Faker::Name.name
    @props[:instance_tenancy] = Faker::Name.name
    @props[:is_default] = Random.rand(2) > 0
    @props[:state] = %w(active provisioning active_impaired failed).sample
    @aws_props[:data] = @props
    @aws_props
  end

  def get_azure_vpc_payload
    azure_vpc = make_vpc_payload('AZURE')
    azure_vpc[:metadata][:sub_category] = 'AZURE'
    azure_vpc[:payload].each do |each_payload|
      each_payload.push(make_azure_vpc_payload)
    end
    azure_vpc
  end

  def make_azure_vpc_payload
    @azure_props = { type: 'AZURE' }
    @props = {}
    @props[:resource_uri] = Faker::Name.name
    @props[:resource_type] = Faker::Name.name
    @props[:cd_provisioning_state] =  %w(Deleting Failed Succeeded Updating).sample
    @props[:enable_ddos_protection] = Random.rand(2) > 0
    @props[:resource_group] = Faker::Name.name
    @props[:subscription_id] = Faker::Name.name
    @azure_props[:data] = @props
    @azure_props
  end
end
