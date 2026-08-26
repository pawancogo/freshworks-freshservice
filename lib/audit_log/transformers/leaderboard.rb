# frozen_string_literal: true
module AuditLog
  module Transformers
    class Leaderboard < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      def initialize(entry, options = {})
        super
        @key = Gamification::Scoreboard::Constants::RESOLUTION_TOKEN_BY_KEY[@properties[:resolution_speed]].to_s
        @name = I18n.t("admin.gamification.gamification_settings.#{@key}") if @name.blank?
      end

      def humanize_update(humanized_changes, changes)
        return humanized_changes unless changes

        changes.each do |attribute, state_change|
          next unless should_process?(attribute.to_s, state_change)

          previous_val = get_value_or_default(state_change[0])
          new_val = get_value_or_default(state_change[1])

          human_change = process_change(previous_val, new_val)
          humanized_changes.push(Array.wrap(human_change)) if human_change.present?
        end

        (humanized_changes.size > 1) ? humanized_changes : nil
      end

      private

      def process_change(previous_val, new_val)
        # we have pushed audit logs with the attribute type already. We are starting to push name as well now. The retition period of the audit logs is 6 months. So, we can remove the type attribute after 6 months.
        sub_module = @entry[:object][:type] || @entry[:object][:name]

        case sub_module.to_sym
        when :scoreboardlevel
          generate_scoreboardlevel_update(previous_val, new_val)
        when :scoreboardrating
          generate_scoreboardrating_update(previous_val, new_val)
        else
          generate_generic_update(previous_val, new_val)
        end
      end

      def generate_scoreboardlevel_update(previous_val, new_val)
        t('update', { field: @name, previous_val: previous_val, new_val: new_val })
      end

      def generate_scoreboardrating_update(previous_val, new_val)
        attribute_name1, attribute_name2 = resolve_scoreboardrating_attributes
        t('update_for', { field1: attribute_name1, field2: attribute_name2, previous_val: previous_val, new_val: new_val })
      end

      def resolve_scoreboardrating_attributes
        if %w[fast_resolution ontime_resolution late_resolution].include?(@key)
          attribute_name1 = I18n.t("audit_log.jolt_common.module.leaderboard.label.points")
        else
          attribute_name1 = I18n.t("audit_log.jolt_common.module.leaderboard.label.score")
        end

        attribute_name2 = I18n.t("admin.gamification.gamification_settings.#{@key}")
        [attribute_name1, attribute_name2]
      end

      def generate_generic_update(previous_val, new_val)
        t('update', { field: @name, previous_val: previous_val, new_val: new_val })
      end

      def get_value_or_default(value)
        (value.presence || '-')
      end
    end
  end
end
