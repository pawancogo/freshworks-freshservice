# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ShowBusinessRule
      class MetaDataBuilder
        attr_reader :meta_fields_list, :business_rule_config

        def initialize(meta_fields_list:, business_rule_config:, entity_meta_data_class: ItilBusinessRule::Services::ShowBusinessRule::EntityMetaData)
          @meta_fields_list = meta_fields_list
          @business_rule_config = business_rule_config
          @entity_meta_data_class = entity_meta_data_class
          @meta_data = { meta: {} }
        end

        def meta_info
          return @meta_data if business_rule_config.condition_data.blank?

          field_value_hash = extract_field_values
          load_lookup_fields(field_value_hash)
          load_user_metadata(field_value_hash)
          load_additional_metadata(field_value_hash)
          @meta_data
        end

        private

        def extract_field_values
          field_value_hash = {}
          condition_array = business_rule_config.condition_data['any'] || business_rule_config.condition_data['all'] || []
          action_array = business_rule_config.action_data['action'] || []

          meta_fields_list.each do |field_name|
            field_value_hash[field_name] = []
            extract_condition_values(condition_array, field_name, field_value_hash)
            extract_action_values(action_array, field_name, field_value_hash) if extract_action_values?(field_name, action_array)
            field_value_hash[field_name].map!(&:to_i)
          end
          field_value_hash
        end

        def load_lookup_fields(field_value_hash)
          @meta_data[:meta][:assets] = ConfigItems::Services::PublicInterface.new.config_items_name_by_id(field_value_hash['assets']) if field_value_hash['assets'].present?
          @meta_data[:meta][:vendors] = Vendors::Services::PublicInterface.new.vendors_name_by_id(field_value_hash['vendors']) if field_value_hash['vendors'].present?
        end

        def load_user_metadata(field_value_hash)
          agent_ids = field_value_hash.fetch('owner_id', field_value_hash['responder_id'])
          agents = Users::Services::PublicInterface.new.agents_name_by_id(agent_ids) if agent_ids.present?
          requesters = Users::Services::PublicInterface.new.users_name_by_id(field_value_hash['requester_id']) if field_value_hash['requester_id'].present?
          managers = Users::Services::PublicInterface.new.users_name_by_id(field_value_hash['reporting_manager_id']) if field_value_hash['reporting_manager_id'].present?

          @meta_data[:meta].merge!({
                                     requester_id: requesters,
                                     responder_id: agents,
                                     reporting_manager_id: managers
          })
        end

        def extract_condition_values(condition_array, field_name, field_value_hash)
          conditions_found = condition_array.select { |con| field_name.eql?(con['name']) || field_name.eql?(con['data_source']) }
          conditions_found.each { |con| field_value_hash[field_name].push(*con['value']) }
        end

        def extract_action_values(action_array, field_name, field_value_hash)
          action_array.select { |con| field_name.eql?(con['name'][0]) || field_name.eql?(con['data_source']) }
          .each { |con| field_value_hash[field_name].push(*con['values']) }
        end

        def extract_action_values?(field_name, action_array)
          (ItilBusinessRule::Constants::LOOKUP_FIELDS.include?(field_name) || field_name.to_sym == :department_id) && action_array.present?
        end

        def load_additional_metadata(field_value_hash)
          @meta_data[:meta][:workspace_id] = business_rule_config.try(:workspace_id)
          entity_meta_detail_hash = @entity_meta_data_class.new(field_value_hash: field_value_hash).detailed_info
          @meta_data[:meta][:entity_data] = entity_meta_detail_hash
          update_existing_meta_for_lookup_fields(entity_meta_detail_hash)
        end

        def update_existing_meta_for_lookup_fields(entity_meta_detail_hash)
          ItilBusinessRule::Constants::AUTOCOMPLETE_FIELD_LIST.each do |key|
            if @meta_data.key?(:meta) && entity_meta_detail_hash.key?(key.to_sym)
              @meta_data[:meta][key.to_sym] = entity_meta_detail_hash[key.to_sym].map do |key, value|
                [key, value[:name]]
              end.to_h
            end
          end
        end
      end
    end
  end
end
