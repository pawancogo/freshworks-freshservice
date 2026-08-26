# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    class TicketPopulator < BasePopulator
      sidekiq_options queue: :data_populator
      include CustomFieldValuesPopulatorHelper

      def perform(args)
        args.deep_symbolize_keys!
        additional_info = get_additional_info(args) || {}
        additional_info[:requester_id] = get_requester_id(additional_info.delete(:requester_id))
        additional_info[:responder_id] = get_responder_id(additional_info.delete(:responder_id))
        additional_info[:department_id_value] = get_department_id(additional_info.delete(:department_id))
        additional_info[:workspace_id] = set_current_workspace(additional_info.delete(:workspace_id))
        custom_fields = additional_info.delete(:custom_field) || {}
        additional_info[:custom_field] = (handle_custom_fields(args) || {}).merge!(custom_fields.with_indifferent_access)
        args[:additional_info] = additional_info
        super(args)
      end

      private

      def handle_custom_fields(args)
        custom_fields = case args[:func_name].to_sym
                        when :ticket_with_all_req_custom_fields
                          Helpdesk::TicketField.all_custom_fields.mandatory_fields
                        when :ticket_with_all_custom_fields
                          Helpdesk::TicketField.all_custom_fields
        end
        generate_custom_field_values(custom_fields) if custom_fields
      end

      def create_associations(func_name, association, additional_info)
        if [:ticket_with_all_req_custom_fields, :ticket_with_all_custom_fields].include?(func_name)
          super(func_name, association, additional_info.merge!(ticket: additional_info.delete(func_name)))
        else
          super
        end
      end
    end
  end
end
