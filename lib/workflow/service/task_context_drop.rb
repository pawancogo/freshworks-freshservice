# frozen_string_literal: true

module Workflow
  module Service
    class TaskContextDrop < BaseDrop
      delegate :source, to: :actual_source

      def before_method(method)
        return handle_date_fields(method) if custom_date_fields?(method)
        if actual_source.respond_to?(method)
          actual_source.safe_send(method)
        else
          super
        end
      end

      def actual_source
        @source
      end

      def planned_start_date
        in_user_time_zone(@source.planned_start_date)
      end

      def planned_end_date
        in_user_time_zone(@source.planned_end_date)
      end

      def planned_start_date_iso
        date_in_iso(@source.planned_start_date)
      end

      def planned_end_date_iso
        date_in_iso(@source.planned_end_date)
      end

      def status
        taskable_type = @source.taskable_type
        Task::Status.fetch_status_name_by_key(taskable_type, @source.status)
      end

      def due_date
        in_user_time_zone(@source.due_date)
      end

      def start_date
        in_user_time_zone(@source.start_date)
      end

      private

      def handle_date_fields(method)
        has_iso_suffix = method.ends_with?('_iso')
        method_name = "#{method.gsub('_iso', '')}"
        has_iso_suffix ? date_in_iso(actual_source.safe_send(method_name)) : in_user_time_zone(actual_source.safe_send(method_name))
      end

      def custom_date_fields?(method)
        method_name = "#{method.gsub('_iso', '')}"
        return unless @source.respond_to?(:taskable_type)
        taskable_type = @source.taskable_type
        return if taskable_type.nil?
        date_field = Account.current.safe_send("#{taskable_type}_task_form").fields.detect { |field| field.name == method_name && field.field_type == :custom_date && field.custom }
        date_field.present?
      end
    end
  end
end
