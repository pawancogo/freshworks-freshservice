# frozen_string_literal: true

module Problem
  module Services
    module BusinessRule
      class SerializerService < ItilBusinessRuleCore::UnifiedStructureSerializer
        private

        def entity_serializer
          Problem::Services::BusinessRule::Serializers::EntitySerializer.new(
            entity: entity,
            options: options
          )
        end

        def request_params_serializer
          Problem::Services::BusinessRule::Serializers::ParamsSerializer.new(
            entity: params,
            options: options,
            current_account: Account.current
          )
        end

        def meta_info_serializer
          Problem::Services::BusinessRule::Serializers::MetaInfoSerializer.new(
            entity: modified_entity,
            options: options
          )
        end
      end
    end
  end
end
