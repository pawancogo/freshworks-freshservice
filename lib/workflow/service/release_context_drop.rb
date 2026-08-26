# frozen_string_literal: true

module Workflow
  module Service
    class ReleaseContextDrop < ItilContextDrop
      def priority
        Itil::ReleaseConstants.translate_priority_name(@source.priority)
      end

      def type
        Itil::ReleaseConstants.translate_release_type(@source.type)
      end

      private

      def multiselect_fields?(method)
        false
      end

      def module_name
        "release"
      end
    end
  end
end
