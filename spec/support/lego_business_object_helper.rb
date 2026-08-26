# frozen_string_literal: true

module LegoBusinessObjectHelper
  def create_bo_shell(name:, entity_id:, description: nil, account: nil, workspace: nil)
    account ||= Account.current
    workspace ||= Workspace.current
    existing_bo = account.business_objects.find_by(title: name)
    return existing_bo if existing_bo

    business_object = account.business_objects.create!(
      title: name,
      description: description || "Test BO: #{name}",
      lego_entity_id: entity_id,
      workspace_id: workspace.display_id,
      last_updated_user_id: account.users.first&.id || account.admin.id
    )
    business_object
  rescue
    raise
  end

  def create_bo_with_store(entity_id:, name:, fields: [], records: [], account: nil, workspace: nil)
    account ||= Account.current
    workspace ||= Workspace.current

    store = @lego_store || LegoRecordStore.current
    store.build_entity_with_meta_fields(
      entity_id: entity_id,
      name: name,
      custom_fields: fields
    )

    business_object = account.business_objects.create!(
      id: entity_id,
      title: name,
      description: "Test BO: #{name}",
      lego_entity_id: entity_id,
      workspace_id: workspace&.display_id,
      last_updated_user_id: account.users.first&.id
    )

    idx = 0
    while idx < records.length
      record_data = records[idx]
      store.build_record(
        entity_id: entity_id,
        display_id: idx + 1,
        data: record_data
      )
      idx += 1
    end
    business_object
  end

  def populate_locations_bo(entity_id: 100, records: nil, title: 'Locations')
    store = @lego_store || LegoRecordStore.current
    business_object = account.business_objects.find_or_create_by!(title: title) do |bo|
      bo.description = 'Test Business Object for Locations'
      bo.lego_entity_id = entity_id
      bo.workspace_id = Workspace.current.display_id
      bo.last_updated_user_id = User.current.id
    end
    store.build_locations_entity(entity_id: business_object.lego_entity_id)

    all_records = records || default_records
    idx = 0
    while idx < all_records.length
      record_data = all_records[idx]
      store.build_record(
        entity_id: business_object.lego_entity_id,
        display_id: (idx + 1).to_s,
        data: record_data
      )
      idx += 1
    end
    business_object
  end

  def update_lego_record(entity_id:, display_id:, data:)
    store = @lego_store || LegoRecordStore.current
    store.update_record(entity_id: entity_id, display_id: display_id, data: data)
  end

  def delete_lego_record(entity_id:, display_id:)
    store = @lego_store || LegoRecordStore.current
    store.delete_record(entity_id: entity_id, display_id: display_id)
  end

  def add_lego_record(entity_id:, data:)
    store = @lego_store || LegoRecordStore.current
    existing_records = store.find_records_for_entity(entity_id)
    next_display_id = existing_records.map { |r| r[:display_id] }.max.to_i + 1

    store.build_record(
      entity_id: entity_id,
      display_id: next_display_id,
      data: data
    )
  end

  def query_lego_records(entity_id:, conditions: {})
    store = @lego_store || LegoRecordStore.current
    store.query_records(entity_id: entity_id, conditions: conditions)
  end
end
