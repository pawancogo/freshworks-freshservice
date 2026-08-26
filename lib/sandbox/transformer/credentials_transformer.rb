# frozen_string_literal:true
class Sandbox::Transformer::CredentialsTransformer
  include Sandbox::Constants
  include Sandbox::Utils
  include Itil::CredentialsConstants
  include HttpProxyMethods

  def transform_pre_creation_data(model_data)
    return model_data unless ITIL_CREDENTIAL_MODEL.include?(@mod)
    val = model_data.dig('credential_data') || {}
    model_data['credential_data'] = Thread.current[:account_clone] ? val : val.to_json
    model_data
  end

  def transform_data(hash_data, import_mapper_info)
    update_user_id(import_mapper_info, hash_data) if hash_data.dig(:last_updated_by).present?
    val = hash_data.dig(:credential_data) || {}
    hash_data[:credential_data] = val.to_json if hash_data.key?(:credential_data) && !val.is_a?(String)
    return hash_data
  end

  def update_user_id(import_mapper_info, hash_data)
    last_updated_user_id = hash_data[:last_updated_by]
    last_updated_user_id = import_mapper_info.dig(USER_MODEL.to_sym, last_updated_user_id.to_i)
    hash_data[:last_updated_by] = last_updated_user_id if last_updated_user_id.present?
    hash_data
  end
end
