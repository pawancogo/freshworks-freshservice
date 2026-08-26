# frozen_string_literal: true

module AuditLog
  module Transformers
    module TpcrDefaultFieldValueTransformer
      # Transforms default field values for various modules (ticket, problem, change, release)
      def tpcr_default_field_value(key, mod, value)
        case key.to_sym
        when :urgency
          urgency_field_value(value.to_i)
        when :impact
          impact_field_value(mod.to_sym, value.to_i)
        when :risk
          risk_field_value(value.to_i)
        when :change_type
          change_type_field_value(value.to_i)
        when :release_type
          release_type_field_value(value.to_i)
        when :priority
          priority_field_value(mod.to_sym, value.to_i)
        when :approval_status
          approval_status_value(value.to_i)
        when :status
          status_field_value(mod.to_sym, value.to_i)
        else
          value
        end
      end

      private

      def urgency_field_value(value)
        TicketConstants::api_urgency_list.detect { |x| x[:id].eql?(value) }&.dig(:value)
      end

      def risk_field_value(value)
        Itil::ChangeConstants.risk_list.to_h.invert[value]
      end

      def change_type_field_value(value)
        Itil::ChangeConstants.change_type_list_name.to_h[value]
      end

      def release_type_field_value(value)
        Itil::ReleaseConstants.release_type_list_name.to_h[value]
      end

      def impact_field_value(mod, value)
        if mod.eql?(:ticket)
          TicketConstants::api_impact_list.detect { |x| x[:id].eql?(value) }&.dig(:value)
        elsif mod.eql?(:problem)
          Itil::ProblemConstants::impact_list.to_h.invert[value]
        elsif mod.eql?(:change)
          Itil::ChangeConstants.impact_list.to_h.invert[value]
        end
      end

      def priority_field_value(mod, value)
        case mod
        when :ticket
          TicketConstants::priority_list[value]
        when :change
          Itil::ChangeConstants::priorities_list_name.to_h[value]
        when :problem
          Itil::ProblemConstants::priorities_list_name.to_h[value]
        when :release
          Itil::ReleaseConstants::priorities_list_name.to_h[value]
        end
      end

      def approval_status_value(value)
        I18n.t("itil.ticket.approvals.#{Itil::Approval::APPROVAL_NAMES_BY_KEY[0].to_s}")
      end

      def status_field_value(mod, value)
        if mod.eql?(:ticket)
          Helpdesk::TicketStatus.status_names_by_key(::Account.current)[value.to_i]
        else
          Itil::Status.status_names_by_key(::Account.current, mod)[value.to_i]
        end
      end
    end
  end
end
