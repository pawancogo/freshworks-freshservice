# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    class ReleasePopulator < BasePopulator
      sidekiq_options queue: :data_populator
      include CustomFieldValuesPopulatorHelper

      def perform(args)
        args.deep_symbolize_keys!
        additional_info = get_additional_info(args) || {}
        additional_info[:requester_id] = get_requester_id(additional_info.delete(:requester_id))
        additional_info[:department_id] = get_department_id(additional_info.delete(:department_id))
        additional_info[:workspace_id] = set_non_business_current_workspace(args, additional_info.delete(:workspace_id))
        custom_fields = additional_info.delete(:custom_field_attributes) || {}
        additional_info[:custom_field_attributes] = (handle_custom_fields(args) || {}).merge!(custom_fields.with_indifferent_access)
        args[:func_name] = :itil_release
        args[:additional_info] = additional_info
        super(args)
      end

      private

      def handle_custom_fields(args)
        custom_fields = case args[:func_name].to_sym
                        when :release_with_all_req_custom_fields
                          Itil::ReleaseField.all_custom_fields.where(required: true, workspace_id: Workspace.current.display_id)
                        when :release_with_all_custom_fields
                          Itil::ReleaseField.all_custom_fields.where(workspace_id: Workspace.current.display_id)
        end
        generate_custom_field_values(custom_fields) if custom_fields
      end
    end
  end
end
