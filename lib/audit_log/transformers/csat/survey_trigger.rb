# frozen_string_literal: true

module AuditLog
  module Transformers
    module Csat
      class SurveyTrigger < AuditLog::Transformers::Base
        include TransformerConstants
        include CustomScheduleMethods
        include ActivitiesLog::Transformers::Modules::WorkflowNodesTransformer
        include ActivitiesLog::Transformers::Modules::ConditionNodesTransformer
        include ActivitiesLog::Transformers::Modules::EventNodesTransformer

        SUPPORTED_ATTRIBUTES = {
          name: :name_changes,
          active: :active_changes,
          description: :description_changes,
          position: :position_changes,
          trigger_type: :trigger_type_changes,
          survey_info: :survey_info_changes,
          event: :event_changes,
          schedule: :schedule_changes,
          condition: :condition_changes,
          audience: :audience_changes,
          reminder_days: :reminder_days_changes,
          survey_link_expiry_in_days: :survey_link_expiry_in_days_changes,
          regulate: :regulate_changes,
          channels: :channels_changes
        }

        def transform
          return unless csat_survey_serv_enabled?
          super
        end

        def transform_description
          humanize_state_changes(@action.to_sym, @entry[:content][:changes])
        end

        def node_initialise(changes, operation, type = nil) # override method from workflow_node_transformer
          @humanized_changes = {}
          @changes = changes.dig(:content, :changes, type)
          @properties = changes.dig(:content, :properties)
          @module_type = :ticket
          @operation = operation
        end

        # override methods from workflow_condition_node_transform and workflow_event_node_transformer

        def survey_trigger_condition_create(changes)
          node_initialise(changes, :create, :condition)
          process_condition_create
        end

        def survey_trigger_condition_update(changes)
          node_initialise(changes, :update, :condition)
          process_condition_update
        end

        def survey_trigger_event_create(changes)
          node_initialise(changes, :create, :event)
          process_event_create
        end

        def survey_trigger_event_update(changes)
          node_initialise(changes, :update, :event)
          process_event_update
        end

        def get_label_changes(type, changes, key)
          return changes[:field_name] if changes[:field_name]
          send("get_#{MODULE_MAPPING.key(type)}_labels", key)
        end

        def condition_translate(key, options = {})
          I18n.t("audit_log.survey_trigger.condition.#{key}", **options)
        end

        def event_trans(key, options = {})
          I18n.t("audit_log.survey_trigger.event.#{key}", **options)
        end

        private

        def csat_survey_serv_enabled?
          return false unless ::Account.current.csat_survey_serv? && ::Account.current.itsm_csat_audit_logs?
          (action == 'destroy') ? true : @entry[:content][:changes].present?
        end

        def translate(key, options = {})
          I18n.t("audit_log.survey_trigger.#{key}", **options)
        end

        def humanize_state_changes(action, changes)
          humanize_state_changes = []
          humanize_state_changes << Array.wrap(translate('update.trigger')) if action == :update
          get_state_changes(action, changes, humanize_state_changes)
          humanize_state_changes.compact
        end

        def get_state_changes(action, changes, humanize_state_changes)
          humanize_state_changes << Array.wrap(translate('create.name', { name: changes[:name][1] })) if action == :create # 'added a new trigger' should be at top.
          SUPPORTED_ATTRIBUTES.each do |attribute, method_name|
            attribute_changes = send(method_name, action, changes[attribute]) if changes.key?(attribute)
            next unless attribute_changes
            [:event, :reminder_days].include?(attribute) ? humanize_state_changes.concat(attribute_changes) : humanize_state_changes << attribute_changes
          end
          return unless action == :destroy
          humanize_state_changes << Array.wrap(translate("#{action}.name"))
        end

        def name_changes(action, state_change)
          Array.wrap(translate("#{action}.name", { old_name: state_change[0], new_name: state_change[1], })) if action == :update
        end

        def active_changes(action, state_change)
          return unless action == :update
          state_change[1].to_s.to_bool ? Array.wrap(translate('update.activate')) : Array.wrap(translate('update.deactivate'))
        end

        def position_changes(action, state_change)
          return if state_change[0].blank? || state_change[1].blank?
          Array.wrap(translate('update.position', { old_pos: state_change[0], new_pos: state_change[1] }))
        end

        def channels_changes(action, state_change)
          return if state_change.blank?
          state_change.each_with_object([Array.wrap(translate("#{action}.channel"))]) do |(channel_type, channel_hash), channel_changes|
            channel_type = channel_type.to_s.downcase.split('_').map(&:capitalize).join(' ')
            next if channel_hash[:hidden]
            channel_type = ::Csat::Constants::EMAIL_CHANNEL if channel_type == ::Csat::Constants::EMAIL_EMBED
            handle_portal_changes(channel_hash, channel_changes) and next if channel_type == ::Csat::Constants::PORTAL_CHANNEL.capitalize

            channel_changes << (channel_hash.dig(:type, 0).blank? ? Array.wrap(translate('create.add_channel', { channel_name: channel_type })) : Array.wrap(translate('update.removed_channel', { channel_name: channel_type })))
          end
        end

        def handle_portal_changes(state_change, channel_changes)
          if state_change[:type] && state_change[:type][0].blank?
            channel_changes << Array.wrap(translate('create.add_channel', { channel_name: ::Csat::Constants::PORTAL_CHANNEL.capitalize }))
            channel_changes << Array.wrap(translate('create.portal_content', { content: state_change[:portal_content][1] }))
            channel_changes << Array.wrap(translate('create.button_placeholder_content', { content: state_change[:button_placeholder_content][1] }))
          elsif state_change[:id] && state_change[:id][1].blank?
            channel_changes << Array.wrap(translate('update.removed_channel', { channel_name: ::Csat::Constants::PORTAL_CHANNEL.capitalize }))
          else
            channel_changes << Array.wrap(translate('create.portal_content', { content: state_change[:portal_content][1] })) if state_change[:portal_content]
            channel_changes << Array.wrap(translate('create.button_placeholder_content', { content: state_change[:button_placeholder_content][1] })) if state_change[:button_placeholder_content]
          end
          channel_changes
        end

        def survey_info_changes(action, state_change)
          return Array.wrap(translate("create.survey", { name: state_change[1][:name] })) if state_change[0].blank?
          return Array.wrap(translate("#{action}.survey", { old_val: state_change[0][:name], new_val: state_change[1][:name] })) if state_change[0][:name] != state_change[1][:name]
        end

        def description_changes(action, state_change)
          state_change[0].blank? ? Array.wrap(translate("create.description", { text: state_change[1] })) : Array.wrap(translate("#{action}.description", { old_val: state_change[0], new_val: state_change[1] }))
        end

        def audience_changes(action, state_change)
          state_change = state_change.map { |value| value.is_a?(Array) ? value.compact.join(', ') : value }
          state_change[0].blank? ? Array.wrap(translate("create.audience", { value: state_change[1] })) : Array.wrap(translate("#{action}.audience", { old_value: state_change[0], new_value: state_change[1] }))
        end

        def trigger_type_changes(action, state_change)
          state_change[0].blank? ? Array.wrap(translate("create.type", { type: state_change[1] })) : Array.wrap(translate("#{action}.type", { old_val: state_change[0], new_val: state_change[1] }))
        end

        def reminder_days_changes(action, state_change)
          reminder_changes = []
          if state_change[0].blank?
            state_change[1].each_with_index { |day, num| reminder_changes << Array.wrap(translate("create.#{num + 1}_reminder", { val: day })) }
          elsif state_change[1].blank?
            state_change[0].each_with_index { |_day, num| reminder_changes << Array.wrap(translate("update.#{num + 1}_reminder_removed")) }
          else
            handle_update_reminder(state_change, reminder_changes)
          end
          reminder_changes
        end

        def handle_update_reminder(state_change, reminder_changes)
          old_reminders = state_change[0]
          new_reminders = state_change[1]
          max_length = [old_reminders.length, new_reminders.length].max

          (0...max_length).each do |num|
            old_val = old_reminders[num]
            new_val = new_reminders[num]
            if old_val.nil? && new_val
              reminder_changes << Array.wrap(translate("create.#{num + 1}_reminder", { val: new_val })) # New reminder added
            elsif new_val.nil? && old_val
              reminder_changes << Array.wrap(translate("update.#{num + 1}_reminder_removed")) # Reminder removed
            elsif old_val != new_val
              reminder_changes << Array.wrap(translate("update.#{num + 1}_reminder", { old_val: old_val, new_val: new_val })) # Reminder changed
            end
          end
        end

        def regulate_changes(action, state_change)
          if state_change.is_a?(Hash)
            state_change[:count][0].blank? ? Array.wrap(translate("create.regulate", { count: state_change[:count][1], expiry: state_change[:expiry][1] })) : Array.wrap(translate("#{action}.regulate", { old_count: state_change[:count][0], old_expiry: state_change[:expiry][0],  new_count: state_change[:count][1], new_expiry: state_change[:expiry][1] }))
          else
            state_change[0].blank? ? Array.wrap(translate("create.regulate", { count: state_change[1][:count], expiry: state_change[1][:expiry] })) : Array.wrap(translate("#{action}.removed_regulate", { count: state_change[0][:count], expiry: state_change[0][:expiry] }))
          end
        end

        def schedule_changes(action, state_change)
          schedule_changes = [Array.wrap(translate("event.#{action}.event_title", {event_title: ''}))]
          if state_change.is_a?(Array) && state_change[0].blank?
            process_create_schedule(state_change[1], schedule_changes)
            return schedule_changes
          end
          process_repeat_survey_event(action, state_change, schedule_changes)
          process_trigger_on_or_event(action, state_change, schedule_changes)
          process_start_from_event(action, state_change, schedule_changes)
          process_end_on_after_event(action, state_change, schedule_changes)
          schedule_changes
        end

        def survey_link_expiry_in_days_changes(action, state_change)
          return Array.wrap(translate('create.expiry', { val: state_change[1] })) if state_change[0].blank?
          state_change[1].blank? ? Array.wrap(translate("#{action}.expiry_removed")) : Array.wrap(translate("#{action}.expiry", { old_val: state_change[0], new_val: state_change[1] }))
        end

        %w[event condition].each do |type|
          define_method("#{type}_changes") do |action, state_change|
            process_changes(type, action, state_change)
          end
        end

        def process_changes(type, action, state_change)
          condition_changes = send("survey_trigger_#{type}_#{action}", @entry)
          changes = []
          changes << [condition_changes[:content]] if type == 'condition'
          changes + condition_changes[:sub_contents].map { |item| [item] }
        end
      end
    end
  end
end
