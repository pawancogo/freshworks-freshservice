# frozen_string_literal: true
module Asset::KeyPairSpecHelper
  def get_aws_key_pair_payload
    aws_key_pair = make_key_pair_payload('AWS')
    aws_key_pair[:metadata][:sub_category] = 'AWS'
    aws_key_pair[:payload].each do |each_payload|
      each_payload.push(make_aws_key_pair_payload)
    end
    aws_key_pair
  end

  def make_key_pair_payload(provider)
    key_pair_payload = {}
    key_pair_payload[:metadata] = common_metadata
    key_pair_payload[:metadata][:action] = 'UPSERT_KEY_PAIR'
    key_pair_payload[:metadata][:payload_type] = 'KEY_PAIR'
    payload = []
    5.times do
      current_key_pair = []
      key_pair_props = { type: 'KEY_PAIR' }
      props = {}
      props[:item_id] = SecureRandom.uuid
      props[:item_name] = Faker::Name.name
      key_pair_props[:data] = props
      current_key_pair.push(key_pair_props)
      current_key_pair.push({ type: 'CLOUD', data: make_cloud_props(provider) })
      payload.push(current_key_pair)
    end
    key_pair_payload[:payload] = payload
    key_pair_payload
  end

  def make_aws_key_pair_payload
    aws_props = { type: 'AWS' }
    props = {}
    props[:finger_print] = Faker::Lorem.characters(number: 30)
    props[:key_pair_state] = Asset::CloudDiscoveryDataConstants::KEY_PAIR_STATE_LIST.sample
    aws_props[:data] = props
    aws_props
  end
end
