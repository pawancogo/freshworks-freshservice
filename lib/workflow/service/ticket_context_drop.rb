# frozen_string_literal: true

module Workflow
  module Service
    class TicketContextDrop < BaseDrop
      delegate :source, to: :actual_source

      def before_method(method)
        return handle_multiselect_meta_fields(method) if multiselect_fields?(method)
        return handle_date_fields(method) if custom_date_fields?(method)
        if actual_source.respond_to?(method)
          actual_source.safe_send(method)
        elsif actual_source.respond_to?("#{method}_#{Account.current.id}")
          actual_source.safe_send("#{method}_#{Account.current.id}")
        else
          super
        end
      end

      def actual_source
        @source
      end

      def priority
        TicketConstants.priority_list[@source.priority]
      end

      def catagory_def
        @source.category
      end

      def sub_category_def
        @source.sub_category
      end

      def item_category_def
        @source.item_category
      end

      def department
        @source.department_name
      end

      TicketConstants::URGENCY_IMPACT.each do |ticket_field|
        define_method("#{ticket_field}") do
          TicketConstants.send("translate_#{ticket_field}_name", @source.send("#{ticket_field}"))
        end
      end

      def status
        @source.status_name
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

      def created_at
        in_user_time_zone(@source.created_at)
      end

      def created_at_iso
        date_in_iso(@source.created_at)
      end

      private

      def handle_multiselect_meta_fields(method)
        if method.ends_with?('_email')
          method_name = "#{method.gsub('_email', '')}_#{Account.current.id}_email"
        elsif method.ends_with?("_id")
          method_name = "#{method.gsub('_id', '')}_#{Account.current.id}_id"
        end
        actual_source.safe_send(method_name)
      end

      def multiselect_fields?(method)
        (method.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup']) || method.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_lookup'])) && (method.ends_with?('_id') || method.ends_with?('_email'))
      end

      def handle_date_fields(method)
        has_iso_suffix = method.ends_with?('_iso')
        method_name = "#{method.gsub('_iso', '')}_#{Account.current.id}"
        has_iso_suffix ? date_in_iso(actual_source.safe_send(method_name)) : in_user_time_zone(actual_source.safe_send(method_name))
      end

      def custom_date_fields?(method)
        method_name = "#{method.gsub('_iso', '')}_#{Account.current.id}"
        date_fields_by_name = Account.current.active_ticket_fields.custom_date_fields.index_by(&:name)
        date_fields_by_name[method_name].present?
      end
    end
  end
end
