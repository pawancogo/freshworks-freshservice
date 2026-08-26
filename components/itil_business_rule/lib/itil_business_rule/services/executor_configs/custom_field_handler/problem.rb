# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ExecutorConfigs
      module CustomFieldHandler
        class Problem < Base
          def filter_br_actions?
            !Users::Acl::PublicInterface.privilege?(privilege: :edit_problems, entity: load_module)
          end

          private

          def load_module
            ::Problem::Services::PublicInterface.new.load_entity(entity_id: @module_id) if @module_id
          end
        end
      end
    end
  end
end
