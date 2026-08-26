# frozen_string_literal: true

module InstanceManagement
  class DependencyTransformer < Blueprinter::Transformer
    # Examples - refer to respective blueprint view: :config_dependencies
    # Agent export - { user: {dependencies: [list_of_dependencies] }} case with inner dependencies
    # User export - {departments: [], reporting_manager: {}, location: {}} case without inner dependencies

    def transform(hash, object, options)
      inner_dependencies = hash.delete(:dependencies) || []
      hash.values.flatten.compact.each do |value|
        next if value.blank?
        if value.key?(:dependencies)
          inner_dependencies.concat(value[:dependencies]) if value[:dependencies].present?
        else
          inner_dependencies << value
        end
      end
      hash[:dependencies] = inner_dependencies.flatten
      hash.slice!(:dependencies)
    end
  end
end
