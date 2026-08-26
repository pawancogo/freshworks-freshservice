class Sandbox::Decorator::CmdbCiTypeTemplate
  include Sandbox::Constants

  def decorate_data(diff)
    get_ci_type_mapper(diff[CMDB_CI_TYPE_SYMBOL])
  end

  def get_ci_type_mapper(ci_diff)
    type_field_ids = []
    ci_diff.each do |_operation, data|
      data.each do |file_name, changes|
        if true == (changes.each_key { |key| break true if SUPER_PARENT_DEPENDENCIES.values.flatten.include?(key.to_s.camelize) })
          type_field_ids << file_name.to_s.remove('.txt')
        elsif changes.key?(CMDB_CI_TYPE_FIELD_MODEL.underscore.to_sym)
          process_type_fields_diff(changes[CMDB_CI_TYPE_FIELD_MODEL.underscore.to_sym], type_field_ids)
        end
      end
    end
    @mapper_data[:ci_type_map] = Cmdb::CiTypeField.where(id: type_field_ids.uniq).pluck(:id, :ci_type_id).to_h if type_field_ids.present?
  end

  def process_type_fields_diff(changes, type_field_ids)
    changes.each do |_op, data|
      data.keys.each { |filename| type_field_ids << filename.to_s.remove('.txt') }
    end
  end
end
