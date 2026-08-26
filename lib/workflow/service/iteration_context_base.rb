# frozen_string_literal: true

module Workflow
  module Service
    class IterationContextBase
      def initialize(attrs = {}, key = nil)
        @attributes = {}
        attrs.each do |key, val|
          value = val.is_a?(Hash) ? self.class.new(val, key) : val
          @attributes[key.to_s] = value
        end
        @key = key
      end

      def method_missing(name, *args)
        method_name = name.to_s
        return @attributes[method_name] if @attributes.key?(method_name)
        super
      end

      def respond_to_missing?(name, include_private = false)
        method_name = name.to_s
        @attributes.key?(method_name) || super
      end

      def to_liquid
        @liquid_drop ||= IterationContextDrop.new(self)
      end

      ASSOCIATED_ENTITY_CLASS_MAP = {
        'minor_tickets'      => 'Workflow::Service::TicketContext',
        'successor_tickets'  => 'Workflow::Service::TicketContext',
        'tickets_caused'     => 'Workflow::Service::TicketContext',
        'tickets'            => 'Workflow::Service::TicketContext',
        'itil_problems'      => 'Workflow::Service::ProblemContext',
        'itil_changes'       => 'Workflow::Service::ChangeContext',
        'itil_change_causes' => 'Workflow::Service::ChangeContext',
        'itil_tasks'         => 'Workflow::Service::TaskContext',
        'config_items'       => 'Workflow::Service::AssetContext'
      }.freeze

      PARENT_TYPE_CONTEXT_MAP = {
        'ticket'   => 'Workflow::Service::TicketContext',
        'change'   => 'Workflow::Service::ChangeContext',
        'problem'  => 'Workflow::Service::ProblemContext',
        'release'  => 'Workflow::Service::ReleaseContext'
      }.freeze

      # Factory method
      def self.build(parent_type:, name: nil, evaluate_on: nil, **attrs)
        klass_name = case parent_type.to_s
        when 'ticket_fields', 'change_fields', 'sr_lookup_fields'
          'Workflow::Service::MultiselectFieldContext'
        when 'parser'
          'Workflow::Service::ParserContext'
        when 'reader'
          'Workflow::Service::ReaderContext'
        when 'ticket', 'change', 'problem', 'release'
          ASSOCIATED_ENTITY_CLASS_MAP.fetch(name.to_s, PARENT_TYPE_CONTEXT_MAP[parent_type.to_s])
        else
          'Workflow::Service::IterationContextBase'
        end
        klass_name.constantize.new(attrs, name.to_s)
      end
    end
  end
end
