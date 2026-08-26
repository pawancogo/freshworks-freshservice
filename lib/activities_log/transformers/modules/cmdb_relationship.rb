# rubocop:disable ClassLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength, Metrics/AbcSize, Style/FrozenStringLiteralComment
module ActivitiesLog::Transformers::Modules::CmdbRelationship
  def cmdb_relationship(operation, activity)
    activity_changes = activity[:content][:changes]
    activity_content = activity[:content]

    if activity[:object][:id] == activity_content[:primary_display_id]
      unless activity_changes.key?('secondary_type') || activity_content.key?('secondary_type')
        result = {}
        result[:content] = operation.eql?('create') ? "added a new relationship #{bold_tag(activity_content[:downstream_relation])} to Asset" : "deleted a relationship #{bold_tag(activity_content[:downstream_relation])} from Asset"
        return result
      end
      type = operation.eql?('create') ? activity_changes[:secondary_type]&.[](1) : activity_content[:secondary_type]
      id = operation.eql?('create') ? activity_changes[:secondary_id]&.[](1) : activity_content[:secondary_id]
      display_id = activity_content[:secondary_display_id]
      link_name = activity_content[:secondary_name]
      relationship = activity_content[:downstream_relation].ends_with?('(migration)') ? activity_content[:downstream_relation].chomp('(migration)') : activity_content[:downstream_relation]
      stream = (activity_content[:upstream_relation].blank? || activity_content[:downstream_relation].ends_with?('(migration)')) ? '' : 'downstream' # Migrated Asset to Department/Agent/Requester relationship will have upstream as blank
    else
      type = operation.eql?('create') ? activity_changes[:primary_type][1] : activity_content[:primary_type]
      id = operation.eql?('create') ? activity_changes[:primary_id][1] : activity_content[:primary_id]
      display_id = activity_content[:primary_display_id]
      link_name = activity_content[:primary_name]
      relationship = activity_content[:upstream_relation].ends_with?('(migration)') ? activity_content[:upstream_relation].chomp('(migration)') : activity_content[:upstream_relation]
      stream = activity_content[:upstream_relation].ends_with?('(migration)') ? '' : 'upstream'
    end
    construct_relationship_content(type, id, display_id, link_name, relationship, stream, operation)
  end

  def construct_relationship_content(type, id, display_id, link_name, relationship, relationship_stream, operation)
    result = {}
    return result if type.blank?
    link_id = (type == 'Cmdb::ConfigItem') ? display_id : id
    link_type = Asset::RelationshipConstants::NODE_MODULE_NAME_BY_KLASS[type.constantize]
    asset_display_id = (type == 'Cmdb::ConfigItem') ? "-#{link_id}" : ''
    relationship_link = id.blank? ? bold_tag(link_name) : generate_link({ type: ((link_type == :software) ? :application : link_type), name: link_name, id: link_id })
    link_type = (msp_enabled? && link_type == :department) ? :company : link_type
    link_type = (msp_enabled? && link_type == :requester) ? :contact : link_type
    if operation == 'create'
      result[:content] = "added the #{relationship_stream} relationship #{bold_tag(relationship)} with #{relationship_link}(#{link_type.capitalize}#{asset_display_id})"
    else
      result[:content] = "removed the #{relationship_stream} relationship #{bold_tag(relationship)} with #{relationship_link}(#{link_type.capitalize}#{asset_display_id})"
    end
    result
  end
end
# rubocop:enable ClassLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/AbcSize, Metrics/MethodLength, Style/FrozenStringLiteralComment
