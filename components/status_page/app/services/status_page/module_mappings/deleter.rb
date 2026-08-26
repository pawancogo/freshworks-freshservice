# frozen_string_literal: true

module StatusPage
  module ModuleMappings
    class Deleter < ::ApplicationService
      # This service supports deletion at mapping level or source level
      # If mapping is provided, it will delete the mapping
      # If mapping is not provided, it will delete all mappings for the source
      def initialize(source:, mapping: nil)
        @source = source
        @mapping = mapping
      end

      def call
        delete_mappings
      end

      private

      attr_reader :source, :mapping

      def delete_mappings
        if mapping
          # Delete single mapping (callback handles status_page_ref_id)
          mapping.destroy
        else
          # Delete all mappings for source (bypass callbacks, set ref_id directly)
          source.status_page_module_mappings.delete_all
          source.update(status_page_ref_id: nil)
        end
      end
    end
  end
end
