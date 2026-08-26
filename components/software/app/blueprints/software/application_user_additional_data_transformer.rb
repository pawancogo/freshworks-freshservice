# frozen_string_literal: true
module Software
  class ApplicationUserAdditionalDataTransformer < Blueprinter::Transformer
    def transform(result_hash, object, options = {})
      result_hash.merge!(object.additional_usage_columns_data)
    end
  end
end
