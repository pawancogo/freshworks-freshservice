# frozen_string_literal:true

class Sandbox::Transformer::WorkspacePrivilegeTransformer
  def transform_data(hash_data, import_mapper_info)
    return hash_data if hash_data[:user_id].blank?
    new_user_pk = import_mapper_info[:User][hash_data[:user_id]]
    hash_data[:user_id] = new_user_pk if new_user_pk.present?
    hash_data
  end
end
