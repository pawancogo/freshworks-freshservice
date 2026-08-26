# frozen_string_literal: true
module AuditLog
  module Transformers
    class Oncall < AuditLog::Transformers::Base
      TRANSFORMERS_HASH = {
        "OCS::Schedule" => ScheduleTransformer,
        "OCS::Shift" => ShiftTransformer,
        "OCS::EscalationPolicy" => EpTransformer,
      }

      def initialize(entry, options = {})
        super(entry, options)
        return if TRANSFORMERS_HASH[entry[:content][:properties][:model]].nil?
        @transformer = TRANSFORMERS_HASH[entry[:content][:properties][:model]].new(entry)
      end

      def transform_description
        return if @transformer.nil?
        @transformer.transform_description
      end

      def object_name(properties)
        transformer.object_name
      end

      def audit_object_id
        transformer.root_object_id
      end

      def object_current_id
        actor[:id]
      end

      def workspace_name(properties)
        transformer.workspace_name || I18n.t("audit_log.workspace.global_workspace")
      end

      def get_user_id
        actor[:id]
      end

      def action
        return transformer.get_action if transformer.respond_to?(:get_action)
        @action
      end

      private

      attr_accessor :entry, :actor, :transformer
    end
  end
end
