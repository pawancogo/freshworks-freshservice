# frozen_string_literal: true

module Sandbox::Lego::ImportHandler
  include Sandbox::Constants
  include Sandbox::Lego::Utils
  include Sandbox::TableInfo
  include Itil::BusinessObject::LegoUtil

  def dump_lego_object(object, path, file_name, _class_name)
    lego_entity = Lego::LegoEntity.find(object.lego_entity_id)
    dump_entity(object, path, lego_entity)
    dump_records(File.join(path.remove(BUSINESS_OBJECT_UNDERSCORE_STR), OBJECT_RECORDS_UNDERSCORE_STR), lego_entity, object)
  end

  def import_lego_object(table_association, path, acc_available = false)
    return if table_association.eql?(OBJECT_RECORDS_MODEL)
    file_regex_path = File.join(path, table_association.underscore, '*.txt')
    absolute_file_paths = Dir[file_regex_path]
    bo_relationship_fields = {}
    while absolute_file_paths.present?
      file_path = absolute_file_paths.shift
      file_data = YAML.load_file(file_path)
      next if file_data.blank?
      last_updated_user_id = file_data.delete('last_updated_user_id')
      lookup_fields = remove_lookup_fields(file_data['fields'])
      file_data['organisation_id'] = fetch_org_id_for_bo
      file_data['tenant'] = Account.current.id
      file_data['prefix'] = (BaseRedis.incr_key(bo_prefix_redis_key) + PREFIX_START_NUM) if acc_available
      lego_entity = Lego::LegoEntity.new(file_data)
      Rails.logger.info("lego entity save failed ::: #{lego_entity.errors.inspect}") unless lego_entity.save
      new_bo = create_bo(file_data, lego_entity, last_updated_user_id, file_path)
      bo_relationship_fields[new_bo&.id] = lookup_fields if lookup_fields.present?
      import_records(File.join(path, OBJECT_RECORDS_UNDERSCORE_STR, "#{new_bo.id}_*.txt"), lego_entity)
      prefix_value = file_data['prefix'].to_i
      if BaseRedis.key_exists?(bo_prefix_redis_key)
        max_prefix = BaseRedis.get_key(bo_prefix_redis_key).to_i
      else
        max_prefix = -1
      end
      BaseRedis.set_key(bo_prefix_redis_key, prefix_value) if prefix_value > max_prefix
    end

    add_bo_lookup_fields(bo_relationship_fields, path) if Account.current.co_lookup_field_type? && bo_relationship_fields.present?
  end

  def create_bo(file_data, lego_entity, last_updated_user_id, file_path)
    new_bo = Account.current.business_objects.new
    new_bo.title = file_data['title']
    new_bo.description = file_data['description']
    new_bo.last_updated_user_id = last_updated_user_id
    new_bo.lego_entity_id = lego_entity.id
    new_bo.id = get_id_from_file(file_path)
    new_bo.id_field = file_data.dig('form_options', 'fs_identity_fields').present?
    new_bo.workspace_id = file_data.dig('workspace_id')
    new_bo.save!
    new_bo
  end

  def add_bo_lookup_fields(bo_relationship_fields, path)
    Rails.logger.info("import data present in bo_relationship_fields: #{bo_relationship_fields.inspect}")
    custom_objects = Account.current.business_objects
    entity_id_hash = custom_objects.pluck(:id, :lego_entity_id).to_h
    bo_ids = bo_relationship_fields.keys.compact
    custom_objects.where(id: bo_ids).each do |business_object|
      lego_entity = load_entity(business_object.lego_entity_id)
      entity_fields = JSON.parse(lego_entity.to_json)['fields']
      lookup_fields = bo_relationship_fields[business_object.id]
      lookup_fields.each do |lookup_field|
        lookup_field.delete('id')
        lookup_field['related_entity_id'] = entity_id_hash[lookup_field['field_options']['custom_object_id'].to_i]
        entity_fields << lookup_field
      end
      lego_entity.fields = entity_fields
      Rails.logger.info("lego entity save failed ::: #{lego_entity.errors.inspect}") unless lego_entity.save
      update_records(File.join(path, OBJECT_RECORDS_UNDERSCORE_STR, "#{business_object.id}_*.txt"), lego_entity)
    end
  end
end
