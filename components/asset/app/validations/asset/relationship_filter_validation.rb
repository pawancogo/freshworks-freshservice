# frozen_string_literal: true
class Asset::RelationshipFilterValidation
  def self.create(params)
    case params[:action]
    when 'index'
      RequestStore.read(:channel_api) ? Asset::ChannelFilterValidation.new(params, nil, true) : FilterValidation.new(params, nil, true)
    when 'node_relationships'
      FilterValidation.new(params, nil, true)
    else
      "Asset::RelationshipFilterValidation::#{params[:action].classify}".constantize.new(params)
    end
  end

  class Create < ApiValidation
    attr_accessor :primary_id, :primary_type, :secondary_id, :secondary_type, :relationship_type_id

    validates :primary_id, :secondary_id, required: true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param}
    validates :primary_type, :secondary_type, required: true, custom_inclusion: { in: Asset::RelationshipConstants::RELATIONSHIP_CREATE_MODULES }
    validates :relationship_type_id, required: true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param}
    validates :primary_id, 'cmdb/self_relationship': { compare_with: :secondary_id, message: :self_relationship }
  end
end
