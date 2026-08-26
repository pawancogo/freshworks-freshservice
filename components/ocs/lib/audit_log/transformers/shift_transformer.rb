# frozen_string_literal: true
module AuditLog
  module Transformers
    class ShiftTransformer < BaseCore::OncallBaseTransformer
      include DateTimeFormatter

      def initialize(entity)
        @model_properties = entity[:content][:properties]
        @model_changes = entity[:content][:changes]
        @action = entity[:action]
        @actor = entity[:actor]
      end

      def transform_description
        send("#{action}")
      end

      def generate_humanized_changes(action_type)
        humanized_changes = super(action_type)
        if model_properties[:destroyed_rosters].present?
          model_properties[:destroyed_rosters].each do |roster|
            humanized_changes << t("roster_destroy", { roster_type: roster[:roster_type]&.downcase })
          end
        end
        humanized_changes
      end

      def base_description(action_type)
        t(action_type, { agent: actor[:name], name: model_properties[:name] })
      end

      private

      attr_reader :model_properties, :model_changes, :action, :actor

      def roster_action(humanized_changes, state_change)
        state_change[1].each do |key, value|
          roster_properties = model_properties[:rosters].find { |r| r[:roster_type][:name]&.downcase == key.to_s.downcase }
          next if roster_properties.nil?
          shift_rtr_tfmr = ShiftRosterTransformer.new(roster_properties, value)
          changes = shift_rtr_tfmr.transform_description
          humanized_changes.concat(changes)
        end
      end

      alias :rosters_create :roster_action
      alias :rosters_update :roster_action

      def create
        changes = generate_humanized_changes('create')
        changes << t("end_date_toggle_create", { action: "disabled" }) if model_changes[:end_date_time].nil?
        changes
      end

      def update
        generate_humanized_changes('update')
      end

      def destroy
        [t('delete', { agent: actor[:name], name: model_properties[:name] })]
      end

      def t(key, options)
        I18n.t("audit_log.oncall.description.shift.#{key}", **options)
      end

      def name_create(humanized_changes, state_change)
        humanized_changes << t("name_create", { name: state_change[1] })
      end

      def start_date_time_create(humanized_changes, state_change)
        humanized_changes << t("start_date_create", { time_stamp: formated_date(Time.zone.parse(state_change[1])) })
      end

      def timezone_create(humanized_changes, state_change)
        humanized_changes << t("timezone_create", { time_zone: state_change[1] })
      end

      def end_date_time_create(humanized_changes, state_change)
        humanized_changes << t("end_date_toggle_create", { action: "enabled" })
        humanized_changes << t("end_date_create", { time_stamp: formated_date(Time.zone.parse(state_change[1])) })
      end

      def name_update(humanized_changes, state_change)
        humanized_changes << t("name_update", { name: state_change[1] })
      end

      def timezone_update(humanized_changes, state_change)
        humanized_changes << t("timezone_update", { time_zone: state_change[1] })
      end

      def end_date_time_update(humanized_changes, state_change)
        if state_change[1].nil?
          humanized_changes << t("end_date_toggle_update", { action: "disabled" })
        elsif state_change[0].nil?
          humanized_changes << t("end_date_toggle_update", { action: "enabled" })
          humanized_changes << t("end_date_update", { time_stamp: formated_date(Time.zone.parse(state_change[1])) })
        else
          humanized_changes << t("end_date_update", { time_stamp: formated_date(Time.zone.parse(state_change[1])) })
        end
      end
    end
  end
end
