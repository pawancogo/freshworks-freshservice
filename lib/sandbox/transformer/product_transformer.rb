class Sandbox::Transformer::ProductTransformer
  include Sandbox::Constants

  def transform_data(hash_data, import_mapper_info)
    return unless Thread.current[:account_clone]
    transform_category_id(hash_data, import_mapper_info)
  end

  private

  def transform_category_id(hash_data, import_mapper_info)
    new_category_id = import_mapper_info.dig(CMDB_CI_TYPE_MODEL.to_sym, hash_data[:category_id].to_i)
    hash_data[:category_id] = new_category_id if new_category_id.present?
  end
end
