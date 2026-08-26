# frozen_string_literal: true

class EmployeeOnboarding::FieldTransformer < Blueprinter::Transformer
  def transform(result_hash, object, options = {})
    result_hash.merge!(object.decorated_initator_data(options[:lookup_meta]))
   end
end
