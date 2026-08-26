# frozen_string_literal: true

module BulkImport
  module Processors
    class EntityProcessorFactory
      PROCESSORS = {
        ticket: 'BulkImport::Processors::TicketEntityProcessor',
        note: 'BulkImport::Processors::NoteEntityProcessor',
        requester: 'BulkImport::Processors::ContactEntityProcessor',
        agent: 'BulkImport::Processors::AgentEntityProcessor'
      }.freeze

      def self.get_processor(entity_type, args)
        processor_class_name = PROCESSORS[entity_type]
        raise ArgumentError, "No processor found for entity type: #{entity_type}" unless processor_class_name
        processor_class = processor_class_name.constantize
        processor_class.new(args)
      rescue NameError => e
        raise ArgumentError, "Processor class not found: #{processor_class_name} (#{e.message})"
      end
    end
  end
end
