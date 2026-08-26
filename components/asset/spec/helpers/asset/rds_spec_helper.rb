# frozen_string_literal: true
module Asset::RdsSpecHelper
  def get_aws_rds_payload
    aws_rds = make_rds_payload('AWS')
    aws_rds[:metadata][:sub_category] = 'AWS'
    aws_rds[:payload].each do |each_payload|
      each_payload.push(make_aws_rds_payload)
    end
    aws_rds
  end

  def make_rds_payload(provider)
    @rds_payload = {}
    @rds_payload[:metadata] = common_metadata
    @rds_payload[:metadata][:action] = 'UPSERT_DATABASE'
    @rds_payload[:metadata][:payload_type] = 'RDS'
    @payload = []
    5.times do
      @current_rds = []
      @rds_props = { type: 'CD_DATABASE' }
      @props = build_db_props({})
      @rds_props[:data] = @props
      @current_rds.push(@rds_props)
      @current_rds.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      @payload.push(@current_rds)
    end
    @rds_payload[:payload] = @payload
    @rds_payload
  end

  def build_db_props(props)
    props[:item_id] = SecureRandom.uuid
    props[:item_name] = Faker::Name.name
    props[:cd_port] = Random.rand(100)
    props[:engine_version] = Faker::Name.name
    props[:allocated_storage] = Random.rand(100)
    props[:max_allocated_storage] = Random.rand(100)
    props = split_db_props(props)
    props
  end

  def split_db_props(props)
    props[:endpoint] = Faker::Internet.url
    props[:created_time] = DateTime.now.utc.iso8601
    props[:multiple_availability_zone] = Random.rand(2) > 0
    props[:license_model] = Faker::Name.name
    props[:database_class] = Faker::Name.name
    props[:status] = Faker::Hacker.noun
    props
  end

  def make_aws_rds_payload
    @aws_props = { type: 'AWS' }
    @props = build_aws_rds_props({})
    @aws_props[:data] = @props
    @aws_props
  end

  def build_aws_rds_props(props)
    # props[:security_group] = SecureRandom.uuid
    # props[:subnets] = Faker::Name.name
    props[:hosted_zone_id] = SecureRandom.uuid
    props[:maintenance_window] = Faker::Date.between(from: Time.now.utc, to: Time.now.utc)
    props[:auto_minor_version] = Faker::VERSION
    props = split_aws_rds_props props
    props
  end

  def split_aws_rds_props(props)
    props[:storage_type] = Faker::Name.last_name
    props[:cd_encrypted] = %w(true false).sample
    props[:kms_key_id] = SecureRandom.uuid
    props[:deletion_protection] = %w(true false).sample
    props[:authentication_enabled] = %w(true false).sample
    props[:account_id] = Faker::Number.between(from: 1000000000, to: 9999999999)
    props
  end
end
