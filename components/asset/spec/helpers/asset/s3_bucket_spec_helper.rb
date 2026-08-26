# frozen_string_literal: true
module Asset::S3BucketSpecHelper
  def get_aws_s3_bucket_payload
    aws_s3_bucket = make_s3bucket_payload('AWS')
    aws_s3_bucket[:metadata][:sub_category] = 'AWS'
    aws_s3_bucket[:payload].each do |each_payload|
      each_payload.push(make_aws_s3bucket_payload)
    end
    aws_s3_bucket
  end

  def make_s3bucket_payload(provider)
    s3bucket_payload = {}
    s3bucket_payload[:metadata] = common_metadata
    s3bucket_payload[:metadata][:action] = 'UPSERT_S3_BUCKET'
    s3bucket_payload[:metadata][:payload_type] = 'S3_BUCKET'
    payload = []
    5.times do
      current_s3bucket = []
      s3bucket_props = { type: 'OBJECT_STORAGE' }
      props = {}
      props[:item_id] = SecureRandom.uuid
      props[:item_name] = Faker::Name.name
      s3bucket_props[:data] = props
      current_s3bucket.push(s3bucket_props)
      current_s3bucket.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      payload.push(current_s3bucket)
    end
    s3bucket_payload[:payload] = payload
    s3bucket_payload
  end

  def make_aws_s3bucket_payload
    aws_props = { type: 'AWS' }
    props = {}
    props[:owner_id] = SecureRandom.uuid
    props[:owner_name] = Faker::Name.name
    props[:created_time] = Date.current.iso8601
    aws_props[:data] = props
    aws_props
  end
end
