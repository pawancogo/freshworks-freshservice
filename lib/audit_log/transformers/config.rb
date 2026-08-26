# frozen_string_literal: true
module AuditLog
  module Transformers
    class Config < AuditLog::Transformers::ModuleTransformer
      TRANSFORMERS_HASH = {
        "archival" => AuditLog::Transformers::DataArchival,
        "ws_closure_rules_ticket" => AuditLog::Transformers::ClosureRuleTicket,
        "ws_closure_rules_problem" => AuditLog::Transformers::ClosureRuleProblem,
        "esign_settings" => AuditLog::Transformers::EsignSettings
      }

      def initialize(entry, options = {})
        super(entry, options)
        return if TRANSFORMERS_HASH[entry[:content][:properties][:config_type_name]].nil?
        @transformer = TRANSFORMERS_HASH[entry[:content][:properties][:config_type_name]].new(entry)
      end

      def transform_description
        return if @transformer.nil?
        @transformer.transform_description
      end

      def object_type(content)
        @transformer.object_type(content)
      end

      def object_name(properties)
        @transformer.object_name(properties)
      end
    end
  end
end
