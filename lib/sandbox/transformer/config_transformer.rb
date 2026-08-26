# frozen_string_literal:true

class Sandbox::Transformer::ConfigTransformer
  def transform_data(hash_data, import_mapper_info)
    return hash_data unless hash_data.dig(:config, :requested_for).present?
    req_for_config = hash_data.delete(:config)
    hash_data[:config] = req_for_config.deep_stringify_keys!
    hash_data
  end
end
