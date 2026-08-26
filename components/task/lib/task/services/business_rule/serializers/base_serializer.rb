# frozen_string_literal: true

module Task
  module Services
    module BusinessRule
      module Serializers
        class BaseSerializer
          include ItilBusinessRuleCore::Concerns::EntityTransformerConcern

          private

          def extractable_fields
            Task::Services::BusinessRule::Constants::ENTITY_SERIALIZER_FIELDS
          end

          def current_entity
            @entity
          end

          def normalize_description_html(value)
            return value if value.blank? || !value.is_a?(String)
            # Normalize HTML similar to ticket BR's description_value method
            if value.match(Itil::StateTransitionUtils::INLINE_IMG_HTML_TAG)
              Helpdesk::HtmlSanitizer.clean(value).strip
            else
              RailsFullSanitizer.sanitize(value)&.strip
            end
          end
        end
      end
    end
  end
end
