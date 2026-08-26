# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Helpers
      module FieldsHelper # Common methods for TCPR import/export.
        FIELD_NAME_CONFIG_MAPPINGS = {
          'requester_group_id' => 'RequesterGroupConfiguration',
          'location_id' => 'LocationConfiguration',
          'department_id' => 'DepartmentConfiguration',
          'agent_group_id' => 'AgentGroupConfiguration',
          'ci_type_id' => 'AssetTypeConfiguration'
        }

        TICKET_STATUS_IM_ACCESSIBLE_KEYS = %i(name customer_display_name stop_sla_timer is_default api_name status_id deleted position)
        ITIL_STATUS_IM_ACCESSIBLE_KEYS = %i(name api_name custom_field_type is_default deleted sla_timer status_id position)
        HELPDESK_PICKLIST_IM_ACCESSIBLE_KEYS = %i(value api_name sub_picklist_values_attributes pickable_type position)

        def update_field
          validate_field_type
          preprocess_field_details

          if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(custom_field.field_type)
            is_saved = process_nested_fields
            return :system_failed, custom_field unless is_saved
          end
          # Adding temp fix to delete field_choice_ws_mappings key
          extract_choice_ws_mappings

          if custom_field.is_a?(Helpdesk::TicketField) && field_details[:field_options].present?
            %w[agent_choices requester_choices].each do |key|
              field_details[:field_options][key.to_sym] = field_details[:field_options].delete(key) if field_details[:field_options].dig(key).present?
              field_details[:field_options][key.to_sym]&.each(&:deep_symbolize_keys!)
            end
          end

          if custom_field.update!(field_details)
            status = @partially_completed ? :partially_completed : :completed
          else
            status = :validation_failed
          end
          return status, custom_field
        end

        private

        def execute_in_workspace(api_name)
          return yield if Workspace.current.api_name == api_name
          begin
            prev_ws_current = Workspace.current
            fetch_workspace(api_name).try(:make_current)
            yield
          ensure
            prev_ws_current.make_current
          end
        end

        def fetch_workspace(api_name)
          Account.current.workspaces_from_cache.detect { |ws| ws.api_name == api_name }
        end

        def fetch_workspace_id(api_name)
          fetch_workspace(api_name)&.display_id
        end

        def extract_category_choices_params
          field_details.delete(:shared_category_choices)
        end

        def set_workspace_id
          field_details[:workspace_id] = fetch_workspace_id(field_details.delete(:workspace_api_name))
        end

        def process_field_configuration
          process_conditions
          process_field_ws_mappings
          set_workspace_id
        end

        ### preprocess field data starts ###

        def preprocess_field_details
          remove_unneeded_keys
          process_conditions
          process_choices if pickable_field?
          process_field_ws_mappings
          process_category_choices(extract_category_choices_params) if custom_field.category_field?
          process_ticket_related_details
        end

        def remove_unneeded_keys
          field_details.delete(:field_type)
          field_details.delete(:type)
          field_details.delete(:name)
          field_details.delete(:workspace_api_name)
          field_details.delete(:from_sync)
        end

        def pickable_field?
          custom_field.status_field? || Helpdesk::TicketField::ALL_PICKABLE_TYPES.include?(custom_field.field_type)
        end

        def process_ticket_related_details
          return unless custom_field.is_a?(Helpdesk::TicketField)
          process_source_choices if custom_field.try(:source_field?)
          process_workspace_choice_mappings if custom_field.ticket_type_field?
          process_ticket_sections(custom_field, field_details.delete(:sections)) if custom_field&.section_dropdown?
        end

        ### nested fields processing starts ###

        def process_nested_fields
          nested_fields = field_details.delete(:levels) || []
          current_nested_data = fetch_current_nested_data(nested_fields)

          nested_fields.each do |nested_data|
            nested_data.symbolize_keys!
            update_or_create_nested_field(current_nested_data, nested_data)
          end
        end

        def fetch_current_nested_data(nested_fields)
          custom_field.nested_fields.where(api_name: nested_fields.pluck(:api_name)).index_by(&:api_name)
        end

        def update_or_create_nested_field(current_nested_data, nested_data)
          nested_data.delete(:name)
          nested_field = current_nested_data.dig(nested_data[:api_name])
          if nested_field
            fields_to_update = nested_data.transform_values { |value| (value.is_a?(String) && value.empty?) ? nil : value }.reject { |_, v| v.nil? }
            nested_field.update(fields_to_update)
          elsif custom_field.nested_fields.where(level: 3).empty?
            build_dependent_field(custom_field, nested_data)
          else
            raise InstanceManagement::Exceptions::NestedLevelConflictException.new(I18n.t('instance_management.config_validations.ticket_field.nested_field_validation'))
          end
        end

        ### lookup condition processing starts ###

        def process_conditions
          conditions = extract_conditions
          return unless conditions && @instance_configuration.present?

          transform_conditions(conditions)

          update_field_options(conditions)
        end

        def extract_conditions
          field_details[:field_options]&.delete('conditions')
        end

        def transform_conditions(conditions)
          business_object = Workspace.current.business_objects.find_by(api_name: field_details[:field_options]['bo_api_name']) if field_details[:field_options].key?('bo_api_name')
          conditions.map! do |cond|
            lego_field = business_object.lego_fields.find { |field| field.name.eql?(cond['name']) } if business_object.present?
            module_type = FIELD_NAME_CONFIG_MAPPINGS[cond['name']]&.to_sym
            if module_type && cond['value'] != "null"
              cond['value'] = resolve_config(module_type, cond['value'])
            elsif cond['parent_value'].eql?('ticket_fields')
              resolved_id = resolve_config(:TicketFieldConfiguration, cond['value'])
              cond['value'] = Account.current.ticket_fields.find_by(id: resolved_id)&.name
            elsif cond['parent_value'].eql?('current_user')
              resolved_id = resolve_config(:UserFieldConfiguration, cond['value'])
              cond['value'] = Account.current.all_contact_fields.find_by(id: resolved_id)&.name
            elsif lego_field&.type.in?([Itil::BusinessObject::BoConstants::FIELD_TYPES[:auto_complete], Itil::BusinessObject::BoConstants::FIELD_TYPES[:relationship], Itil::BusinessObject::BoConstants::FIELD_TYPES[:section]])
              cond = Itil::BusinessObject::ImLegoFieldsHelper.resolve_filter_value(cond, @instance_configuration).deep_stringify_keys!
              cond.delete('resolver_meta')
              cond.delete('name_module_type')
              cond.delete('name_api_name')
            end
            cond
          end
          conditions.compact!
        end

        def resolve_config(module_type, value, **options)
          @instance_configuration.safe_send(:resolve, module_type, value, options)&.to_s
        end

        def update_field_options(conditions)
          if field_details[:field_options].key?('bo_id')
            bo_api_name = field_details[:field_options]['bo_api_name']
            bo_id_str = resolve_config(:'BusinessObjectConfiguration', bo_api_name, save_partially_completed: true)
            if bo_id_str.present?
              bo_id = bo_id_str.to_i
              field_details[:field_options]['bo_id'] = bo_id
              data_source_arr = field_details[:field_options]['data_source'].split('_')
              data_source_arr[-1] = bo_id
              field_details[:field_options]['data_source'] = data_source_arr.join('_')
            else
              @partially_completed = true
            end
          end
          field_details[:field_options]['conditions'] = conditions
        end

        ### picklist processing starts ###

        def process_picklist_data(field_details, assoc, picklist_data, parent_picklist = nil, level = 1)
          return unless custom_field
          assoc_type = assoc[0].constantize
          assoc_key = assoc[1]
          parent_picklist ||= custom_field
          current_picklists = get_current_picklists(assoc_type, picklist_data, parent_picklist)

          # remove_choices(parent_picklist, picklist_data) # delete is not supported today.

          picklist_data.each do |pk_data|
            picklist_value = current_picklists.dig(pk_data[:api_name])
            picklist_value = update_or_add_picklist_value(pk_data, picklist_value, parent_picklist, assoc_type)
            process_sub_picklist_data(pk_data, assoc, picklist_value, level + 1) if can_process_sub_picklist?(level, picklist_value)
          end
        end

        def can_process_sub_picklist?(level, picklist_value)
          custom_field.nested_field? && level < 3 && !picklist_value.new_record?
        end

        def get_current_picklists(assoc_type, picklist_data, field)
          pickable_column = begin
            case assoc_type.to_s
            when 'Helpdesk::TicketStatus'
              :ticket_field_id
            when 'Itil::Status'
              :custom_field_id
            else
              :pickable_id
            end
          end
          assoc_type.where( account_id: Account.current.id, "#{pickable_column}": field.id, api_name: picklist_data.pluck(:api_name) )&.index_by(&:api_name)
        end

        def update_or_add_picklist_value(pk_data, picklist_value, parent_picklist, assoc_type)
          if picklist_value
            attrs = picklist_attributes(picklist_value, pk_data)
            picklist_value.update(attrs)
          else
            picklist_value = add_picklist_value(parent_picklist, pk_data, assoc_type)
          end
          picklist_value
        end

        def add_picklist_value(parent_picklist, pk_data, assoc_type)
          parent_picklist ||= custom_field
          new_picklist = build_picklist_value(parent_picklist, pk_data, assoc_type)
          parent_picklist.save!
          new_picklist
        end

        def build_picklist_value(parent_picklist, pk_data, assoc_type)
          association, accessible_keys = case assoc_type.name
                                         when Helpdesk::TicketStatus.to_s
                                           [parent_picklist.ticket_statuses, TICKET_STATUS_IM_ACCESSIBLE_KEYS]
                                         when Itil::Status.to_s
                                           [parent_picklist.itil_statuses, ITIL_STATUS_IM_ACCESSIBLE_KEYS]
                                         else
                                           [parent_picklist.picklist_values, HELPDESK_PICKLIST_IM_ACCESSIBLE_KEYS]
          end

          pk_data[:position] = (association.pluck(:position).max || 0) + 1
          association.build(pk_data.slice(*accessible_keys))
        end

        def process_sub_picklist_data(pk_data, assoc, parent_picklist, level)
          sub_assoc = [assoc[0], :sub_picklist_values_attributes]
          sub_picklist_data = pk_data.delete(:sub_picklist_values_attributes) || []
          process_picklist_data(pk_data, sub_assoc, sub_picklist_data, parent_picklist, level)
        end

        def remove_choices(parent_picklist, picklist_data)
          if parent_picklist.is_a?(Helpdesk::PicklistValue)
            choices = parent_picklist.sub_picklist_values.map(&:api_name)
          else
            parent_picklist ||= custom_field
            choices = parent_picklist.picklist_values.map(&:api_name)
          end
          choices_to_remove = choices - picklist_data.map { |c| c[:api_name] }
          Helpdesk::PicklistValue.where(api_name: choices_to_remove).delete_all if choices_to_remove.present?
        end

        ### Field workspace mapping processing starts here ###

        def process_field_ws_mappings
          field_ws_mappings = extract_field_ws_mappings
          Rails.logger.info("Extracted workspace mappings from field_details: #{field_ws_mappings.inspect}")
          return unless field_ws_mappings

          filtered_workspaces = filter_workspaces(field_ws_mappings)
          current_ws_mappings = fetch_current_ws_mappings(filtered_workspaces, :ws_field_mappings)
          Rails.logger.info("Processing field details workspace mappings for #{filtered_workspaces.inspect}, current_ws_mappings: #{current_ws_mappings.inspect}")

          field_ws_mappings.each do |field_mapping|
            workspace_id = fetch_workspace_id(field_mapping[:workspace_api_name])
            Rails.logger.info("Field mapping: #{field_mapping.inspect}")
            next unless workspace_id
            update_or_create_ws_mapping(field_mapping, current_ws_mappings, workspace_id)
          end
        end

        def extract_field_ws_mappings
          field_details.delete(:ws_field_mappings)
        end

        def update_or_create_ws_mapping(field_mapping, current_ws_mappings, workspace_id)
          field_map = current_ws_mappings&.dig(workspace_id)
          return if field_map.present?
          Rails.logger.info("Adding new ws_field_mapping: workspace_id=#{workspace_id}. Final field_details: #{field_details.inspect}")
          field_details[:ws_field_mappings_attributes] ||= []
          field_details[:ws_field_mappings_attributes] << { workspace_id: workspace_id, position: fetch_position(field_mapping[:position]) }
        end

        def fetch_position(pos)
          if from_sync && custom_field&.id.nil?
            set_last_position(pos)
          else
            pos
          end
        end

        def set_last_position(position)
          max_position = Workspace.current.safe_send("#{module_type}_fields").collect(&:position).max
          max_position.blank? ? position : max_position + 1
        end

        def filter_workspaces(ws_mappings)
          workspace_api_names = ws_mappings.pluck(:workspace_api_name)
          Account.current.workspaces_from_cache.select { |ws| workspace_api_names.include?(ws.api_name) }
        end

        def fetch_current_ws_mappings(filtered_workspaces, attr)
          return {} unless custom_field
          workspace_ids = filtered_workspaces.map(&:display_id)
          custom_field&.safe_send(attr)&.where(workspace_id: workspace_ids)&.index_by(&:workspace_id)
        end

        ### workspace choice mapping CRUD starts here ###

        def process_workspace_choice_mappings
          choice_ws_mappings = extract_choice_ws_mappings
          return unless choice_ws_mappings
          filtered_workspaces = filter_workspaces(choice_ws_mappings)
          current_choice_mappings = fetch_current_ws_mappings(filtered_workspaces, :field_choice_ws_mappings)

          choice_ws_mappings.each do |choice_mapping|
            process_choice_mapping(choice_mapping, current_choice_mappings)
          end
        end

        def process_choice_mapping(choice_mapping, current_choice_mappings)
          workspace_id = fetch_workspace_id(choice_mapping.delete(:workspace_api_name))
          return unless workspace_id

          ws_choice_map = current_choice_mappings&.dig(workspace_id)
          enabled_choices = fetch_enabled_choices(choice_mapping)

          update_choice_mapping(ws_choice_map, workspace_id, enabled_choices)
        end

        def update_choice_mapping(ws_choice_map, workspace_id, enabled_choices)
          if ws_choice_map
            diff = (enabled_choices != ws_choice_map.enabled_choices)
            ws_choice_map.update(choice_options: { enabled_choices: enabled_choices }.to_json) if diff
          elsif enabled_choices
            field_details[:field_choice_ws_mappings_attributes] ||= []
            field_details[:field_choice_ws_mappings_attributes] << { workspace_id: workspace_id, choice_options: { enabled_choices: enabled_choices }.to_json }
          end
        end

        def extract_choice_ws_mappings
          field_details.delete(:field_choice_ws_mappings)
        end

        def fetch_enabled_choices(choice_mapping)
          custom_field&.picklist_values&.where(api_name: choice_mapping[:enabled_choices])&.pluck(:display_id)
        end

        ### Default category choices processing ###

        def process_category_choices(choices)
          return unless choices
          picklists = Account.current.category_picklist_values.includes(sub_picklist_values: :item_picklist_values)
          args = { choices: choices, picklists: picklists, parent: Account.current, level: 1, attr: :api_name }
          Itil::SharedPicklistValueService.new(args).process_choices
        end

        def validate_field_type
          raise InstanceManagement::Exceptions::ImportValidationException.new('Validation failed: Field Type is different in target account') if custom_field.field_type != field_details[:field_type] # TODO: Should remove in IM microservice
        end
      end
    end
  end
end
