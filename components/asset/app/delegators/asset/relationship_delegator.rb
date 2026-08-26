# frozen_string_literal: true
class Asset::RelationshipDelegator
  def self.create(params, controller_name)
    "Asset::RelationshipDelegator::#{controller_name.classify}".constantize.new(params)
  end

  class Relationship < BaseDelegator
    attr_accessor :relationship_type_id, :primary_id, :secondary_id

    validates :relationship_type_id, 'cmdb/relationship_type': {message: :invalid_relationship_type}
    validates :primary_id, :secondary_id, 'cmdb/relationship_associated_node': true

    def initialize(record)
      @relationship_type_id = record[:relationship_type_id]
      @primary_id = record[:primary_id]
      @secondary_id = record[:secondary_id]
      super(record)
    end
  end

  class RelationshipMap < BaseDelegator
    # here :id points to relationship_type_id
    attr_accessor :id, :node_id

    validates :id, 'cmdb/relationship_type': {message: :invalid_relationship_type, nested_field: :relationship_type}
    validates :node_id, 'cmdb/relationship_associated_node': true

    def initialize(record)
      @id = record[:relationship_type][:id]
      @node_id = record[:node_id]
      super(record)
    end
  end
end
