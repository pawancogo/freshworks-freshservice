# frozen_string_literal: true
module AuditLog
  module Transformers
    class ChangeLifecycle < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      def humanize_update(humanized_changes, changes)
        return if handle_toggled_status(humanized_changes, changes)
        humanized_changes << Array.wrap(t('updation', { module_name: @module_name, name: @name }))
        handle_reordered_states(humanized_changes, changes)
        handle_state_list(humanized_changes, changes)
        handle_state_transitions(humanized_changes, changes)
      end

      private

      def handle_toggled_status(humanized_changes, changes)
        toggled = changes.dig(:toggled)
        return false unless toggled

        status_change = changes.dig(:status)
        status = status_change[1].dig(:name)
        ui_str = (status == 'active') ? module_level_translation('enabled', { module_name: @module_name, name: @name }) : module_level_translation('disabled', { module_name: @module_name, name: @name })
        humanized_changes << Array.wrap(ui_str)
        true
      end

      def handle_reordered_states(humanized_changes, changes)
        reordered_states = changes.dig(:reordered_states)
        humanized_changes << Array.wrap(module_level_translation('reorder_states')) if reordered_states
      end

      def handle_state_list(humanized_changes, changes)
        state_list = changes.dig(:state_list)
        return unless state_list

        added_states = state_list.dig(:added)
        removed_states = state_list.dig(:removed)
        added_states.each do |state|
          humanized_changes << Array.wrap(module_level_translation('add_state', { status: state.dig(:name) }))
        end
        removed_states.each do |state|
          humanized_changes << Array.wrap(module_level_translation('remove_state', { status: state.dig(:name) }))
        end
      end

      def handle_state_transitions(humanized_changes, changes)
        state_transitions = changes.dig(:state_transitions)
        return unless state_transitions

        added_transitions = state_transitions.dig(:added)
        removed_transitions = state_transitions.dig(:removed)
        added_transitions.each do |transition|
          humanized_changes << Array.wrap(module_level_translation('add_transition', { from_status: transition.dig(:from_state), to_status: transition.dig(:to_state) }))
        end
        removed_transitions.each do |transition|
          humanized_changes << Array.wrap(module_level_translation('remove_transition', { from_status: transition.dig(:from_state), to_status: transition.dig(:to_state) }))
        end
      end
    end
  end
end
