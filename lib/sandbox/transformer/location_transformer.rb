class Sandbox::Transformer::LocationTransformer

  def transform_data(hash_data, import_mapper_info)
    if Sandbox::Constants::OPERATION_ADDED.eql?(@operation)
      ancestry_list = hash_data[:ancestry]
      mapper_info = import_mapper_info[:"Cmdb::Location"]
      if ancestry_list.present?
        ancestry_value = ancestry_list.split("/")
        new_value = []
        ancestry_value.each do |ancestry|
          new_value << (mapper_info[ancestry.to_i].present? ? mapper_info[ancestry.to_i] : ancestry.to_i)
        end
        hash_data[:ancestry] = new_value.join("/") if new_value.present?
      end
    end
  end
end
