# frozen_string_literal: true

module InstanceManagement
  module Modules
    module Utils
      class FormservFieldProcessor
        attr_reader :filter_conditions, :field_key, :field_value, :model_namespace

        MODULES_TO_CLASS_MAP = {
          'Itil::ItTaskFormFieldChoice' => 'InstanceManagement::Modules::Utils::Formserv::TaskFormFieldChoice',
          'Itil::ItTaskFormField' => 'InstanceManagement::Modules::Utils::Formserv::Fields::TaskFormField'
        }.freeze

        def initialize(filter_conditions: {}, field_key:, field_value:, model_namespace:)
          @filter_conditions = filter_conditions
          @field_key = field_key
          @field_value = field_value
          @model_namespace = model_namespace
        end

        def execute
          processor_class.new(
            filter_conditions: filter_conditions,
            field_key: field_key,
            field_value: field_value
          ).fetch_entity
        end

        def processor_class
          Object.const_get(MODULES_TO_CLASS_MAP[model_namespace])
        end
      end
    end
  end
end
