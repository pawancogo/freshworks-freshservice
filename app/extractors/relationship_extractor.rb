# frozen_string_literal: true
class RelationshipExtractor < Blueprinter::Extractor
  def extract(field, object, _local_options, options = {})
    safe_send(field, object)
  end

  private

  def primary_id(object)
    return object.primary.display_id if object.primary_type.eql?(Asset::RelationshipConstants::NODE_KLASS_BY_MODULE_NAME[:assets].to_s)
    return object.primary.user_id if object.primary_type.eql?(Asset::RelationshipConstants::NODE_KLASS_BY_MODULE_NAME[:agents].to_s) && !Account.current.relationship_api_replace_user_id_with_agent_id?
    object.primary_id
  end

  def secondary_id(object)
    return object.secondary.display_id if object.secondary_type.eql?(Asset::RelationshipConstants::NODE_KLASS_BY_MODULE_NAME[:assets].to_s)
    return object.secondary.user_id if object.secondary_type.eql?(Asset::RelationshipConstants::NODE_KLASS_BY_MODULE_NAME[:agents].to_s) && !Account.current.relationship_api_replace_user_id_with_agent_id?
    object.secondary_id
  end
end
