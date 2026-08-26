# frozen_string_literal: true

module AuditLog
  module Transformers
    class DataArchival < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      TICKET_ARCHIVE_AFTER_OPTIONS = [
        { id: '6', label: I18n.t('audit_log.jolt_common.module.data_archival.label.ticket_archival_options.six_months') },
        { id: '12', label: I18n.t('audit_log.jolt_common.module.data_archival.label.ticket_archival_options.one_year') },
        { id: '18', label: I18n.t('audit_log.jolt_common.module.data_archival.label.ticket_archival_options.one_and_half_year') },
        { id: '24', label: I18n.t('audit_log.jolt_common.module.data_archival.label.ticket_archival_options.two_years') },
        { id: '36', label: I18n.t('audit_log.jolt_common.module.data_archival.label.ticket_archival_options.three_years') }
      ].freeze

      def initialize(entry, options = {})
        super
      end

      def object_type(content)
        'data_archival'
      end

      def object_linkable?
        false
      end

      def humanize_update(humanized_changes, changes)
        config_change = process_config_change(changes[:config])
        humanized_changes << config_change
        humanized_changes
      end

      private

      def process_config_change(state_change)
        old_config, new_config = extract_config_values(state_change)
        old_label = find_label(old_config)
        new_label = find_label(new_config)
        format_config_change_message(old_label, new_label)
      end

      def extract_config_values(state_change)
        [state_change[0][:archive_ticket_after], state_change[1][:archive_ticket_after]]
      end

      def find_label(config_value)
        TICKET_ARCHIVE_AFTER_OPTIONS.find { |option| option[:id] == config_value.to_s }[:label]
      end

      def format_config_change_message(old_label, new_label)
        attribute_name = I18n.t('audit_log.jolt_common.module.data_archival.label.archive_tickets_message_pre')
        previous_val = "#{old_label} #{I18n.t('audit_log.jolt_common.module.data_archival.label.archive_tickets_message_post')}"
        new_val = "#{new_label} #{I18n.t('audit_log.jolt_common.module.data_archival.label.archive_tickets_message_post')}"
        [t('update_quotes', { field: attribute_name, previous_val: previous_val, new_val: new_val })]
      end
    end
  end
end
