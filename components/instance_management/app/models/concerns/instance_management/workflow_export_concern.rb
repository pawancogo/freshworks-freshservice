# frozen_string_literal: true
module InstanceManagement
  module WorkflowExportConcern
    extend ActiveSupport::Concern
    include ::InstanceManagement::WorkflowEventExportConcern
    include ::InstanceManagement::WorkflowNodeExportConcern
    include Admin::WorkflowsHelper

    attr_accessor :evaluate_on, :node_context_data, :entity_field, :evaluate_on_loop_context

    GROUP_DEFAULT_VALUE = %w(--  0 agent_group cab_agents cab_data)
    DEFAULT_VALUE = %w(--)
    TICKET_ACTION_TARGET = %w(ticket parent_ticket associated_child_tickets associated_successor_tickets)

    def transform(result_hash, object, options = {})
      self.node_context_data = {}
      transform_subflow_defs(result_hash)
      transform_events(result_hash)
      result_hash
    end

    def transform_events(result_hash)
      events_hash = result_hash[:events]
      return result_hash if events_hash.blank?
      events_hash.each do |event_hash|
        transform_event(event_hash)
        transform_nodes(event_hash)
      end
    end

    def transform_loop_block_node(node_hash)
      dependency_hash[:dependencies] ||= []
      loop_workflow = Workspace.current.workflows.find(node_hash.dig(:loop_block, :id))
      loop_dependencies = ::WorkflowBlueprint.render_as_hash(loop_workflow, { view: :config_dependencies})[:dependencies]
      dependency_hash[:dependencies] << loop_dependencies if loop_dependencies.present?
      node_hash
    end

    def transform_subflow_defs(result_hash)
      subflow_defs_hash = result_hash[:subflow_defs]
      return result_hash if subflow_defs_hash.blank?
      subflow_defs_hash.each do |subflow_def_hash|
        loop_wf_name = result_hash[:name] || result_hash['name']
        split_loop_wf_name = loop_wf_name.to_s.split('-')
        loop_wf_node = split_loop_wf_name[1]&.strip
        populate_loop_input_lookup(subflow_def_hash, loop_wf_node, loop_wf_name)
        populate_subflow_input_lookup(subflow_def_hash)
        transform_nodes(subflow_def_hash)
        transform_loop_data(subflow_def_hash)
        transform_input_data(subflow_def_hash)
        transform_output_data(subflow_def_hash)
      end
      result_hash
    end

    def populate_loop_input_lookup(subflow_def_hash, wf_node, loop_wf_name)
      return subflow_def_hash if subflow_def_hash.blank? || wf_node.blank?
      node_context_data[wf_node.to_i] ||= {}
      loop_data = subflow_def_hash[:loop_data]
      return subflow_def_hash if loop_data.blank?
      set_loop_node_context_data(wf_node, loop_data, loop_wf_name)
      subflow_def_hash
    end

    def set_loop_node_context_data(wf_node, loop_data, loop_wf_name)
      if loop_data[:parent_type].eql?('reader')
        set_reader_loop_context_data(wf_node, loop_wf_name)
      else
        set_standard_loop_context_data(wf_node, loop_data)
      end
    end

    # Currently we are setting this data from redis as the loop block does not have the context data but the subflow def has
    # The loop name is used as the key since it is unique for each loop block and the iteration context cant be modified once created and any change on it will create a new workflow
    def set_reader_loop_context_data(wf_node, loop_wf_name)
      redis_key = "workflow_loop_context:#{loop_wf_name}"
      loop_context = BaseRedis.get_full_hash(redis_key) || {}
      node_context_data[wf_node.to_i] = {
        'loop_evaluate_on_co_type': loop_context['loop_evaluate_on_co_type'].presence,
        'loop_evaluate_on_co_id': loop_context['loop_evaluate_on_co_id'].presence
      }
    end

    # For all other iteratables other than reader, we are setting the context data based on the parent type and name
    def set_standard_loop_context_data(wf_node, loop_data)
      node_context_data[wf_node.to_i] = {
        'name' => "#{loop_data[:parent_type]}",
        'value' => "#{loop_data[:name]}"
      }
    end

    def populate_subflow_input_lookup(subflow_def_hash)
      return subflow_def_hash if subflow_def_hash.blank?
      wf_node = subflow_def_hash[:wf_node]
      return subflow_def_hash if wf_node.blank?
      node_context_data[wf_node.to_i] ||= {}
      input_data = subflow_def_hash[:input_data]
      return subflow_def_hash if input_data.blank?
      input_data.each do |input|
        next if input.blank?
        input_key = input.dig(:key)
        next if input_key.blank?
        fs_object = input.dig(:fs_object)
        node_context_data[wf_node.to_i][input_key] = fs_object
      end
      subflow_def_hash
    end

    def transform_input_data(subflow_def_hash)
      input_data = subflow_def_hash[:input_data]
      return subflow_def_hash if input_data.blank?
      input_data.each do |input|
        transform_object_reference(input.dig(:fs_object), input.dig(:type))
      end
    end

    def transform_output_data(subflow_def_hash)
      output_data = subflow_def_hash[:output_data]
      return subflow_def_hash if output_data.blank?
      output_data.each do |output|
        transform_object_reference(output.dig(:fs_object), output.dig(:type))
        output[:value] = transform_evaluate_on(output.dig(:value), output)
      end
    end

    def transform_loop_data(subflow_def_hash)
      loop_data = subflow_def_hash[:loop_data]
      return subflow_def_hash if loop_data.blank?
      orginal_evaluate_on = evaluate_on
      if loop_data.dig(:parent_type).eql?('sr_lookup_fields')
        transform_service_request_loop_data(loop_data)
      elsif loop_data.dig(:parent_type).present?
        transform_standard_loop_data(loop_data)
      elsif loop_data.dig(:condition).present?
        loop_data[:condition] = transform_condition_node(loop_data[:condition])
      end
      self.evaluate_on = orginal_evaluate_on
      loop_data
    end

    def transform_service_request_loop_data(loop_data)
      item = Account.current.catalog_items.find_by(id: loop_data[:item_id])
      return loop_data if item.blank?
      item_field = sr_field_to_api_name(item.flat_fields, loop_data[:name])
      return loop_data if item_field.blank?
      item_field_api_name = construct_dependency(item_field, loop_data[:name], :CatalogItemFormFieldConfiguration)
      loop_data[:item_id] = construct_dependency(item)
      loop_data[:name] = item_field_api_name
      loop_data[:field_id] = item_field_api_name
      loop_data
    end

    def transform_standard_loop_data(loop_data)
      set_evaluate_on_for_loop_data(loop_data)
      loop_data[:name] = transform_field_name(loop_data[:name], nil, :name)
      transform_reader_nested_rules(loop_data)
    end

    def set_evaluate_on_for_loop_data(loop_data)
      if loop_data[:parent_type].eql?('requested_for_fields') || loop_data[:parent_type].eql?('requester_fields')
        self.evaluate_on = 'requester'
      elsif loop_data[:parent_type].in?(%w(ticket_fields problem_fields change_fields release_fields))
        self.evaluate_on = loop_data[:parent_type].split('_')[0]
      end
    end

    def transform_nodes(events_hash)
      nodes_hash = events_hash[:nodes]
      return events_hash if nodes_hash.blank?
      sort_workflow_nodes_by_priority(nodes_hash)
      nodes_hash.each do |node_hash|
        transform_node(node_hash)
      end
    end

    # need to add changes for config item
    def transform_field_name(field_name, field_type = :not_col_name, fetch_by = nil)
      return field_name if field_name.blank?
      if field_name.is_a?(Array)
        field_name.map! { |val| transform_field_to_api_name(val, field_type, fetch_by) }
      else
        field_name = transform_field_to_api_name(field_name, field_type, fetch_by)
      end
      field_name
    end

    def transform_field_to_api_name(field_name, field_type, custom_fetch_by = nil)
      fetch_by = :name
      fetch_by = evaluate_on.in?(TICKET_ACTION_TARGET) ? :prefered_col_name : :column_name if field_type.in?(Va::WfAutomationDefinition::CUSTOM_FIELD_FOR_COL_NAME)
      fetch_by = custom_fetch_by if custom_fetch_by.present?
      field = fields_list.detect { |field| field.safe_send(fetch_by).eql?(field_name) }
      construct_dependency(field, field_name, field_module_type)
    end

    # value transformation code starts here
    def transform_value(field_value, field_name)
      Rails.logger.info "debug:: #{field_value.inspect}, field_name:: #{field_name}"
      if field_value.is_a?(Array)
        field_value.map! { |val| transform_value_to_api_name(val, field_name, entity_field) }
      elsif field_value.present?
        field_value = transform_value_to_api_name(field_value, field_name, entity_field)
      end
      field_value
    end

    def transform_value_to_api_name(field_value, field_name, entity_field)
      Rails.logger.info "field_value, field_name, entity_field:: #{field_value} #{field_name} #{entity_field}"
      return field_value if field_value.in?(DEFAULT_VALUE)
      case
      when ((field_name == :source || field_name == :sources) && !entity_field)
        transform_source_value(field_value)
      when field_name == :status && !entity_field
        transform_status_value(field_value)
      when field_name == :department_name && !entity_field
        dept = Account.current.departments.find_by(name: field_value)
        construct_dependency(dept, field_value, :DepartmentConfiguration)
      when field_name == :department_id_value && !entity_field
        dept = Account.current.departments.find_by(id: field_value)
        construct_dependency(dept, field_value, :DepartmentConfiguration)
      when field_name == :generate_document && !entity_field
        catalog_item = Account.current.catalog_items.find_by(id: field_value)
        construct_dependency(catalog_item, field_value, :CatalogItemConfiguration)
      when field_name == :workspace_id && !entity_field
        workspace = Account.current.workspaces_from_cache_by_display_ids[field_value.to_i]
        construct_dependency(workspace, field_value, :WorkspaceConfiguration)
      when Va::Constants::WF_LOOKUP_CLASS_MAPPER.key?(field_name) && !entity_field
        transform_lookup_value(field_name, field_value)
      when Va::Constants::WF_LOOKUP_CLASS_MAPPER.value?(field_name) && !entity_field
        lookup_value_by_class(field_name, field_value)
      when Va::Constants::WF_LOOKUP_MAPPER_BY_NAME.key?(field_name) && !entity_field
        lookup_name_by_class(field_name, field_value)
      when InstanceManagement::InternalInstanceConfig::Constants::REMOTE_FIELD_ENTITY_MAP[field_name.to_sym].present?
        construct_remote_dependency_config(field_name, field_value)
      when fields_list.any? { |field| field.api_name.eql?(field_name.to_s) } && entity_field
        transform_field_value(field_value, field_name)
      else
        field_value
      end
    end

    def transform_field_value(field_value, field_name)
      field = fields_list.detect { |field| field.api_name.eql?(field_name.to_s) }
      return field_value unless field && field.field_type.in?(Va::WfAutomationDefinition::CUSTOM_FIELD_FOR_COL_NAME)
      data_source = field_data_source(field)
      return transform_value_to_api_name(field_value, data_source, false) if data_source.present?
      matched_picklist = fetch_picklist(field, field_value, :display_id)
      return construct_dependency(matched_picklist, field_value, field_choice_module_type)
      return field_value
    end

    def fetch_picklist(field, field_value, fetch_type)
      field.picklist_values.detect { |choice| choice[fetch_type].to_s.eql?(field_value.to_s) }
    end

    def transform_lookup_value(field_name, field_value)
      class_name = Va::Constants::WF_LOOKUP_CLASS_MAPPER[field_name].to_s
      lookup_value_by_class(class_name, field_value)
    end

    def lookup_value_by_class(class_name, field_value)
      return field_value if field_value.in?(GROUP_DEFAULT_VALUE) || field_value.blank?
      model_class = ActiveRecord::Base.const_get(class_name.to_s)
      model = model_class.find_by(id: field_value)

      # eg. forgotten user
      model = nil if model.present? && model.respond_to?(:entity_api_name) && model.safe_send(:entity_api_name).blank?

      construct_dependency(model, field_value, model_class.new.safe_send(:configuration_name))
    end

    def lookup_name_by_class(field_name, field_value)
      class_name = Va::Constants::WF_LOOKUP_MAPPER_BY_NAME[field_name].to_s
      model_class = ActiveRecord::Base.const_get(class_name.to_s)
      model = model_class.find_by(id: field_value)
      construct_dependency(model, field_value, model_class.new.safe_send(:configuration_name))
    end

    def field_data_source(field)
      LookupFields::Constants::DATA_SOURCE_CLASSES[field.data_source]&.to_sym
    end

    # overridden
    def field_column_name(field)
      return field.name if customizable_default_field(field.name)
      field.is_a?(Helpdesk::TicketField) ? field.prefered_col_name : field.column_name
    end

    def customizable_default_field(field_name)
      return false if user_fields?
      return false unless module_name == :ticket || module_name == :change
      field = fields_list.detect { |field| field.is_default_field? && field.name.eql?(field_name) }
      return false unless field && %w(default_urgency default_impact default_priority default_risk).include?(field.field_type)
      field.respond_to?(:im_required) && field.im_required
    end

    # overridden
    def transform_source_value(field_value)
      source_value = Account.current.ticket_sources_from_cache.detect { |source| source.choice_id.to_s.eql?(field_value.to_s) }
      construct_dependency(source_value) || field_value
    end

    # overridden
    def transform_status_value(field_value)
      status_value = Account.current.ticket_statuses.detect { |status| status.status_id.to_s.eql?(field_value.to_s) }
      construct_dependency(status_value) || field_value
    end

    # overridden
    def fields_list
      user_fields? ? Account.current.contact_form.contact_fields_from_cache : evaluate_on_loop_context.present? ? loop_fields_list : module_fields_list
    end

    def field_module_type
      fields_list.first.safe_send(:configuration_name)
    end

    def user_fields?
      evaluate_on.present? && (evaluate_on.eql?('requested_for') || evaluate_on.eql?('requester'))
    end
  end
end
