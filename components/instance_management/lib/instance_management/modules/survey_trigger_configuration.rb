# frozen_string_literal: true

module InstanceManagement
  module Modules
    class SurveyTriggerConfiguration < InstanceManagement::Core::Configuration
      attr_accessor :integer_field_api_names

      include Csat::SurveyServHelper
      include Csat::SurveySandboxHelper
      include Csat::SurveyTriggerSandboxHelper

      def scoper
        return Csat::SurveyTrigger.none unless Account.current.csat_survey_serv? && Account.current.itsm_csat_survey_sandbox?
        records_survey_triggers
      end

      def export(model)
        Csat::SurveyTriggerBlueprint.render_as_hash(model, view: :config_export)
      end

      def find_config_by_api_name(api_name, workspace = Workspace.current)
        workspace.survey_triggers.find_by(api_name: api_name)
      end

      def internal_url(config)
        workspace_id = fetch_workspace_id(config.workspace_api_name)
        trigger = scoper.find_by(api_name: config.entity_api_name)
        return "/ws/#{workspace_id}/a/admin/surveys" if trigger.blank?
        "/ws/#{workspace_id}/a/admin/surveys/#{trigger.survey_id}/edit"
      end

      def validate_survey_trigger_limit(survey_id)
        survey_trigger_limit = Itil::RedisKeys::CSAT_SURVEY_TRIGGER_LIMIT % { account_id: Account.current.id }
        survey_trigger_limit = $redis_others.get(survey_trigger_limit)&.to_i || Csat::Constants::MAX_SURVEY_TRIGGER_LIMIT
        return unless Account.current.survey_triggers.where(survey_id: survey_id).count >= survey_trigger_limit
        raise InstanceManagement::Exceptions::ImportValidationException.new(I18n.t('errors.messages.survey_trigger_limit_exceeded', limit: survey_trigger_limit))
      end

      def resolve_survey(workspace, api_name)
        result = workspace.fetch_configuration(:SurveyConfiguration, api_name)
        result ||= resolve_from_data(workspace, :SurveyConfiguration, api_name) ## Fallback from Data

        return result if result.present?

        raise InstanceManagement::Exceptions::MissingDependencyException.new('Missing Configuration', workspace.api_name, :SurveyConfiguration, api_name)
      end

      def import(model, api_name, model_hash, import_options = {})
        model_hash.deep_symbolize_keys!

        # to ensure that data type of `id` field is retained when fields are synced
        @integer_field_api_names = model_hash.delete(:integer_field_api_names)

        global_ws = Account.current.global_workspace_from_cache
        is_global_survey = (model_hash[:survey_workspace_api_name] == global_ws.entity_api_name) && (Workspace.current != global_ws)  # survey belongs to global ws and trigger belongs to local workspace

        survey_ws = is_global_survey ? global_ws : Workspace.current
        survey_id = resolve_survey(survey_ws, model_hash[:survey_info][:api_name]) # call framework resolve method
        validate_survey_trigger_limit(survey_id) unless model&.survey_id.eql?(survey_id)

        model_hash[:api_name] = api_name

        resolve_event(model_hash[:event])
        resolve_audience(model_hash[:audience], Csat::SurveyTrigger.trigger_types[model_hash[:trigger_type]])
        resolve_conditions(model_hash)

        trigger = upsert_trigger(model, model_hash)
        trigger.survey_id = survey_id

        survey = fetch_surveys(api_names: [model_hash[:survey_info][:api_name]], workspace_id: survey_ws.display_id)[0]
        model_hash[:survey_info][:state] = survey.config['state']
        model_hash[:survey_info][:workspace_id] = survey.config['workspace_id']

        trigger.survey_info = model_hash[:survey_info]
        trigger.channels ||= []
        target_trigger_hash = Csat::SurveyTriggerBlueprint.render_as_hash(trigger, view: :channels_export)
        trigger.channels, failed_channels = update_channels(model_hash, target_trigger_hash, survey_ws.display_id)
        trigger.save!

        raise InstanceManagement::Exceptions::CustomRetryException.new("Failed to update collectors for channels - #{failed_channels.join(', ')}") if failed_channels.present?

        import_result(:completed, trigger)
      end

      def populate_all_configuration
        batch_populate_configurations(records_survey_triggers)
      end

      private

      def records_survey_triggers
        Workspace.current.survey_triggers
      end

      def upsert_trigger(model, source_model_hash)
        update = [:name, :description, :trigger_type, :module_id, :event, :config, :audience, :active]
        create_only_attributes = [:api_name]
        update += create_only_attributes if model.nil?
        model = Csat::SurveyTrigger.new(workspace_id: Workspace.current.display_id) if model.nil?
        update.each { |attribute| model.send("#{attribute}=", source_model_hash[attribute]) }
        model
      end

      def resolve_conditions(result_hash)
        condition_data = result_hash.dig(:config, :condition_data, :all) || result_hash.dig(:config, :condition_data, :any)
        return if condition_data.blank?
        condition_data.each do |condition|
          condition[:name], condition[:value] = resolve_field_name_and_value(condition[:name], condition[:value], Csat::SurveyTrigger.trigger_types[result_hash[:trigger_type]], false)
        end
      end

      def resolve_field_name_and_value(marked_api_name, field_value, trigger_type, event)
        field_name, is_default = InstanceManagement::Utils.test_resolve_static_field(marked_api_name)
        field = resolve_custom_field(field_name, trigger_type, is_default) || field_name
        field_value = resolve_value(field, field_value, trigger_type, marked_api_name, event)
        if field.present? && !field.is_a?(String)
          if is_default
            field_name = field.name
          else
            field_name = field.respond_to?(:field_display_name) ? add_cf_prefix(field.field_display_name) : field.name
          end
        end
        [field_name, field_value]
      end

      def resolve_event(event)
        return event unless event.is_a?(Hash) && event[:name]
        return event.compact if event[:from].nil? && event[:to].nil?

        _, event[:from] = resolve_field_name_and_value(event[:name], event[:from], Csat::SurveyTrigger.trigger_types[:transactional], true)
        event[:name], event[:to] = resolve_field_name_and_value(event[:name], event[:to], Csat::SurveyTrigger.trigger_types[:transactional], true)
      end

      def resolve_audience(audience, trigger_type)
        return unless audience.is_a?(Array)
        (0...audience.count).each do |index|
          audience[index], _ = resolve_field_name_and_value(audience[index], nil, trigger_type, false)
        end
      end

      def resolve_custom_field(field_name, trigger_type, is_default)
        fields = fields_based_on_type(trigger_type)
        field_id = resolve(field_module_type(trigger_type), field_name) # call framework resolve method
        return fields.detect { |field| field.id.eql?(field_id) && default?(field) == is_default } unless is_default # custom fields

        fields.detect { |field| field.api_name.eql?(field_name) && default?(field) == is_default } # default fields
      end

      def default?(field)
        field.respond_to?(:default?) ? field.default? : field.default_field?
      end

      def resolve_value(field, field_value, trigger_type, marked_api_name, event)
        field_name = field.is_a?(String) ? field.to_sym : field.name.to_sym
        if field_value.is_a?(Array)
          return field_value.map { |val|  convert_field_type(marked_api_name, resolve_api_name_to_value(field_name, val, trigger_type, event)) } if field_value.is_a?(Array)
        elsif field_value.present?
          field_value = resolve_api_name_to_value(field_name, field_value, trigger_type, event)
          return convert_field_type(marked_api_name, field_value)
        end
        convert_field_type(marked_api_name, field_value)
      end

      def convert_field_type(field_name, field_value)
        is_integer_field = integer_field_api_names.include?(field_name.to_s)
        if field_value.is_a?(Hash)
          field_value[:id] = is_integer_field ? field_value[:id].to_i : field_value[:id].to_s
          field_value
        else
          (is_integer_field && field_value&.integer?) ? field_value.to_i : field_value.to_s
        end
      end

      def resolve_source_value(field_value)
        # cannot be resolved using resolve() since we need status_id, but framework provides id, hence resolving it manually from cache
        Account.current.ticket_sources_from_cache.detect { |source| source.api_name.eql?(field_value.to_s) }&.choice_id || field_value
      end

      def resolve_status_value(field_value)
        # cannot be resolved using resolve() since we need status_id, but framework provides id, hence resolving it manually from cache
        Account.current.ticket_status_values_from_cache.detect { |status| status.api_name.eql?(field_value) }&.status_id || field_value
      end

      def resolve_api_name_to_value(field_name, field_value, trigger_type, event)
        fields = fields_based_on_type(trigger_type)
        case field_name
          when :source
            resolve_source_value(field_value)
          when :status
            resolve_status_value(field_value)
          when :workspace_id, :workspace_ids
            Account.current.workspaces_from_cache.detect { |ws| ws.api_name.eql?(field_value) }&.display_id
          when :requested_parent_catalog_item, :requested_parent_catalog_category, :reporting_manager_id, :department_ids
            obj_id, display_name = resolve_lookup_value(field_name, field_value, trigger_type)
            { id: obj_id, value: display_name }
          when *lookup_class_mapper(trigger_type).keys
            obj_id, _ = resolve_lookup_value(field_name, field_value, trigger_type)
            obj_id
          when ->(name) { fields.any? { |f| f.name.eql?(name.to_s) } }
            resolve_field_value(field_name, field_value, trigger_type, event)
          else
            field_value
        end
      end

      def resolve_lookup_value(field_name, field_value, trigger_type, class_name = nil)
        class_name = lookup_class_mapper(trigger_type)[field_name].to_s if class_name.nil?
        model_class = ActiveRecord::Base.const_get(class_name)
        obj_id = resolve(model_class.new.safe_send(:configuration_name), field_value) # call framework resolve method
        display_name = get_lookup_display_value(model_class, obj_id)
        [obj_id, display_name]
      end

      def get_lookup_display_value(model_class, object_id)
        object = model_class.find_by(id: object_id)
        return unless object
        return object.deactivated_name if object.respond_to?(:deactivated_name)
        object.name
      end

      def resolve_picklist_value(field, field_value, trigger_type)
        resolved_value = resolve(picklist_configuration_based_on_type(trigger_type), field_value) # call framework resolve method
        resolved_value = picklist_based_on_type(trigger_type, field).find_by(id: resolved_value)&.value.to_s || resolved_value if resolved_value.is_a?(Integer)
        resolved_value
      end

      def resolve_event_dependent_field_value(field, field_value, trigger_type, event)
        event ? resolve(picklist_configuration_based_on_type(trigger_type), field_value) : resolve_picklist_value(field, field_value, trigger_type)
      end

      def resolve_field_value(field_name, field_value, trigger_type, event)
        field = fields_based_on_type(trigger_type).detect { |field| field.name.eql?(field_name.to_s) }
        if %w(major_incident_type).include?(field.api_name)
          resolve_event_dependent_field_value(field, field_value, trigger_type, event)
        elsif %w(custom_multi_select_dropdown custom_dropdown).include?(field.field_type.to_s)
          resolve_picklist_value(field, field_value, trigger_type)
        elsif %w(custom_lookup custom_multi_lookup).include?(field.field_type.to_s)
          return { value: field_value } if field.data_source.to_s.starts_with?('bo_')
          class_name = LookupFields::Constants::DATA_SOURCE_CLASSES[field.data_source]
          object_id, display_name = resolve_lookup_value(field.name, field_value, trigger_type, class_name)
          class_name.eql?(Csat::Constants::TICKET_FIELD_LOOKUP_CLASS_MAPPER[:location_id].to_s) ? object_id : { id: object_id, value: display_name }
        elsif %w(ticket_type).include?(field.name)
          resolve(picklist_configuration_based_on_type(trigger_type), field_value)&.to_s # call framework resolve method
        else
          field_value
        end
      end
    end
  end
end
