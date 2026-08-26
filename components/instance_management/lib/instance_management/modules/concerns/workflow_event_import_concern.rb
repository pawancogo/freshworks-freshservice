# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Concerns
      module WorkflowEventImportConcern
        extend ActiveSupport::Concern

        def resolve_event(event_hash)
          return event_hash if event_hash[:data].blank?
          event_data = event_hash.dig(:data, :events)
          return event_hash if event_data.blank?
          resolve_event_data(event_data, false)
          resolve_event_performer(event_hash.dig(:data, :performer))
          event_hash
        end

        def resolve_event_data(event_data, custom_nested_field)
          event_data.each do |e_data|
            resolve_event_nested_fields(e_data) if e_data[:field_type].in?(%w[default_category nested_field])
            self.entity_field = entity_field_value_for_event(e_data, custom_nested_field)
            fn, ok = ::InstanceManagement::Utils.test_resolve_static_field(e_data[:name])
            fn_sym = fn.to_sym
            e_data[:to] = resolve_value(e_data[:to], fn_sym) if e_data[:to].present?
            e_data[:from] = resolve_value(e_data[:from], fn_sym) if e_data[:from].present?
            e_data[:value] = resolve_value(e_data[:value], fn_sym) if e_data[:value].present?
            if e_data[:field_type].eql?('default_category')
              ok && (e_data[:name] = fn)
              ok || (e_data[:name] = resolve_default_category_name(fn))
            else
              cond = workspace_config_migration? && fn.in?(%w(service_request incident major_incident)) && Workspace.current.business_workspace?
              cond && (out = Workspace.current.ticket_types_from_cache.first.value.parameterize('_')) && (e_data[:name] = out)
              cond || (ok && (e_data[:name] = fn)) || (e_data[:name] = resolve_event_field_name(fn, entity_field))
            end
            self.entity_field = nil
          end
        end

        # need to add changes for config item
        def resolve_event_field_name(field_name, resolve_name)
          field = fields_list.detect { |field| field.api_name.eql?(field_name.to_s) }
          field && (return field_column_name(field) || field_name)

          selective_sync? && raise(::InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration', Workspace.current.entity_api_name, field_module_type, field_name))
          field_name
        end

        def resolve_default_category_name(field_name)
          field = fields_list.detect { |field| field.api_name.eql?(field_name.to_s) }
          field && (return field.field_name)

          selective_sync? && raise(::InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration', Workspace.current.entity_api_name, field_module_type, field_name))
          field_name
        end

        def resolve_event_nested_fields(e_data)
          Va::WfAutomationDefinition::NESTED_EVENTS_SEPERATION.each do |nested_k|
            resolve_event_data(e_data[nested_k], e_data[:field_type].eql?('nested_field'))
          end
        end

        def resolve_event_performer(performers)
          return if performers&.dig(:members).blank?
          performers[:members] = resolve_value(performers[:members], :user_id)
          performers
        end

        def entity_field_value_for_event(e_data, custom_nested_field)
          e_data[:field_type].present? || custom_nested_field || customizable_default_field(e_data[:name])
        end
      end
    end
  end
end
