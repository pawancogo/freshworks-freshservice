# frozen_string_literal: true
module AuditLog
  module Transformers
    class NewGenProject < AuditLog::Transformers::Base
      def initialize(entry, options = {})
        super(entry, options)
      end

      def get_color
        project_deleted? ? 'delete' : @action
      end

      def action_name
        action = project_deleted? ? 'delete' : @action
        I18n.t("audit_log.transformer.action_type.#{action}")
      end

      def audit_object_id
        @entry.dig(:content, :properties, :key)
      end

      def transform_description
        if @action.to_sym == :create
          [project_created_message(@entry[:content][:changes])]
        elsif project_deleted?
          [t('update.state.deleted', { project_name: object_name })]
        else
          humanize_state_changes(@entry[:content][:changes])
        end
      end

      def object_name(properties = @entry[:content][:properties])
        return properties[:name] unless project_deleted?

        @entry.dig(:content, :changes, :name)&.first
      end

      def object_current_id
        @entry.dig(:actor, :id)
      end

      def get_user_id
        object_current_id
      end

      def object_linkable?
        (project_deleted? || project_archived?) ? false : true
      end

      private

      def t(key, options = {})
        I18n.t("audit_log.project.#{key}", **options)
      end

      def humanize_state_changes(changes)
        @humanized_changes = []
        return @humanized_changes if changes.blank?

        changes.each do |attribute, state_change|
          case attribute
          when :name
            handle_name_changes(state_change)
          when :state
            handle_state_changes(state_change)
          when :status_id
            handle_status_changes(state_change)
          when :owner_id
            handle_owner_changes(state_change)
          when :time_zone
            handle_time_zone_changes(state_change)
          when :working_hours
            handle_working_hours_changes(state_change)
          when :public_workspace
            handle_public_workspace_changes(state_change)
          end
        end
        @humanized_changes.compact
      end

      def handle_name_changes(state_change)
        if @entry[:content][:changes][:source_of_creation] && @entry[:content][:changes][:source_of_creation][1] == 'jira'
          @action = 'create'
          return @humanized_changes << t("create.jira", { name: state_change[1] })
        end

        @humanized_changes << t('update.name', { old_name: state_change[0], new_name: state_change[1] })
      end

      def handle_state_changes(state_change)
        case state_change[1]
        when 'active'
          @humanized_changes << t('update.state.activated', { project_name: object_name })
        when 'deactivated'
          @humanized_changes << t('update.state.archived', { project_name: object_name })
        end
      end

      def handle_status_changes(state_change)
        @humanized_changes << t('update.status.desc', {
          old_status: t("update.status.#{state_change[0]}"),
          new_status: t("update.status.#{state_change[1]}")
        })
      end

      def handle_owner_changes(state_change)
        old_owner = fetch_user_name(state_change[0])
        new_owner = fetch_user_name(state_change[1])

        translation_key = if old_owner.nil?
          'update.owner.add'
        elsif new_owner.nil?
          'update.owner.delete'
        else
          'update.owner.modify'
        end

        @humanized_changes << t(translation_key, {
          old_owner: old_owner,
          new_owner: new_owner,
          project_name: object_name
        })
      end

      def fetch_user_name(user_id)
        return nil if user_id.blank?

        user = ::Account.current.users.find_by(id: user_id)
        user.nil? ? I18n.t("audit_log.jolt_common.description.forgotten_user") : "#{user.first_name} #{user.last_name}".strip
      end

      def handle_time_zone_changes(state_change)
        @humanized_changes << t('update.time_zone', {
          old_tz: format_time_zone(state_change[0]),
          new_tz: format_time_zone(state_change[1])
        })
      end

      def format_time_zone(time_zone)
        zone = ActiveSupport::TimeZone[time_zone]
        total_seconds = zone.utc_offset
        hours = total_seconds / 3600
        minutes = (total_seconds.abs % 3600) / 60
        offset_sign = total_seconds.negative? ? "-" : "+"
        "GMT#{offset_sign}#{format('%02d:%02d', hours.abs, minutes)} #{time_zone}"
      end

      def handle_working_hours_changes(state_changes)
        day_names = I18n.t('date.abbr_day_names')
        old_days = state_changes[0].keys.map { |key| key.to_s.to_i }.sort
        new_days = state_changes[1].keys.map { |key| key.to_s.to_i }.sort

        if old_days != new_days
          old_working_days = old_days.map { |d| day_names[d] }.join(', ')
          new_working_days = new_days.map { |d| day_names[d] }.join(', ')
          @humanized_changes << t('update.working_days', {
            old_working_days: old_working_days,
            new_working_days: new_working_days
          })
        end

        old_working_hours = state_changes[0].values.first
        new_working_hours = state_changes[1].values.first

        return unless old_working_hours != new_working_hours

        @humanized_changes << t('update.working_hours', {
          old_from_time: format_time(old_working_hours[:beginning_of_workday]),
          old_to_time: format_time(old_working_hours[:end_of_workday]),
          new_from_time: format_time(new_working_hours[:beginning_of_workday]),
          new_to_time: format_time(new_working_hours[:end_of_workday])
        })
      end

      def format_time(time)
        Time.zone.parse(time).strftime("%I:%M %p").sub(/^0/, '')
      end

      def handle_public_workspace_changes(state_change)
        @humanized_changes << (state_change[1] ? t('update.public') : t('update.private'))
      end

      def project_created_message(changes)
        new_project_name = changes[:name][1]
        return t("create.name", { name: new_project_name }) if changes[:source_of_creation].blank?

        t("create.clone", { name: new_project_name, template_name: changes[:template_project_name][1] })
      end

      def project_deleted?
        @action.to_sym == :update && @entry.dig(:content, :changes, :state)&.last == 'deleted'
      end

      def project_archived?
        @action.to_sym == :update && @entry.dig(:content, :changes, :state)&.last == 'deactivated'
      end
    end
  end
end
