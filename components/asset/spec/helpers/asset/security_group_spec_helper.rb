# frozen_string_literal: true
module Asset::SecurityGroupSpecHelper
  def get_aws_sg_payload
    aws_sg = make_sg_payload('AWS')
    aws_sg[:metadata][:sub_category] = 'AWS'
    aws_sg[:payload].each do |each_payload|
      each_payload.push(make_aws_sg_payload)
    end
    aws_sg
  end

  def make_sg_payload(provider)
    @sg_payload = {}
    @sg_payload[:metadata] = common_metadata
    @sg_payload[:metadata][:action] = 'UPSERT_SECURITY_GROUP'
    @sg_payload[:metadata][:payload_type] = 'SECURITY_GROUP'
    @payload = build_sg_payload([], provider)
    @sg_payload[:payload] = @payload
    @sg_payload
  end

  def build_sg_payload(payload, provider)
    5.times do
      @current_sg = []
      @sg_props = { type: 'SECURITY_GROUP' }
      @props = {}
      @props[:item_id] = SecureRandom.uuid
      @props[:item_name] = Faker::Name.name
      @props[:inbound_rules_count] = Random.rand(50)
      @props[:outbound_rules_count] = Random.rand(50)
      @sg_props[:data] = @props
      @current_sg.push(@sg_props)
      @current_sg.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      payload.push(@current_sg)
    end
    payload
  end

  def make_aws_sg_payload
    @aws_props = { type: 'AWS' }
    @props = {}
    @props[:owner_id] = SecureRandom.uuid
    @props[:description] = Faker::Company.name
    @props[:vpc_id] = SecureRandom.uuid
    @aws_props[:data] = @props
    @aws_props
  end

  def get_azure_sg_payload
    azure_sg = make_sg_payload('AZURE')
    azure_sg[:metadata][:sub_category] = 'AZURE'
    azure_sg[:payload].each do |each_payload|
      each_payload.push(make_azure_sg_payload)
    end
    azure_sg
  end

  def make_azure_sg_payload
    @azure_props = { type: 'AZURE' }
    @props = {}
    @props[:resource_uri] = Faker::Name.name
    @props[:instance_type] = Faker::Name.name
    @props[:cd_provisioning_state] =  %w(Deleting Failed Succeeded Updating).sample
    @props[:resource_group] = Faker::Name.name
    @props[:subscription_id] = Faker::Name.name
    @azure_props[:data] = @props
    @azure_props
  end
end
