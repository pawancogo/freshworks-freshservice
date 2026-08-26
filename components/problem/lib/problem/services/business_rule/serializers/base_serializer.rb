# frozen_string_literal: true

module Problem
  module Services
    module BusinessRule
      module Serializers
        class BaseSerializer
          include ItilBusinessRuleCore::Concerns::EntityTransformerConcern

          private

          def extractable_fields
            Problem::Services::BusinessRule::Constants::ENTITY_SERIALIZER_FIELDS
          end

          def current_entity
            @entity
          end
        end
      end
    end
  end
end
