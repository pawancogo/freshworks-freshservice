# frozen_string_literal: true
# This file is used for SLA/OLa/BH field transformation to api_name as they share same condition structure
module InstanceManagement
  module BaseConditionTransformationConcern
    extend ActiveSupport::Concern
    attr_accessor :evaluate_on

    def transform(result_hash, object, options = {})
      transform_conditions(result_hash, object)
      transform_escalations(result_hash)
      return result_hash, dependency_hash
    end

    def transform_escalations(result_hash)
      return result_hash if result_hash[:escalations].blank?
      transform_escalation_value(result_hash, :response)
      transform_escalation_value(result_hash, :resolution)
      result_hash
    end

    def transform_escalation_value(model_hash, escalation_type)
      return model_hash if model_hash[:escalations][escalation_type].blank?
      model_hash[:escalations][escalation_type].each do |_k, v|
        v[:agents_id].map! { |x| construct_dependency(User.find_by(id: x), x, :UserConfiguration) } if v[:agents_id].present?
        v[:ag_list].map! { |x| construct_dependency(Group.find_by(id: x), x, :AgentGroupConfiguration) } if v[:ag_list].present?
      end
    end

    def transform_conditions(result_hash, object)
      return result_hash if object.conditions.blank?
      transform_condition_data(result_hash[:conditions])
      result_hash
    end

    def transform_condition_data(condition_data)
      condition_data.each do |_key, conditions|
        conditions.each do |condition|
          transform_custom_field_value(condition)
          transform_custom_field_name(condition)
          transform_custom_object_data_source(condition)

          next if condition[:subcondition_data].blank?
          condition[:subcondition_data] = transform_condition_data(condition[:subcondition_data])
        end
      end
    end

    def transform_custom_object_data_source(condition)
      ds = condition[:data_source].to_s
      return unless %w(custom_lookup custom_multi_lookup).include?(condition[:field_type]) && ds.starts_with?('bo_')
      bo_id = ds[3..-1].to_i
      bo = Account.current.business_objects.find_by(id: bo_id)
      if bo.present?
        bo_api_name = construct_dependency(bo, bo_id, :BusinessObjectConfiguration)
        if bo_api_name.present?
          condition[:bo_api_name] = bo_api_name
        else
          Rails.logger.info('message = Custom Object data source in SLA/OLA condition resolved to blank api_name '\
            "| api_name = #{bo_api_name.inspect} | condition = #{condition.inspect}")
        end
      else
        Rails.logger.info("message = Invalid Custom Object data source in SLA/OLA condition | condition = #{condition.inspect}")
      end
    end

    def transform_custom_field_name(condition)
      if condition[:field_type].in?(%w[custom_multi_select_dropdown custom_lookup custom_multi_lookup])
        field = fields_list.detect { |field| field_column_name(field).eql?(condition[:name]) }
        condition[:name] = construct_dependency(field, condition[:name], field_module_type)
      else
        field = fields_list.detect { |field| field.name.eql?(condition[:name]) }
        condition[:name] = construct_dependency(field, condition[:name], field_module_type)
      end
      condition
    end

    def transform_custom_field_value(condition)
      if condition[:value].is_a?(Array)
        condition[:value].map! { |val| transform_field_value(condition, val) }
      elsif condition[:value].present?
        condition[:value] = transform_field_value(condition, condition[:value])
      end
      condition
    end

    def transform_field_value(condition, field_value)
      if condition[:field_type].eql?('custom_multi_select_dropdown')
        field = fields_list.detect { |field| field_column_name(field).eql?(condition[:name]) }
        fetch_picklist(field, field_value, :display_id)
      elsif condition[:field_type].eql?('custom_dropdown') && !BaseLevelAgreement::LOOKUP_CLASS_MAPPER.key?(condition[:name].to_sym)
        field = fields_list.detect { |field| field.name.eql?(condition[:name]) }
        fetch_picklist(field, field_value, :value)
      else
        transform_lookup_value(condition, field_value)
      end
    end

    def fetch_picklist(field, field_value, fetch_type)
      picklist = field&.picklist_values&.detect { |choice| choice.safe_send(fetch_type).to_s.eql?(field_value.to_s) }
      construct_dependency(picklist, field_value, field_choice_module_type)
    end

    def transform_lookup_value(condition, field_value)
      return field_value if field_value.blank?
      field_name = (condition[:data_source] || condition[:name]).to_sym
      return field_value unless BaseLevelAgreement::LOOKUP_CLASS_MAPPER.key?(field_name)
      if field_name.eql?(:source)
        transform_source_value(field_value)
      elsif field_name.eql?(:workspace_id)
        workspace = Account.current.workspaces_from_cache_by_display_ids[field_value.to_i]
        construct_dependency(workspace, field_value, :WorkspaceConfiguration)
      else
        model_class = ActiveRecord::Base.const_get(BaseLevelAgreement::LOOKUP_CLASS_MAPPER[field_name].to_s)
        model = model_class.find_by(id: field_value)
        construct_dependency(model, field_value, model_class.new.safe_send(:configuration_name))
      end
    end

    # overridden
    def field_type
      :ticket
    end

    # overridden
    def fields_list
      Workspace.current.all_ticket_fields_from_cache
    end

    # overridden
    def field_column_name(field)
      field.prefered_ff_col
    end

    # overridden
    def field_module_type
    end

    # overridden
    def field_choice_module_type
    end

    # overridden
    def transform_source_value(field_value)
      source_choice = Account.current.ticket_sources_from_cache.detect { |source| source.choice_id.to_s.eql?(field_value.to_s) }
      construct_dependency(source_choice, field_value, :TicketSourceChoiceConfiguration)
    end
  end
end
