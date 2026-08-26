# frozen_string_literal: true
module InstanceManagement
  module Modules
    module Utils
      class TicketFieldImporter
        attr_reader :field_details, :custom_field, :status, :from_sync, :tf_ids_for_section_removal
        include InstanceManagement::Modules::Helpers::FieldsHelper

        def initialize(model_hash, instance_configuration, custom_field = nil)
          @field_details = model_hash
          @status = nil
          @custom_field = custom_field
          @instance_configuration = instance_configuration
          @from_sync = model_hash.delete(:from_sync)
          @workspace_config_migration = model_hash.delete(:workspace_config_migration)
          @partially_completed = false
          @tf_ids_for_section_removal = []
        end

        def create_ticket_field
          section_params, shared_category_choices = extract_params
          status = fetch_config_item_status
          process_field_configuration
          status ||= :partially_completed if @partially_completed

          ticket_field = create_ticket_field_instance
          return :system_failed, ticket_field unless ticket_field

          process_ticket_sections(ticket_field, section_params)
          process_category_choices(shared_category_choices) if ticket_field.category_field?
          status ||= :completed
          return status, ticket_field
        end

        private

        def module_type
          :ticket
        end

        def extract_params
          [field_details.delete(:sections), field_details.delete(:shared_category_choices)]
        end

        def set_workspace_id
          field_details[:workspace_id] = fetch_workspace_id(field_details.delete(:workspace_api_name))
        end

        def fetch_config_item_status
          :partially_completed if field_details[:field_type] == 'default_ticket_type' && field_details.delete(:field_choice_ws_mappings)
        end

        def create_ticket_field_instance
          Helpdesk::TicketFieldService.new({field_details: field_details}).create_field
        end

        def build_dependent_field(custom_field, nested_data)
          Helpdesk::TicketFieldService.new({field_details: nested_data, parent_field: custom_field, operation: :update}).create_dependent_field
        end

        ### choices processing starts ###

        def process_choices
          assoc = custom_field.status_field? ? ['Helpdesk::TicketStatus', :ticket_statuses_attributes] : ['Helpdesk::PicklistValue', :picklist_values_attributes]
          picklist_data = field_details.delete(assoc[1])
          process_picklist_data(field_details, assoc, picklist_data)
        end

        def picklist_attributes(picklist_value, pk_data)
          if picklist_value.is_a?(Helpdesk::TicketStatus)
            picklist_value.deleted? ? pk_data.slice(:name, :stop_sla_timer, :customer_display_name, :deleted) : pk_data.slice(:name, :stop_sla_timer, :customer_display_name)
          else
            pk_data.slice(:value)
          end
        end

        def process_source_choices
          source_choices = extract_source_choices
          return unless source_choices

          current_sr_choices = fetch_current_source_choices(source_choices)

          choice_data = []

          source_choices.each do |s_choice|
            process_source_choice(s_choice, current_sr_choices, choice_data)
          end

          custom_field.choices = choice_data if choice_data.present?
        end

        def extract_source_choices
          field_details.delete(:choices)
        end

        def fetch_current_source_choices(source_choices)
          Helpdesk::TicketSource.where(api_name: source_choices.pluck(:api_name), field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source]).index_by(&:api_name)
        end

        def process_source_choice(s_choice, current_sr_choices, choice_data)
          source_choice = current_sr_choices&.dig(s_choice[:api_name])
          if source_choice
            s_choice[:value] = s_choice.delete(:name)
            s_choice.delete(:position)
            source_choice.update(s_choice)
          else
            s_choice[:position] = (Helpdesk::TicketSource.where(field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source]).pluck(:position).max || 0) + 1
            choice_data << s_choice
          end
        end

        ### SECTION FIELD OPERATION STARTS HERE ###

        def process_ticket_sections(parent_field, sections)
          if sections.blank?
            clear_sections(parent_field, nil, true)
            detach_fields_from_section
          end

          return unless sections

          current_sections = fetch_current_sections(parent_field, sections)
          remove_unused_sections(parent_field, sections)
          process_sections(parent_field, sections, current_sections)
          detach_fields_from_section
        end

        def remove_unused_sections(parent_field, sections)
          sections_to_remove = parent_field.sections.map(&:api_name) - sections.map { |c| c[:api_name] }
          clear_sections(parent_field, sections_to_remove)
        end

        def process_sections(parent_field, sections, current_sections)
          sections.each do |sec_data|
            section = current_sections.dig(sec_data[:api_name])
            section_params, base_field_ids = {}, []
            current_picklists = current_picklist_mappings(parent_field, sec_data)
            section_params[:picklist_ids] = fetch_picklist_ids(sec_data, current_picklists)
            sec_data[:label] = update_duplicate_label(sec_data[:label])

            if section
              raise InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('instance_management.config_validations.ticket_field.section_label_validation')) if Account.current.sections.where.not(id: section.id).exists?(label: sec_data[:label])
              section.update(label: sec_data.delete(:label))
              base_field_ids = section.section_fields.map(&:base_field_id)
            else
              raise InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('instance_management.config_validations.ticket_field.section_label_validation')) if Account.current.sections.exists?(label: sec_data[:label])
              section = build_new_section(parent_field, sec_data)
            end
            section_params[:section_fields] = process_section_fields(section, sec_data[:section_fields], base_field_ids) if sec_data[:section_fields]
            build_ticket_section(section, section_params, parent_field)
          end
        end

        def update_duplicate_label(label)
          return label unless @workspace_config_migration
          sections = Account.current.sections.where('label LIKE ?', "#{label}%")
          existing_labels = sections.map(&:label).select { |key| key.start_with?("#{label}") }
          existing_labels.present? ? "#{label} - #{Workspace.current.name}" : label
        end

        def build_new_section(parent_field, sec_data)
          Account.current.sections.build(
            field_id: parent_field.id,
            label: sec_data.delete(:label),
            field_type: sec_data.delete(:field_type),
            api_name: sec_data.delete(:api_name)
          )
        end

        def fetch_picklist_ids(sec_data, current_picklists)
          sec_data[:section_picklist_mappings].map { |sec_pk| current_picklists.dig(sec_pk[:picklist_api_name])&.id }
        end

        def fetch_current_sections(parent_field, sections)
          parent_field.sections.where(api_name: sections.pluck(:api_name)).index_by(&:api_name)
        end

        def current_picklist_mappings(parent_field, sec_data)
          parent_field.picklist_values.where(api_name: sec_data[:section_picklist_mappings]&.pluck(:picklist_api_name)).index_by(&:api_name)
        end

        def build_ticket_section(section, section_params, parent_field)
          Helpdesk::TicketFieldService.new({field_details: section_params, section: section, parent_field: parent_field}).build_ticket_section
        end

        def process_section_fields(section, sec_fields, base_field_ids)
          sec_field_params = []
          current_base_fields = fetch_current_base_fields(sec_fields)
          current_sec_fields = fetch_current_section_fields(section, base_field_ids)
          section_fields_to_remove = base_field_ids - current_base_fields.values.collect(&:id)
          clear_section_fields(section, section_fields_to_remove) if section

          sec_fields.each do |sf_data|
            field_data = sf_data.dig(:base_field)
            base_field = current_base_fields.dig([field_data[:workspace_api_name], field_data[:api_name]])
            _status, base_field = upsert_section_field(sf_data, base_field)

            return unless base_field

            if base_field_ids.include?(base_field&.id)
              update_associated_field(current_sec_fields, base_field, sf_data)
            else
              sec_field_params << prepare_sec_field_params(sf_data, base_field) if base_field
            end
          end

          sec_field_params
        end

        def fetch_current_base_fields(sec_fields)
          base_fields = sec_fields.pluck(:base_field)
          workspace_ids = base_fields&.pluck(:workspace_api_name).uniq.map { |api_name| fetch_workspace_id(api_name) }.compact.presence || Workspace.current.display_id
          Helpdesk::TicketField.where(workspace_id: workspace_ids, api_name: base_fields.pluck(:api_name), deleted: false).index_by { |tf| [tf.workspace.api_name, tf.api_name] }
        end

        def fetch_current_section_fields(section, base_field_ids)
          section.section_fields.where(base_field_id: base_field_ids).index_by(&:base_field_id)
        end

        def update_associated_field(current_sec_fields, base_field, sf_data)
          assoc_field = current_sec_fields.dig(base_field.id)
          assoc_field.update(position: sf_data[:position])
        end

        def prepare_sec_field_params(sf_data, base_field)
          sf_data.merge!(
            base_field_id: base_field.id,
            base_field_type: base_field.class.name
          )
        end

        def upsert_section_field(sf_data, base_field)
          sf_data.dig(:base_field, :field_options)&.deep_stringify_keys!
          import_helper = InstanceManagement::Modules::Utils::TicketFieldImporter.new(sf_data.delete(:base_field), @instance_configuration, base_field)
          execute_in_workspace(import_helper.field_details[:workspace_api_name]) do
            base_field ||= @instance_configuration.find_config_by_api_name(sf_data.dig(:base_field, :api_name)) if from_sync
            if base_field
              import_helper.update_field
            else
              import_helper.create_ticket_field
            end
          end
        end

        def clear_sections(parent_field, section_data, all = false)
          sections = all ? parent_field.sections : parent_field.sections.where(api_name: section_data)
          sections.each do |sec|
            tf_ids_for_section_removal << sec.section_fields.collect(&:base_field_id)
            sec.destroy
          end
        end

        def clear_section_fields(section, sec_field_ids)
          return if sec_field_ids.blank?
          sec_fields_to_remove = section.section_fields.where(base_field_id: sec_field_ids)
          tf_ids_for_section_removal << sec_field_ids
          sec_fields_to_remove.destroy_all
        end

        def detach_fields_from_section
          tf_ids_for_section_removal.flatten!
          matching_base_field_ids = Helpdesk::SectionField.where(account_id: Account.current.id, base_field_id: tf_ids_for_section_removal).pluck(:base_field_id)
          filtered_tf_ids_for_section_removal = tf_ids_for_section_removal - matching_base_field_ids

          Helpdesk::TicketField.where(id: filtered_tf_ids_for_section_removal).each do |field|
            field.field_options.delete('section') # to move the field outside of the section
            field.save
          end
          Helpdesk::TicketField.new.clear_cache
        end
        ### SECTION FIELD OPERATION ENDS HERE ###
      end
    end
  end
end
