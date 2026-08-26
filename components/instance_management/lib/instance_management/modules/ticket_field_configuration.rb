# frozen_string_literal: true

module InstanceManagement
  module Modules
    class TicketFieldConfiguration < InstanceManagement::Core::Configuration
      include ::Ticket::TicketField::Memcache
      include Cache::Memcache::Helpdesk::TicketStatus
      include InstanceManagement::Modules::Helpers::FieldsConfigurationHelper

      def scoper
        preload = [:workspace, :nested_ticket_fields, { 'field_choice_ws_mappings' => [:workspace, :helpdesk_ticket_field] }, ws_field_mappings: :workspace]
        preload << { sections: [:section_picklist_mappings, :section_fields] } if Account.current.sections.ticket_sections.exists?
        Helpdesk::TicketField.includes([:field_choice_ws_mappings, :workspace, ws_field_mappings: :workspace]).where(account_id: Account.current.id, workspace_id: Workspace.current.display_id).where.not("field_options LIKE '%section: true%' AND field_options is NOT NULL")
      end

      def find_child_config_by_api_name(child_module_type, api_name, workspace)
        case child_module_type.to_sym
        when :TicketPicklistConfiguration
          Helpdesk::PicklistValue.find_by(account_id: Account.current.id, api_name: api_name)&.value
        when :TicketStatusChoiceConfiguration
          workspace.ticket_status_values_from_cache.find { |status| status.api_name.eql?(api_name.to_s) }&.status_id
        when :TicketSourceChoiceConfiguration
          workspace.ticket_sources_from_cache.find { |source| source.api_name.eql?(api_name.to_s) }&.choice_id
        else
          nil
        end
      end

      def find_config_by_api_name(api_name, workspace = Workspace.current)
        workspace.ticket_fields.find_by(api_name: api_name, workspace_id: workspace.display_id)
      end

      def export(model)
        Ticket::TicketFieldBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(ticket_field, api_name, model_hash, import_options = {})
        model_hash[:field_options]&.deep_stringify_keys!
        set_target_workspace(model_hash, import_options[:operation_context])
        model_hash[:from_sync] = from_sync?(import_options[:operation_context])
        model_hash[:workspace_config_migration] = workspace_config_migration?
        # incase of sync, we need to fetch fields from inside section too and destroy the section mappings.
        if model_hash[:from_sync]
          ticket_field ||= find_config_by_api_name(api_name)
          Helpdesk::SectionField.where(base_field_id: ticket_field.id).destroy_all if ticket_field.present? && ticket_field.field_type == model_hash[:field_type] && ticket_field.section_field?
        end
        import_helper = InstanceManagement::Modules::Utils::TicketFieldImporter.new(model_hash, self, ticket_field)
        if ticket_field
          status, ticket_field = import_helper.update_field
        else
          status, ticket_field = import_helper.create_ticket_field
        end
        import_result(status, ticket_field)
      end

      def set_target_workspace(model_hash, operation_context)
        return unless operation_context == InstanceManagement::ConfigSet.operation_contexts[:workspace_migration]
        model_hash[:workspace_api_name] = Workspace.current.api_name
        model_hash[:ws_field_mappings].each { |mapping| mapping[:workspace_api_name] = Workspace.current.api_name }
        model_hash[:sections]&.each do |section|
          section[:section_fields]&.each do |field|
            base_field = field[:base_field]
            base_field[:workspace_api_name] = Workspace.current.api_name
            base_field[:ws_field_mappings]&.each { |mapping| mapping[:workspace_api_name] = Workspace.current.api_name }
          end
        end
      end

      def post_import_changes
        clear_cache
        clear_statuses_cache
        clear_workspace_statuses_cache
        Workspace.current.init_configuration_cache
        DataVersion::Account.set(account_id: Account.current.id, entity: Helpdesk::TicketField.name)
      end

      def populate_all_configuration
        super
        scoper.find_each(batch_size: 300) do |record|
          record.class.safe_send(:bulk_populate_configuration, record.nested_ticket_fields)
          record.class.safe_send(:bulk_populate_configuration, record.ticket_statuses)
          record.class.safe_send(:bulk_populate_configuration, record.sections.collect(&:section_fields).flatten.collect(&:base_field)) if record.has_section?
          record.class.safe_send(:bulk_populate_configuration, record.sections)
          record.sections.collect(&:section_fields).flatten.collect(&:base_field).to_a.each do |base_field|
            record.class.safe_send(:bulk_populate_configuration, base_field.nested_ticket_fields)
            populate_picklist_configuration(base_field, base_field.picklist_values)
          end if record.has_section?
          record.class.safe_send(:bulk_populate_configuration, Account.current.ticket_sources) if record.source_field?
          populate_picklist_configuration(record, record.picklist_values)
        end
        Itil::SharedPicklistValue.safe_send(:bulk_populate_configuration, Itil::SharedPicklistValue.where(account_id: Account.current.id).includes([:shareable]))
      end

      # :nocov:
      def verify_all_configurations
        scoper.find_each(batch_size: 300) do |record|
          validate_configuration(record)
          verify_in_batches(record.nested_ticket_fields)
          verify_in_batches(record.ticket_statuses)
          verify_in_batches(record.sections.collect(&:section_fields).flatten.collect(&:base_field)) if record.has_section?
          verify_in_batches(record.sections)
          record.sections.collect(&:section_fields).flatten.collect(&:base_field).to_a.each do |base_field|
            verify_in_batches(base_field.nested_ticket_fields)
            verify_picklist_configurations(base_field.picklist_values)
          end if record.has_section?
          verify_in_batches(Account.current.ticket_sources) if record.source_field?
          verify_picklist_configurations(record.picklist_values)
        end
        verify_in_batches(Itil::SharedPicklistValue.where(account_id: Account.current.id).includes([:shareable]))
        instance_config_ids_tracker
      end
      # :nocov:

      private

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/form_fields/ticket#ticket_fields"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/form_fields/ticket#ticket_fields"
      end
    end
  end
end
