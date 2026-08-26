# frozen_string_literal: true
module IntelligentAssignment
  class TicketPolicyTransformer < InstanceManagementTransformer
    include ::SandboxSdk::Util

    attr_reader :policy, :options
    attr_accessor :evaluate_on, :workspace

    DEFAULT_FIELD_MAPPER = {
      group_id: :Group,
      department_id: :"Itil::Department",
      department_ids: :"Itil::Department",
      source: :"Helpdesk::TicketSource",
      requester_id: :User,
      responder_id: :User,
      location_id: :"Cmdb::Location",
      requester_group_ids: :"Itil::RequesterGroup",
      workspace_id: :Workspace
    }.freeze

    LOOKUP_FIELD_MAPPER = {
      group_id: :Group,
      department_id: :"Itil::Department",
      source: :"Helpdesk::TicketSource",
      agents: :User,
      all_users: :User,
      departments: :"Itil::Department",
      locations: :"Cmdb::Location",
      assets: :"Cmdb::ConfigItem",
      vendors: :"Itil::Vendor",
      requesters: :User
    }.freeze

    def initialize(policy:, options: {})
      @policy = policy
      @options = options
      @evaluate_on = nil
      @workspace = policy.workspace
    end

    # ---- Entry Point ----
    def transform(result_hash)
      transform_conditions(result_hash)
    end

    # ---- Condition Transformation ----
    def transform_conditions(result_hash)
      conditions = result_hash.dig(:data, :conditions)
      return result_hash if conditions.blank?

      transform_condition_data(conditions)
      result_hash
    end

    def transform_condition_data(condition_data)
      condition_data.each_value do |conditions|
        conditions.each { |condition| transform_condition(condition) }
      end
    end

    def transform_condition(condition)
      self.evaluate_on = condition[:evaluate_on]
      transform_field_value(condition)
      transform_field_name(condition)
    end

    # ---- Field Transformation ----
    def transform_field_name(condition)
      if (field = find_field_for_name(condition))
        condition[:name] = mark_field(field)
      end
      condition
    end

    def transform_field_value(condition)
      return condition if condition[:value].blank? || condition[:name].blank?

      condition[:value] = transform_value(condition[:name].to_sym, condition[:value], condition)
      condition
    end

    def transform_value(field_name, field_value, condition)
      return field_value if field_value.blank?

      if field_value.is_a?(Array)
        field_value.map { |val| transform_value_to_markers(field_name, val, condition) }
      else
        transform_value_to_markers(field_name, field_value, condition)
      end
    end

    def transform_value_to_markers(field_name, field_value, condition)
      case field_name
      when :source                    then transform_source_value(field_value)
      when :status                    then transform_status_value(field_value)
      when :requested_parent_catalog_item,
           :requested_parent_catalog_category
        transform_service_item_or_catalog_value(field_name, field_value)
      when *DEFAULT_FIELD_MAPPER.keys then transform_default_field_value(field_name, field_value)
      else                                transform_custom_field_value(field_name, field_value, condition)
      end
    end

    # ---- Specific Value Transformers ----
    def transform_source_value(field_value)
      mark_source(workspace.ticket_sources_from_cache.detect { |s| s.choice_id == field_value.to_i })
    end

    def transform_status_value(field_value)
      mark_status(Account.current.ticket_statuses.detect { |s| s.status_id == field_value.to_i })
    end

    def transform_service_item_or_catalog_value(field_name, field_value)
      case field_name
      when :requested_parent_catalog_item
        mark_catalog_item(workspace.catalog_items&.find { |c| c.id == field_value.to_i })
      when :requested_parent_catalog_category
        mark_catalog_cat(workspace.catalog_categories&.find { |c| c.id == field_value.to_i })
      end
    end

    def transform_default_field_value(field_name, field_value)
      model_class = ActiveRecord::Base.const_get(DEFAULT_FIELD_MAPPER[field_name].to_s)
      model = model_class.find_by(id: field_value)
      mark_lookup(model, model_class)
    end

    def transform_custom_field_value(field_name, field_value, condition)
      case condition[:field_type]
      when 'custom_multi_select_dropdown' then transform_multi_select_value(condition, field_value)
      when 'custom_dropdown'              then field_value # dropdown persists raw value
      when 'custom_multi_lookup', 'custom_lookup'
        transform_lookup_fields(field_value, condition)
      else
        field_value
      end
    end

    def transform_multi_select_value(condition, field_value)
      field = fields_list.detect { |f| field_column_name(f) == condition[:name] }
      fetch_picklist(field, field_value, :display_id)
    end

    def transform_lookup_fields(field_value, condition)
      condition['data_source'].to_s.start_with?('bo') ? transform_custom_lookup_value(condition, field_value) : transform_default_lookup_value(condition, field_value)    end

    def transform_default_lookup_value(condition, field_value)
      model_class = ActiveRecord::Base.const_get(LOOKUP_FIELD_MAPPER[condition['data_source'].to_sym].to_s)
      model = model_class.find_by(id: field_value.to_i)
      mark_lookup(model, model_class)
    end

    def transform_custom_lookup_value(condition, field_value)
      condition[:data_source] = transform_data_source(condition)
      field_value
    end

    def transform_data_source(condition)
      bo_id = condition[:data_source][3..].to_i
      if (bo = Account.current.business_objects.find_by(id: bo_id))
        mark_business_object(bo)
      end
    end

    def fetch_picklist(field, field_value, fetch_type)
      choice = field&.picklist_values&.detect { |c| c.safe_send(fetch_type).to_s == field_value.to_s }
      mark_choice(choice)
    end

    # ---- Helpers ----

    def find_field_for_name(condition)
      if condition[:field_type].in?(%w[custom_multi_select_dropdown custom_multi_lookup custom_lookup])
        fields_list.detect { |f| field_column_name(f) == condition[:name] }
      else
        fields_list.detect { |f| f.name == condition[:name] }
      end
    end

    def fields_list
      user_fields? ? Account.current.contact_form.contact_fields_from_cache
                   : workspace.all_ticket_fields_from_cache
    end

    def user_fields?
      evaluate_on == 'requester'
    end

    def field_module_type(field_type = :ticket)
      (field_type.to_sym == :requester) ? :UserFieldConfiguration : :TicketFieldConfiguration
    end

    def field_column_name(field)
      field.prefered_ff_col
    end

    # ---- Markers ----
    def mark(model, module_type)
      return unless model
      workspace_id = (model.respond_to?(:workspace_id) && model.workspace_id) || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      fetch_sandbox_marker(policy, model.class.name, module_type, model.id, :data, workspace_id, :sandbox)
    end

    def mark_field(model)         = mark(model, field_module_type)
    def mark_choice(model)        = mark(model, :TicketPicklistConfiguration)
    def mark_source(model)        = mark(model, :TicketSourceChoiceConfiguration)
    def mark_status(model)        = mark(model, :TicketStatusChoiceConfiguration)
    def mark_workspace(model)     = mark(model, :WorkspaceConfiguration)
    def mark_catalog_item(model)  = mark(model, :CatalogItemConfiguration)
    def mark_catalog_cat(model)   = mark(model, :CatalogCategoryConfiguration)
    def mark_business_object(model)  = mark(model, :BusinessObjectConfiguration)
    def mark_lookup(model, klass) = mark(model, klass.new.safe_send(:configuration_name))
  end
end
