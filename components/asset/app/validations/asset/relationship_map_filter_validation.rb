# frozen_string_literal: true
class Asset::RelationshipMapFilterValidation
  def self.create(params)
    "Asset::RelationshipMapFilterValidation::#{params[:action].classify}".constantize.new(params)
  end

  class Create < ApiValidation
    attr_accessor :node_id, :node_type, :id, :stream

    validates :node_id, required: true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param}
    validates :node_type, required: true, custom_inclusion: { in: Asset::RelationshipConstants::RELATIONSHIP_CREATE_MODULES }
    validates :stream, required: true, custom_inclusion: { in: Asset::RelationshipConstants::RELATIONSHIPS_STREAM, nested_field: :relationship_type }
    validates :id, required: true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param, nested_field: :relationship_type}
    validates :node_id, 'cmdb/self_relationship': { compare_with: :primary_id, message: :self_relationship }
  end

  class FetchNode < FilterValidation
    def initialize(params)
      super(params, nil, true)
    end

    attr_accessor :ci_type_id, :option, :status

    validates :ci_type_id, custom_numericality: { allow_nil: false, only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :status, custom_inclusion: { in: Cmdb::Application::STATUS_KEYS_BY_LABELS.keys.map(&:to_s) }
    validates :option, required: true, custom_inclusion: { in: Asset::RelationshipConstants::FETCH_NODES_ALLOWED_OPTIONS }
  end

  class NodeRelationship < FilterValidation
    attr_accessor :level

    validates :level, custom_numericality: { custom_message: 'This field can only contain values between 1 and 5 inclusive', only_integer: true, greater_than: 0, less_than_or_equal_to: 5, allow_nil: false, ignore_string: :allow_string_param }

    def initialize(params)
      super(params, nil, true)
    end
  end
end
