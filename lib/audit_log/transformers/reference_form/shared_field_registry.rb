# frozen_string_literal: true
module AuditLog
  module Transformers
    module ReferenceForm
      class SharedFieldRegistry
        MODULE_VS_TRANSFORMER = {
          FormService::Constants::FORM_MODULES[:service_catalog_reference_form] => AuditLog::Transformers::ReferenceForm::BaseSharedField
        }

        def self.get_module_transformer_class(module_id)
          return MODULE_VS_TRANSFORMER[module_id]
        end
      end
    end
  end
end
