# frozen_string_literal: true
module LookupDataHelperMethods
  ENTITY_DATA_MODEL_MAPPING = {
    all_users: { model: :users, workspace_association: [:member_workspaces] },
    agents: { model: :users, workspace_association: [:member_workspaces] },
    requesters: { model: :users, workspace_association: [:member_workspaces] },
    locations: { model: :cmdb_locations, workspace_association: [:workspace] },
    departments: { model: :departments, workspace_association: [:workspace] },
    requester_groups: { model: :requester_groups, workspace_association: [:workspace] },
    groups: { model: :groups, workspace_association: [:workspace] },
    cabs: { model: :groups, workspace_association: [:workspace] }
  }.freeze

  def entity_metadata_for_records(records, blueprint_options = {})
    presentable_data(records, blueprint_options)
  end

  def entity_metadata_for_record_ids(entity_name, record_ids, additional_associations: [], blueprint_options: {})
    model_mapping = ENTITY_DATA_MODEL_MAPPING[entity_name]
    return {} if model_mapping.blank?

    preload_associations = blueprint_options[:include_workspace_data] ? model_mapping[:workspace_association] : []
    preload_associations.concat(additional_associations) if additional_associations.present?

    records = load_records(model_mapping[:model], record_ids, preload_associations)
    presentable_data(records, blueprint_options, entity_name)
  end

  def lookup_entity_metadata(datasource, record_ids, blueprint_options = {})
    record_ids.delete('-1')
    entity_name = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[datasource]
    entity_metadata_for_record_ids(entity_name, record_ids, blueprint_options: blueprint_options)
  end

  private

  def load_records(model, ids, preloaded_associations)
    return [] if ids.blank?

    Account.current.public_send(model).includes(preloaded_associations).where(id: ids)
  end

  def presentable_data(records, blueprint_options, entity_name = nil)
    view = blueprint_options[:view] || :entity_meta_data
    records.each_with_object({}) do |record, result|
      # blueprint_options[:include_workspace_data] will be true only for msp accounts
      next if blueprint_options[:include_workspace_data] && record_belongs_to_deleted_client?(record, entity_name)
      result[record.id] = record.blueprint.render_as_hash(record, blueprint_options.merge(view: view))
    end
  end

  def record_belongs_to_deleted_client?(record, entity_name)
    workspace_association = ENTITY_DATA_MODEL_MAPPING.dig(entity_name, :workspace_association)&.first
    return false if workspace_association.blank?

    ws = fetch_workspace(record, workspace_association)
    ws&.state == Workspace::ARCHIVED_STATE
  end

  def fetch_workspace(record, workspace_association)
    case workspace_association
    when :workspace
      record.workspace
    when :member_workspaces
      record.member_workspaces.first
    end
  end
end
