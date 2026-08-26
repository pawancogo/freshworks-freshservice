# frozen_string_literal: true

module Va
  module Evaluators
    # DynamicLookupMixin provides dynamic lookup functionality for evaluator classes
    # by using the ObjectTypeRegistry and LOOKUP_SOURCE data from BoConstants instead of hardcoded values.
    #
    # This mixin eliminates the need for hardcoded evaluate_object_type and evaluate_model_name
    # methods in each evaluator class, making the code more maintainable and reducing duplication.
    # It leverages the existing ObjectTypeRegistry to avoid duplicating evaluator mappings.
    #
    # Usage:
    #   class MyEvaluator < ObjectEvaluatorBase
    #     include DynamicLookupMixin
    #
    #     # The mixin will automatically provide evaluate_object_type and evaluate_model_name
    #     # based on the ObjectTypeRegistry and LOOKUP_SOURCE configuration
    #   end
    module DynamicLookupMixin
      include Itil::BusinessObject::BoConstants

      # Returns the object type (pluralized name) for the evaluator
      # This method dynamically determines the object type using ObjectTypeRegistry
      # and the LOOKUP_SOURCE configuration, eliminating hardcoded values.
      #
      # @return [String] The pluralized object type name (e.g., "assets", "requesters")
      def evaluate_object_type
        lookup_name = lookup_name_for_evaluator
        return default_object_type if lookup_name.nil?
        lookup_source = lookup_source_for_name(lookup_name)
        return default_object_type if lookup_source.nil?
        lookup_source[:name].to_s.pluralize
      end

      # Returns the model name for the evaluator
      # This method dynamically determines the model name using ObjectTypeRegistry
      # and the LOOKUP_SOURCE configuration, eliminating hardcoded values.
      #
      # @return [String] The model class name (e.g., "Cmdb::ConfigItem", "User")
      def evaluate_model_name
        lookup_name = lookup_name_for_evaluator
        return default_model_name if lookup_name.nil?
        lookup_source = lookup_source_for_name(lookup_name)
        return default_model_name if lookup_source.nil?
        # Return the model name from LOOKUP_SOURCE
        lookup_source[:mod]
      end

      private

      # Determines the lookup name for the current evaluator class
      # This method uses the ObjectTypeRegistry to find the object type for the current
      # evaluator class, then converts it to the corresponding lookup source name.
      #
      # @return [Symbol, nil] The lookup name for the evaluator class
      def lookup_name_for_evaluator
        object_type = find_object_type_for_evaluator_class
        return nil if object_type.nil?
        object_type.to_s.singularize.to_sym
      end

      # Finds the object type for the current evaluator class using ObjectTypeRegistry
      # This method searches through the ObjectTypeRegistry's EVALUATOR_MAP to find
      # which object type corresponds to the current evaluator class.
      #
      # @return [Symbol, nil] The object type for the evaluator class
      def find_object_type_for_evaluator_class
        current_class = self.class
        ObjectTypeRegistry::EVALUATOR_MAP.find { |_object_type, evaluator_class| evaluator_class == current_class }&.first
      end

      # Finds the lookup source configuration for a given lookup name
      # This method searches through the LOOKUP_SOURCE array to find the
      # configuration that matches the provided lookup name.
      #
      # @param lookup_name [Symbol] The lookup name to search for
      # @return [Hash, nil] The lookup source configuration hash
      def lookup_source_for_name(lookup_name)
        LOOKUP_SOURCE.find { |source| source[:name] == lookup_name }
      end

      # Provides a default object type when lookup fails
      # This fallback ensures the system continues to work even if there's
      # a configuration issue with the LOOKUP_SOURCE data.
      #
      # @return [String] A default object type
      def default_object_type
        Rails.logger.warn "[DYNAMIC_LOOKUP_MIXIN] Using default object type for #{self.class.name}"
        "objects"
      end

      # Provides a default model name when lookup fails
      # This fallback ensures the system continues to work even if there's
      # a configuration issue with the LOOKUP_SOURCE data.
      #
      # @return [String] A default model name
      def default_model_name
        Rails.logger.warn "[DYNAMIC_LOOKUP_MIXIN] Using default model name for #{self.class.name}"
        "Object"
      end
    end
  end
end
