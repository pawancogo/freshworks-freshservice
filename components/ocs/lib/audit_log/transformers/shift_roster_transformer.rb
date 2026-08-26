# frozen_string_literal: true
module AuditLog
  module Transformers
    class ShiftRosterTransformer
      include DateTimeFormatter

      def initialize(properties, changes)
        @model_properties = properties
        @model_changes = changes
        @action = properties[:action].downcase
      end

      def transform_description
        send("#{action}")
      end

      private

      attr_reader :model_properties, :model_changes, :action

      def create
        generate_humanized_changes('create')
      end

      def update
        generate_humanized_changes('update')
      end

      def generate_humanized_changes(action_type)
        humanized_changes = []
        model_changes.map do |attribute, state_change|
          next unless respond_to?("#{attribute}_#{action_type}", true)
          send("#{attribute}_#{action_type}", humanized_changes, state_change)
        end
        other_keys = model_changes.keys - [:shift_event_overrides, :members, :custom_hand_off_start_date, :updated_at]
        humanized_changes << t("roster_type_details_#{action}", { roster_type: model_properties[:roster_type][:name] }) unless other_keys.empty?
        humanized_changes
      end

      def t(key, options)
        I18n.t("audit_log.oncall.description.shift_roster.#{key}",**options)
      end

      def get_agent_list(new_list)
        new_list.map do |agent|
          agent[:name]
        end.join(", ")
      end

      def members_create(humanized_changes, state_change)
        roster_type = model_properties[:roster_type][:name]
        humanized_changes << t('roster_create', { roster_type: roster_type, agent_list: get_agent_list(state_change) })
      end

      def members_update(humanized_changes, state_change)
        roster_type = model_properties[:roster_type][:name]
        humanized_changes << t('roster_update', { roster_type: roster_type, agent_list: get_agent_list(state_change) })
      end

      def shift_event_overrides_update(humanized_changes, state_change)
        state_change.each do |change|
          humanized_changes << t("delegate_#{change[:action].downcase}", {
            agent: change[:user][:name],
            from_date: formated_date(Time.zone.parse(change[:overrideFrom])),
            to_date: formated_date(Time.zone.parse(change[:overrideTo]))
          })
        end
      end
    end
  end
end
