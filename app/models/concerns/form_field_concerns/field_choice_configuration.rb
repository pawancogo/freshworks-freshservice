# frozen_string_literal: true
module FormFieldConcerns
  module FieldChoiceConfiguration
    extend ActiveSupport::Concern
    included do
      include ::InstanceManagement::ConfigurationConcern
      include ::InstanceManagementConcerns::ApiNameGenerator
      # Since we are marking field as mandatory dependency this is not needed
      # after_save :populate_configuration
      alias_attribute :api_name, :internal_name
      alias_attribute :configuration_label, :value
      private

      # Since for now we dont have any method to find parent of this choice skipping this
      def skip_im_dependency
        true
      end
    end
  end
end
