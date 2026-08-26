class Sandbox::Transformer::UserTransformer

  include Sandbox::Constants

  def transform_diff_creation_data(diff_hash, model_class)
    user_data = diff_hash[USER_MODEL.downcase]
    user_data.each do |operation,data|
    if (operation.eql?(OPERATION_MODIFIED) || operation.eql?(OPERATION_CONFLICT))
      data.each do |k,v|
        if v.has_key?(:single_access_token)
           v.length.eql?(1) ? user_data.delete(operation) : v.delete(:single_access_token)
        end
      end
      end
    end
   diff_hash
  end

end 