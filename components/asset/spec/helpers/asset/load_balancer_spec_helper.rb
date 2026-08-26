# frozen_string_literal: true
module Asset::LoadBalancerSpecHelper
  def get_aws_lb_payload
    aws_lb = make_lb_payload('AWS')
    aws_lb[:metadata][:sub_category] = 'AWS'
    aws_lb[:payload].each do |each_payload|
      each_payload.push(make_aws_lb_payload)
    end
    aws_lb
  end

  def make_lb_payload(provider)
    @lb_payload = {}
    @lb_payload[:metadata] = common_metadata
    @lb_payload[:metadata][:action] = 'UPSERT_LOAD_BALANCER'
    @lb_payload[:metadata][:payload_type] = 'LOAD_BALANCER'
    @payload = []
    5.times do
      @current_lb = []
      @lb_props = { type: 'LOAD_BALANCER' }
      @props = {}
      @props[:item_id] = SecureRandom.uuid
      @props[:item_name] = Faker::Name.name
      @props[:dns_name] = Faker::Name.name
      @lb_props[:data] = @props
      @current_lb.push(@lb_props)
      @current_lb.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      @payload.push(@current_lb)
    end
    @lb_payload[:payload] = @payload
    @lb_payload
  end

  def make_aws_lb_payload
    @aws_props = { type: 'AWS' }
    @props = {}
    @props[:canonical_hosted_zone_id] = Faker::Name.name
    @props[:created_time] = Date.current.iso8601
    @props[:scheme] = Faker::Name.name
    @props[:vpc_id] = Faker::Name.name
    @props[:state] = %w(active provisioning active_impaired failed).sample
    @props[:resource_type] = Faker::Name.name
    @props[:load_balancer_addresses] = Faker::Name.name
    # @props[:security_groups] = Faker::Name.name
    @props[:ip_address_type] = Faker::Name.name
    @props[:fqdn] = Faker::Name.name
    @aws_props[:data] = @props
    @aws_props
  end

  def get_azure_lb_payload
    azure_lb = make_lb_payload('AZURE')
    azure_lb[:metadata][:sub_category] = 'AZURE'
    azure_lb[:payload].each do |each_payload|
      each_payload.push(make_azure_lb_payload)
    end
    azure_lb
  end

  def make_azure_lb_payload
    @azure_props = { type: 'AZURE' }
    @props = {}
    @props[:resource_uri] = Faker::Name.name
    @props[:resource_type] = Faker::Name.name
    @props[:cd_provisioning_state] =  %w(Deleting Failed Succeeded Updating).sample
    @props[:cd_sku_name] = %w(Basic Gateway Standard).sample
    @props[:sku_tier] = %w(Regional Global).sample
    @props[:resource_group] = Faker::Name.name
    @props[:subscription_id] = Faker::Name.name
    @azure_props[:data] = @props
    @azure_props
  end
end
