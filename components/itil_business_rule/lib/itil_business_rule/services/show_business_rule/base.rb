# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ShowBusinessRule
      class Base < ApplicationService
        def initialize(config_id:, list_scoper: ItilBusinessRule::ListBusinessRulesService, field_validator: ItilBusinessRule::Services::FieldValidator, meta_data_builder: ItilBusinessRule::Services::ShowBusinessRule::MetaDataBuilder)
          @config_id = config_id
          @list_scoper = list_scoper
          @field_validator = field_validator
          @meta_data_builder = meta_data_builder
        end

        def config_info
          transform_condition_data
          result_hash
        end

        private

        def module_name
          raise NoMethodError
        end

        def meta_fields_list
          raise NoMethodError
        end

        def scoper
          @list_scoper.new(current_module: module_name, ws_context: true).default_scoper
        end

        def business_rule_config
          @business_rule_config ||= scoper.find_by(id: @config_id)
        end

        def transform_condition_data
          privilege_present = Users::Acl::PublicInterface.privilege?(privilege: :manage_restricted_field_group_placeholders)
          updated_condition_data = business_rule_config.condition_data.transform_values do |conditions|
            next [] if conditions.blank?
            conditions.filter_map do |condition|
              restricted_field = @field_validator.new.restricted_field_present?(condition)
              condition if privilege_present || !restricted_field
            end
          end
          business_rule_config['rule_data']['condition_data'] = updated_condition_data
        end

        def meta_info
          @meta_data_builder.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule_config).meta_info
        end

        def result_hash
          {
            item: business_rule_config,
            meta_info: meta_info
          }
        end
      end
    end
  end
end
