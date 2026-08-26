# frozen_string_literal: true
module AuditLog
  module Transformers
    class ServiceCatalog < AuditLog::Transformers::ModuleTransformer
      include TransformerConstants

      CREATE_PROPERTIES_HASH = %w[category quantity delivery_time cost description short_description cost_visibility quantity_visibility delivery_time_visibility attachment_visibility].freeze
      VISIBILITY_HASH = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN.invert
      ATTRIBUTE_NAME_MAPPING = {
        'category' => 'Service Category',
        'display_id' => 'Display ID',
        'category_id' => 'Category ID',
        'product_id' => 'Product ID',
        'quantity' => 'Quantity',
        'delivery_time' => 'Delivery Time',
        'cost' => 'Cost',
        'description' => 'Description',
        'short_description' => 'Short Description',
        'cost_visibility' => 'Cost Visibility',
        'quantity_visibility' => 'Quantity Visibility',
        'delivery_time_visibility' => 'Delivery Time Visibility',
        'attachment_visibility' => 'Attachment Visibility',
        'field_type' => 'Field Type',
        'name' => 'Name',
        'create_child' => 'Create Child',
        'parent_names' => 'parent category'
      }

      FIELD_TYPE_MAPPING = {
        'custom_static_rich_text' => 'Rich Text',
        'custom_paragraph' => 'Paragraph',
        'custom_text' => 'Text',
        'custom_dropdown' => 'Dropdown',
        'custom_checkbox' => 'Checkbox',
        'custom_radio' => 'Radio',
        'custom_date' => 'Date',
        'custom_number' => 'Number',
        'custom_url' => 'Url',
        'custom_decimal' => 'Decimal',
        'nested_field' => 'Dependent Field',
        'custom_multi_select_dropdown' => 'Multiselect dropdown'
      }

      def initialize(entry, options = {})
        super
        @payload_type = @entry.dig(:content, :type)
        @action = 'destroy' if @properties[:deleted] == true && @payload_type == TransformerConstants::PAYLOAD_TYPE_CATALOG_ITEM
      end

      def humanize_create(humanized_changes)
        add_creation_change(humanized_changes)
        process_properties(humanized_changes)
        process_configs_for_create(humanized_changes, @entry[:content][:changes][:configs][1]) if @entry[:content][:changes][:configs]
      end

      def humanize_update(humanized_changes, changes)
        process_changes(humanized_changes, changes || {})
        humanized_changes.unshift( Array.wrap(t('updation', { module_name: @module_name, name: @name })) ) if humanized_changes.present?
      end

      private

      def add_creation_change(humanized_changes)
        humanized_changes << Array.wrap(t('creation', { module_name: @module_name, name: @name }))
      end

      def process_properties(humanized_changes)
        CREATE_PROPERTIES_HASH.each do |attribute_name|
          if attribute_name == 'category'
            attribute_val = @properties.dig(:category, :name)
          else
            attribute_val = @properties[attribute_name.to_sym]
          end
          next if attribute_val.nil?
          attribute_name = ATTRIBUTE_NAME_MAPPING[attribute_name] || attribute_name
          if attribute_name == ATTRIBUTE_NAME_MAPPING['description'] || attribute_name == ATTRIBUTE_NAME_MAPPING['short_description']
            humanized_changes << Array.wrap(t('set_attribute', {attribute_name: attribute_name, attribute_val: ''}))
          else
            humanized_changes << Array.wrap(t('set_attribute', {attribute_name: attribute_name, attribute_val: attribute_val}))
          end
        end
        handle_visibility_for_create(humanized_changes)
        handle_doc_template_for_create(humanized_changes)
        parent_category_name = @entry.dig(:content, :changes, :parent_names)
        handle_parent_category_for_create(humanized_changes, parent_category_name) if ::Account.current.itsm_category_hierarchy? && parent_category_name.present?
        custom_field_changes = @entry.dig(:content, :changes, :custom_fields)
        process_custom_fields(humanized_changes, custom_field_changes) if custom_field_changes
      end

      def handle_parent_category_for_create(humanized_changes, parent_category_name)
        humanized_changes << Array.wrap(t('set_attribute', {attribute_name: I18n.t("catalog.category.parent"), attribute_val: parent_category_name.last}))
      end

      def handle_doc_template_for_create(humanized_changes)
        item_type = @properties[:item_type]
        template_id = @entry[:content][:changes][:template_id]
        return unless item_type == Catalog::ItemConstants::ITEM_TYPE[:document] && template_id.present?
        doc_template_name = ::Account.current.document_templates.find_by(id: template_id.last).name
        humanized_changes << Array.wrap(I18n.t('portal.catalog_item.set_fulfillment_opt'))
        humanized_changes << Array.wrap(I18n.t('js_translations.document_template.set_document_template',  val: doc_template_name ))
      end

      def handle_visibility_for_create(humanized_changes)
        visibility = @properties[:visibility]
        agent_group_visibility = @properties[:agent_group_visibility]
        group_visibility = @properties[:group_visibility]

        attribute_key = 'visibility_' + VISIBILITY_HASH[visibility].to_s
        status_attribute_val = I18n.t("catalog.category.#{attribute_key}")
        humanized_changes << Array.wrap(t('set_attribute', {attribute_name: I18n.t("catalog.category.visibility"), attribute_val: status_attribute_val}))
        return unless @payload_type == TransformerConstants::PAYLOAD_TYPE_CATALOG_ITEM
        unless agent_group_visibility.nil?
          agent_group_attribute_val = I18n.t("catalog.category.item.agent.#{Catalog::ItemConstants.agent_visibility_by_key_options[agent_group_visibility]}")
          humanized_changes << Array.wrap(t('set_attribute', {attribute_name: I18n.t("catalog.category.item.visibility.agent"), attribute_val: agent_group_attribute_val}))
        end

        requester_group_attribute_val = I18n.t("catalog.category.item.requester.#{Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY_BY_KEY[group_visibility]}")
        attribute_name = ::Account.current.msp_enabled? ? I18n.t("catalog.category.item.visibility.requester_msp") : I18n.t("catalog.category.item.visibility.requester")
        humanized_changes << Array.wrap(t('set_attribute', {attribute_name: attribute_name, attribute_val: requester_group_attribute_val}))
      end

      def process_changes(humanized_changes, changes)
        changes.map do |attribute, state_change|
          attribute = attribute.to_s
          if attribute == 'configs'
            process_configs_for_update(humanized_changes, state_change)
            next
          end
          if attribute == 'custom_fields'
            process_custom_fields(humanized_changes, state_change)
            next
          end
          if attribute == 'category_id'
            process_category_change(humanized_changes, state_change)
            next
          end
          if attribute == 'template_id'
            process_doc_template_change(humanized_changes, state_change)
            next
          end
          if attribute == 'item_type'
            process_item_type_change(humanized_changes, state_change)
            next
          end
          next unless should_process?(attribute, state_change)
          if %w[visibility agent_group_visibility group_visibility].include?(attribute)
            handle_visibility_change(humanized_changes, attribute, state_change)
            next
          end
          process_attribute_change(humanized_changes, attribute, state_change)
        end
      end

      def process_parent_names_change(humanized_changes, attribute_name, prev_parent_name, new_parent_name)
        message =
          if prev_parent_name == NONE && new_parent_name != NONE
            I18n.t("catalog.category.root_to_sub_category")
          elsif prev_parent_name != NONE && new_parent_name == NONE
            I18n.t("catalog.category.sub_to_root_category")
          else
            t("update", field: attribute_name, previous_val: prev_parent_name, new_val: new_parent_name)
          end

        humanized_changes << Array.wrap(message)
      end

      def process_category_change(humanized_changes, state_change)
        previous_category_name = get_category_name(state_change[0])
        new_category_name = get_category_name(state_change[1])
        humanized_changes << Array.wrap(t('update', { field: 'Category', previous_val: previous_category_name, new_val: new_category_name }))
      end

      def process_item_type_change(humanized_changes, state_change)
        return unless state_change[1] == Catalog::ItemConstants::ITEM_TYPE[:document]
        humanized_changes << Array.wrap(I18n.t('portal.catalog_item.set_fulfillment_opt'))
      end

      def process_doc_template_change(humanized_changes, state_change)
        older_doc_template_name = get_doc_template_name(state_change[0])
        newer_doc_template_name = get_doc_template_name(state_change[1])
        humanized_changes << Array.wrap(I18n.t('js_translations.document_template.changed_document_template',  previous_val: older_doc_template_name, new_val: newer_doc_template_name ))
      end

      def handle_visibility_change(humanized_changes, attribute, state_change)
        handle_status_visibility(humanized_changes, state_change) if attribute == 'visibility'
        handle_agent_group_visibility(humanized_changes, state_change) if attribute == 'agent_group_visibility' && @payload_type == TransformerConstants::PAYLOAD_TYPE_CATALOG_ITEM
        handle_group_visibility(humanized_changes, state_change) if attribute == 'group_visibility' && @payload_type == TransformerConstants::PAYLOAD_TYPE_CATALOG_ITEM
      end

      def handle_status_visibility(humanized_changes, state_change)
        old_key = 'visibility_' + VISIBILITY_HASH[state_change[0]].to_s
        new_key = 'visibility_' + VISIBILITY_HASH[state_change[1]].to_s
        old_val = I18n.t("catalog.category.#{old_key}")
        new_val = I18n.t("catalog.category.#{new_key}")
        humanized_changes << Array.wrap(t('update', { field: I18n.t("catalog.category.visibility"), previous_val: old_val, new_val: new_val }))
      end

      def handle_agent_group_visibility(humanized_changes, state_change)
        old_val = I18n.t("catalog.category.item.agent.#{Catalog::ItemConstants.agent_visibility_by_key_options[state_change[0]]}")
        new_val = I18n.t("catalog.category.item.agent.#{Catalog::ItemConstants.agent_visibility_by_key_options[state_change[1]]}")
        humanized_changes << Array.wrap(t('update', { field: I18n.t("catalog.category.item.visibility.agent"), previous_val: old_val, new_val: new_val }))
      end

      def handle_group_visibility(humanized_changes, state_change)
        old_val = I18n.t("catalog.category.item.requester.#{Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY_BY_KEY[state_change[0]]}")
        new_val = I18n.t("catalog.category.item.requester.#{Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY_BY_KEY[state_change[1]]}")
        attribute_name = ::Account.current.msp_enabled? ? I18n.t("catalog.category.item.visibility.requester_msp") : I18n.t("catalog.category.item.visibility.requester")
        humanized_changes << Array.wrap(t('update', { field: attribute_name, previous_val: old_val, new_val: new_val }))
      end

      def process_attribute_change(humanized_changes, attribute, state_change)
        previous_val = (state_change[0] == nil) ? NONE : state_change[0]
        new_val = (state_change[1] == nil) ? NONE : state_change[1]
        attribute_name = ATTRIBUTE_NAME_MAPPING[attribute] || attribute
        if attribute == 'description' || attribute == 'short_description'
          humanized_changes << Array.wrap(t('update_large_fields', { field: attribute_name }))
        elsif ::Account.current.itsm_category_hierarchy? && attribute == 'parent_names'
          process_parent_names_change(humanized_changes, attribute_name, previous_val, new_val)
        else
          humanized_changes << Array.wrap(t('update', { field: attribute_name, previous_val: previous_val,
                                                        new_val: new_val }))
        end
      end

      def process_configs_for_create(humanized_changes, state_change)
        new_configs = JSON.parse(state_change)
        subject = new_configs.fetch('subject', nil)
        attachment_mandatory = new_configs.fetch('attachment_mandatory', nil)
        requested_for_conditions = new_configs.dig('requested_for', 'conditions')
        humanized_changes << Array.wrap( t('set_attribute', {attribute_name: 'Subject', attribute_val: subject}) ) unless subject.nil?
        humanized_changes << Array.wrap( t('set_attribute', {attribute_name: 'Attachment Mandatory', attribute_val: attachment_mandatory}) ) unless attachment_mandatory.nil?
        display_str = parse_conditions(requested_for_conditions)
        humanized_changes << Array.wrap( t('set_attribute', {attribute_name: 'Requested For Conditions', attribute_val: display_str}) ) if display_str.present?
      end

      def process_configs_for_update(humanized_changes, state_change)
        return if state_change[0] == nil && state_change[1] == nil
        state_change[0] = '{}' if state_change[0].nil?
        state_change[1] = '{}' if state_change[1].nil?
        old_configs = JSON.parse(state_change[0])
        new_configs = JSON.parse(state_change[1])
        process_subject_change(humanized_changes, old_configs, new_configs)
        process_attachment_mandatory_change(humanized_changes, old_configs, new_configs)
        process_conditions_change(humanized_changes, old_configs, new_configs)
        process_doc_field_mapping_change(humanized_changes, old_configs, new_configs)
        process_auto_doc_gen_change(humanized_changes, old_configs, new_configs)
      end

      def process_custom_fields(humanized_changes, state_change)
        # state_change = {:created=>[{:name=>"cf_test3_99887766563", :type=>1001, :label=>["test3"]}, {:name=>"cf_test4_99887766563", :type=>1008, :label=>["test4"]}], :deleted=>[], :updated=>[{:name=>"cf_test_99887766563", :type=>1001, :label=>["test update"]}, {:name=>"cf_test2_99887766563", :type=>1008, :label=>["test2"]}]}
        create_arr = state_change[:created]
        update_arr = state_change[:updated]
        delete_arr = state_change[:deleted]
        create_arr.each do |field|
          field_label = field[:label].first
          humanized_changes << Array.wrap(t('custom_field_create', {name: field_label}))
        end
        update_arr.each do |field|
          field_label = field[:label].first
          humanized_changes << Array.wrap(t('custom_field_update', {name: field_label}))
          archived_value = field[:archived] || field['archived']
          if archived_value.present?
            archival_operation = (archived_value == 'true' || archived_value == true) ? 'custom_field_archive' : 'custom_field_unarchive'
            humanized_changes << Array.wrap(t(archival_operation, {name: field_label}))
          end
        end
        delete_arr.each do |field|
          field_label = field[:label].first
          humanized_changes << Array.wrap(t('custom_field_delete', {name: field_label}))
        end
      end

      def process_subject_change(humanized_changes, old_configs, new_configs)
        old_subject = old_configs.fetch('subject', NONE)
        new_subject = new_configs.fetch('subject', NONE)
        old_subject = NONE if old_subject.empty?
        new_subject = NONE if new_subject.empty?
        return unless old_subject != new_subject
        humanized_changes << Array.wrap( t('update', {field: 'Subject', previous_val: old_subject,
                                                      new_val: new_subject }))
      end

      def process_attachment_mandatory_change(humanized_changes, old_configs, new_configs)
        new_attachment_mandatory = new_configs.fetch('attachment_mandatory', NONE)
        old_attachment_mandatory = old_configs.fetch('attachment_mandatory', NONE)
        return unless old_attachment_mandatory != new_attachment_mandatory
        humanized_changes << Array.wrap( t('update', {field: 'Attachment Mandatory', previous_val: old_attachment_mandatory,
                                                      new_val: new_attachment_mandatory }))
      end

      def process_conditions_change(humanized_changes, old_configs, new_configs)
        old_conditions = old_configs.dig('requested_for', 'conditions')
        new_conditions = new_configs.dig('requested_for', 'conditions')
        return unless old_conditions != new_conditions
        old_conditions_ui = parse_conditions(old_conditions)
        old_conditions_ui = old_conditions_ui.nil? ? NONE : old_conditions_ui
        new_conditions_ui = parse_conditions(new_conditions)
        new_conditions_ui = new_conditions_ui.nil? ? NONE : new_conditions_ui
        humanized_changes << Array.wrap( t('update', {field: 'Requested For Conditions', previous_val: old_conditions_ui,
                                                      new_val: new_conditions_ui }))
      end

      def process_doc_field_mapping_change(humanized_changes, old_configs, new_configs)
        if ::Account.current.esm_doc_list_view?
          process_template_field_mappings_changes(humanized_changes, old_configs, new_configs)
        else
          process_placeholder_mappings_changes(humanized_changes, old_configs, new_configs)
        end
      end

      # rubocop:disable Metrics/CyclomaticComplexity,  Metrics/PerceivedComplexity, Cop/CopDisableFinder
      def process_template_field_mappings_changes(humanized_changes, old_configs, new_configs)
        old_mappings = old_configs.fetch('template_field_mappings', {})
        new_mappings = new_configs.fetch('template_field_mappings', {})

        return if old_mappings.empty? && new_mappings.empty?

        # Compare each field mapping
        all_field_names = (old_mappings.keys | new_mappings.keys)

        all_field_names.each do |field_name|
          old_field_config = old_mappings[field_name]
          new_field_config = new_mappings[field_name]

          # Skip if field doesn't exist in either old or new
          next if old_field_config.nil? && new_field_config.nil?

          # Get the field label (prefer from new, fallback to old)
          field_label = new_field_config&.dig('label') || old_field_config&.dig('label')

          # Get values
          old_value = old_field_config&.dig('value')
          new_value = new_field_config&.dig('value')

          # Only add message if value changed
          humanized_changes << Array.wrap(I18n.t('js_translations.document_template.modified_doc_placeholder_mapping', placeholder: field_label, previous_val: old_value || NONE, new_val: new_value || NONE)) if old_value != new_value
        end
      end
      # rubocop:enable Metrics/CyclomaticComplexity,  Metrics/PerceivedComplexity, Cop/CopDisableFinder

      # todo: remove this method after esm_doc_list_view flag is removed
      def process_placeholder_mappings_changes(humanized_changes, old_configs, new_configs)
        old_doc_field_mapping = old_configs.fetch('placeholder_mappings', NONE)
        new_doc_field_mapping = new_configs.fetch('placeholder_mappings', NONE)
        # todo: check audit log UI for impact on new values
        old_doc_field_mapping = NONE if old_doc_field_mapping.empty?
        new_doc_field_mapping = NONE if new_doc_field_mapping.empty?
        return unless old_doc_field_mapping != new_doc_field_mapping
        humanized_changes << Array.wrap( I18n.t('js_translations.document_template.mapped_doc_placeholder',  previous_val: old_doc_field_mapping, new_val: new_doc_field_mapping ))
      end

      def process_auto_doc_gen_change(humanized_changes, old_configs, new_configs)
        old_auto_doc_gen_value = old_configs.fetch('auto_gen_document', NONE)
        new_auto_doc_gen_value = new_configs.fetch('auto_gen_document', NONE)
        old_auto_doc_gen_value = NONE if old_auto_doc_gen_value == NONE
        new_auto_doc_gen_value = NONE if new_auto_doc_gen_value == NONE
        return unless old_auto_doc_gen_value != new_auto_doc_gen_value
        if new_auto_doc_gen_value
          humanized_changes << Array.wrap(I18n.t('js_translations.document_template.enable_auto_gen_doc_msg'))
        else
          humanized_changes << Array.wrap(I18n.t('js_translations.document_template.disable_auto_gen_doc_mag'))
        end
      end

      def parse_conditions(conditions)
        return if conditions.nil?
        conditions_list = JSON.parse(conditions)
        return if conditions_list.empty?
        display_list = []
        conditions_list.each do |condition|
          name = condition['name']
          if name == 'department_id'
            department_name = condition['display_name']
            display_list << "Department: #{department_name}"
          elsif name == 'location_id'
            location_id = condition['value']
            begin
              location = ::Account.current.cmdb_locations.find(location_id)
              display_list << "Location: #{location.name}"
            rescue => e
              Rails.logger.info "Location with id #{location_id} not found. error: #{e.message}"
            end
          end
        end
        display_list.join(', ')
      end
    end
  end
end
