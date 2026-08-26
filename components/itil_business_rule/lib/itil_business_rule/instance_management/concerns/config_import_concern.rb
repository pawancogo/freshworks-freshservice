# frozen_string_literal: true
module ItilBusinessRule
  module InstanceManagement
    module Concerns
      module ConfigImportConcern
        extend ActiveSupport::Concern

        def scoper
          Workspace.current.ws_business_rules.by_module(module_name).order(position: :asc)
        end

        def account_scoper
          Account.current.business_rules.where(module_type: ::ItilBusinessRule::Constants::MODULE_TYPE[module_name])
        end

        def pre_import_hook(model_data)
          resolve_rule_data(model_data)
          # handle for selective_sync? method
          model_data.delete(:position) if selective_sync?
          model_data
        end

        # overridden in including classes/modules
        def resolve_status_value(_field_value)
        end

        # overridden in including classes/modules
        def fields_based_on_type(_type = nil)
        end

        private

        def resolve_rule_data(result_hash)
          ItilBusinessRule::Services::InstanceManagement::ConfigImport::RuleDataResolver.new(self).call(result_hash)
        end

        def selective_sync?
          ::InstanceManagement::ConfigSet.operation_contexts[:selective_sync].eql?(operation_context)
        end
      end
    end
  end
end
