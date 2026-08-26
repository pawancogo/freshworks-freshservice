# frozen_string_literal: true

module AuditLog
  module Transformers
    module PortalIpRestriction
      I18N_IP_RESTRICTION = 'audit_log.portal.ip_restriction'.freeze

      private

      def add_ip_restriction_on_create(humanized_changes)
        new_ranges = content_changes.dig(:whitelisted_ip_ranges, 1)
        return if new_ranges.blank?
        ranges_str = format_ip_ranges_for_display(new_ranges)
        humanized_changes << Array.wrap(t('ip_ranges_added', ranges: ranges_str))
      end

      def process_ip_restriction_enabled_change(humanized_changes, changes)
        state_change = changes[:whitelisted_ip_enabled]
        return unless state_change
        return if state_change[0] == state_change[1]
        new_enabled = state_change[1]
        if new_enabled
          humanized_changes << Array.wrap(t('ip_restriction_enabled'))
        else
          humanized_changes << Array.wrap(t('ip_restriction_disabled'))
        end
      end

      def process_ip_restriction_applies_to_change(humanized_changes, changes)
        state_change = changes[:whitelisted_ip_applies_to_agents]
        return unless state_change
        old_label = ip_restriction_applies_to_label(state_change[0])
        new_label = ip_restriction_applies_to_label(state_change[1])
        return if old_label == new_label
        humanized_changes << Array.wrap(t('ip_restriction_applies_to_modified', old_val: old_label, new_val: new_label))
      end

      def ip_restriction_applies_to_label(applies_only_to_agents)
        subkey = applies_only_to_agents ? 'agents_only' : 'agents_and_requesters'
        I18n.t("#{I18N_IP_RESTRICTION}.#{subkey}")
      end

      def process_ip_restriction_change(humanized_changes, state_change, changes = {})
        old_ranges = state_change[0] || []
        new_ranges = state_change[1] || []
        return if old_ranges == new_ranges

        old_normalized = ip_range_fingerprints(old_ranges)
        new_normalized = ip_range_fingerprints(new_ranges)
        added = new_normalized - old_normalized
        removed = old_normalized - new_normalized

        enabled_change = changes[:whitelisted_ip_enabled]
        enabled_turned_on = enabled_change && enabled_change[1] == true

        if old_ranges.blank? && new_ranges.present?
          append_ip_ranges_when_enabling_from_empty(humanized_changes, added, enabled_turned_on)
          return
        end

        if old_ranges.present? && new_ranges.blank?
          humanized_changes << Array.wrap(t('ip_restriction_disabled'))
          return
        end

        append_ip_range_delta_lines(humanized_changes, added, removed)
      end

      def append_ip_ranges_when_enabling_from_empty(humanized_changes, added, enabled_turned_on)
        humanized_changes << Array.wrap(t('ip_restriction_enabled')) unless enabled_turned_on
        added.each { |r| humanized_changes << Array.wrap(t('ip_range_added', range: format_single_ip_range(r))) }
      end

      def append_ip_range_delta_lines(humanized_changes, added, removed)
        if added.size == 1 && removed.size == 1
          humanized_changes << Array.wrap(t('ip_range_modified', old_range: format_single_ip_range(removed.first), new_range: format_single_ip_range(added.first)))
          return
        end

        added.each { |r| humanized_changes << Array.wrap(t('ip_range_added', range: format_single_ip_range(r))) }
        removed.each { |r| humanized_changes << Array.wrap(t('ip_range_deleted', range: format_single_ip_range(r))) }
      end

      def format_single_ip_range(range_str)
        s, e = range_str.split('-', 2)
        e ? "#{s} - #{e}" : range_str
      end

      def format_ip_ranges_for_display(ip_ranges)
        fp = ip_range_fingerprints(ip_ranges)
        fp.present? ? fp.join(',') : TransformerConstants::NONE
      end

      def ip_range_fingerprints(ranges)
        (ranges || []).filter_map do |r|
          h = coerce_to_indifferent_hash(r)
          s, e = h[:start_ip], h[:end_ip]
          "#{s}-#{e}" if s.present? && e.present?
        end
      end
    end
  end
end
