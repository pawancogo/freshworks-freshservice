# frozen_string_literal: true
module Cmdb::RelationshipTypesTestHelper
  RELATIONSHIP_TYPES_PER_ACCOUNT = 10

  def construct_relationship_type(sample_relationship_type)
    relationship_type = {}
    relationship_type['id'] = sample_relationship_type['id']
    relationship_type['description'] = sample_relationship_type['description']
    relationship_type['is_default'] = sample_relationship_type['is_default']
    relationship_type['downstream_relation'] = sample_relationship_type['forward_relationship']
    relationship_type['upstream_relation'] = sample_relationship_type['backward_relationship']
    additional_info = JSON.parse(sample_relationship_type[:additional_info])
      relationship_type['downstream_impact'] = additional_info['downstream_impact']
      relationship_type['upstream_impact'] = additional_info['upstream_impact']
    if Current.private_api?
      relationship_type['created_at'] = sample_relationship_type['created_at'].iso8601
      relationship_type['updated_at'] = sample_relationship_type['updated_at'].iso8601
    else
      relationship_type['created_at'] = sample_relationship_type['created_at'].utc.iso8601
      relationship_type['updated_at'] = sample_relationship_type['updated_at'].utc.iso8601
    end
    relationship_type
  end
end
