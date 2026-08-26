# frozen_string_literal: true

module StatusPage
  module ModuleMappings
    class Creator < ::ApplicationService
      def initialize(source:, status_page_id:, disruption_id:)
        @source = source
        @status_page_id = status_page_id
        @disruption_id = disruption_id
      end

      def call
        create_module_mapping
      end

      private

      attr_reader :source, :status_page_id, :disruption_id

      def create_module_mapping
        # We are using find_or_initialize_by to avoid this edge case scenario
        # Use case: The incidents are deleted at MS side, but the mappings are not deleted.
        # Now when user tries to call create API, first ProxyService creates an incident in MS side,
        # but the module mapping creation will fail and the consecutive API call on that incident will also fail.
        # In this case alone, we will try to update the newly created disruption_id in the mapping as the old
        # disruption_id is an invalid one in MS side.
        mapping = source.status_page_module_mappings.find_or_initialize_by(
          status_page_id: status_page_id
        )
        mapping.disruption_id = disruption_id

        return true if mapping.save

        source.errors.merge!(mapping.errors) && false
      end
    end
  end
end
