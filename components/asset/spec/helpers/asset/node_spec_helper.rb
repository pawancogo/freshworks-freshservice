# frozen_string_literal: true
module Asset
  module NodeSpecHelper
    def get_aws_node_payload
      aws_node = make_node_payload('AWS')
      aws_node[:metadata][:sub_category] = 'AWS'
      aws_node[:payload].each do |each_payload|
        each_payload.push(make_aws_node_payload)
      end
      aws_node
    end

    def make_node_payload(provider)
      @node_payload = build_metadata('UPSERT_NODE', 'NODE')
      @node_payload[:payload] = build_nodes_payload(provider)
      @node_payload
    end

    def build_nodes_payload(provider)
      Array.new(5) { build_node(provider) }
    end

    def build_node(provider)
      node_props = {
        type: 'NODE',
        data: build_node_props
      }

      [
        node_props,
        { type: 'CLOUD', data: make_cloud_props(provider) }
      ]
    end

    def build_node_props
      {
        item_id: SecureRandom.uuid,
        item_name: Faker::Name.name,
        cluster_name: Faker::Lorem.characters(number: 30),
        cluster_url: Faker::Internet.url,
        creation_timestamp: Date.current.iso8601
      }
    end

    def build_metadata(action, payload_type)
      {
        metadata: common_metadata.merge!(action: action, payload_type: payload_type)
      }
    end

    def make_aws_node_payload
      @aws_props = { type: 'AWS' }
      @props = {}

      @props[:resource_version] = Faker::Name.name
      @props[:os_image] = Faker::Name.name
      @props[:operating_system] = Faker::Name.name
      @props[:architecture] = Faker::Name.name
      @aws_props[:data] = @props
      @aws_props
    end
  end
end
