# frozen_string_literal: true
module Itil
  class ApprovalTransformer < Blueprinter::Transformer
    def transform(result_hash, object, options = {})
      model_key = Itil::Approval::TICKET_APPROVAL_TYPES.include?(object.approvable_type) ? :ticket_id : :change_id
      result_hash.tap do |result_hash|
        result_hash[model_key] = object.approvable.display_id
      end
    end
  end
end
