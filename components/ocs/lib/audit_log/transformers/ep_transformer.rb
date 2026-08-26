# frozen_string_literal: true
module AuditLog
  module Transformers
    class EpTransformer < BaseCore::OncallBaseTransformer
      include DateTimeFormatter

      def base_description(action_type)
        t(action_type, { agent: actor[:name], name: model_properties[:name] })
      end

      private

      attr_reader :model_properties, :model_changes, :action, :actor, :keys

      def create
        generate_humanized_changes('create')
      end

      def update
        generate_humanized_changes('update')
      end

      def destroy
        [t('delete', { agent: actor[:name], name: model_properties[:name] })]
      end

      def t(key, options)
        I18n.t("audit_log.oncall.description.escalation_policy.#{key}", **options)
      end

      def get_shift_list(new_list)
        new_list.map do |agent|
          agent[:name]
        end.join(", ")
      end

      def name_create(humanized_changes, state_change)
        humanized_changes << t("name_create", { name: state_change[1] })
      end

      def shifts_create(humanized_changes, state_change)
        humanized_changes << t("shift_create", { shift_list: get_shift_list(state_change[1]) })
      end

      def repeat_count_create(humanized_changes, state_change)
        humanized_changes << t("repeat_times_create", { repeat_times: state_change[1] })
      end

      def status_create(humanized_changes, state_change)
        humanized_changes << t("status_create", { status: state_change[1].eql?("ACTIVE") ? "enabled" : "disabled" })
      end

      def name_update(humanized_changes, state_change)
        humanized_changes << t("name_update", { name: state_change[1] })
      end

      def shifts_update(humanized_changes, state_change)
        humanized_changes << t("shift_update", { shift_list: get_shift_list(state_change[1]) })
      end

      def escalation_policy_paths_update(humanized_changes, state_change)
        humanized_changes << t("path_update", {})
      end

      def conditions_update(humanized_changes, _state_change)
        return if keys.include?("conditions_update")
        keys.add("conditions_update")
        humanized_changes << t("conditions_update", {})
      end

      def condition_type_update(humanized_changes, state_change)
        return if keys.include?("conditions_update")
        keys.add("conditions_update")
        humanized_changes << t("conditions_update", { condition_type: state_change[1] })
      end

      def repeat_count_update(humanized_changes, state_change)
        humanized_changes << t("repeat_times_update", { repeat_times: state_change[1] })
      end

      def status_update(humanized_changes, state_change)
        humanized_changes << t("status_update", { agent: actor[:name], name: model_properties[:name] })
        humanized_changes << t("status_toggle_update", { status: state_change[1].eql?("ACTIVE") ? "enabled" : "disabled" })
      end
    end
  end
end
