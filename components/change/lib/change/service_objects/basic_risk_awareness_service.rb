# frozen_string_literal: true

module Change
  module ServiceObjects
    class BasicRiskAwarenessService
      ITIL_TYPE = 'Itil::Change'

      attr_reader :change

      RISK_AWARENESS_APPROVAL_STATUSES = [
        Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:not_requested],
        Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected],
        Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]
      ].freeze

      SIGNAL_DEFINITIONS = [
        { key: 'wf_blackout_window', condition_method: :blackout_window_present?, field_type: 'custom_dropdown', dom_type: 'dropdown_blank', include_when: :truthy },
        { key: 'maintenance_window_breached', condition_method: :window_breached?, field_type: 'custom_dropdown', dom_type: 'dropdown_blank', include_when: :truthy },
        { key: 'approval_status', condition_method: nil, field_type: 'default_approval_status', dom_type: 'dropdown', include_when: :risk_awareness_approval },
        { key: 'associated_to_incidents_or_problems', condition_method: :no_linked_associations?, field_type: 'custom_dropdown', dom_type: 'dropdown_blank', include_when: :falsy }
      ].freeze

      def initialize(change)
        @change = change
      end

      def call
        signals = compute_signals
        persist_signals(signals)
      end

      def compute_signals
        SIGNAL_DEFINITIONS.filter_map do |signal_def|
          signal = build_signal(signal_def)
          signal if include_signal?(signal_def[:include_when], signal[:value])
        end
      end

      private

      def persist_signals(signals)
        record = change.schema_less_data || change.build_schema_less_data(
          account_id: Account.current.id,
          workspace_id: change.workspace.display_id,
          itil_type: ITIL_TYPE
        )
        record.score_details = { basic_risk_awareness: signals }.to_json
        record.save!
      end

      def include_signal?(conditions, value)
        case conditions
        when :truthy  then value == true
        when :falsy   then value == false
        when :always  then true
        when :risk_awareness_approval then RISK_AWARENESS_APPROVAL_STATUSES.include?(change.approval_status)
        else false
        end
      end

      def build_signal(signal_def)
        {
          name: signal_def[:key],
          value: compute_signal_value(signal_def),
          operator: 'is',
          field_type: signal_def[:field_type],
          evaluate_on: 'change'
        }
      end

      def compute_signal_value(signal_def)
        if signal_def[:key] == 'approval_status'
          approval_status_name
        elsif signal_def[:condition_method]
          send(signal_def[:condition_method])
        else
          false
        end
      end

      def approval_status_name
        Itil::Approval.translate_status_by_key(change.approval_status)
      end

      def blackout_window_present?
        change.wf_blackout_window
      end

      def window_breached?
        change.maintenance_window_breached?
      end

      def no_linked_associations?
        change.tickets.exists? || change.itil_problems.exists?
      end
    end
  end
end
