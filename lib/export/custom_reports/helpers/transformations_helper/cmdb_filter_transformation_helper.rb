# frozen_string_literal: true

module Export::CustomReports::Helpers::TransformationsHelper
  class CmdbFilterTransformationHelper < Itil::CustomReports::Cmdb::CmdbTableTransformer
    # rubocop:disable all

    def initialize(args)
      @filter_copy = args[:request_params][:selected_filters].deep_dup
      super(args)
    end

    def process_default_display filter,operator_suffix,value,trans_key
      {
        :name 	  => filter[:name],
        :operator => filter[:operator],
        :value 	  => value.present? ? value : I18n.t('none'),
        :is_date  => DATE_FILTERS.include?(filter[:fieldtype].to_sym),
        :actual_filter_hash => filter
      }
    end

    def process_level_display filter,operator_suffix,value,level_field,disp_filter = {}
      if level_field
        temp_filter = filter
        if filter[:fieldtype] == "default_report_date" && filter.has_key?(:ci_type_id)
          temp_filter = @filter_copy.find{|i| i[:fieldtype] == "default_report_date"}
        end
        value = fetch_level_field_value(filter,level_field,value)
        disp_filter = {
          :name 	  		=> filter[:name],
          :operator 		=> filter[:operator],
          :value 	  		=> value.present? ? value : I18n.t('none'),
          :is_date  		=> level_field.col_type.eql?("date"),
          :nested_fields 	=> value.present? && filter[:rule_type].present? ? fetch_nested_display_filter(level_field,filter) :  {},
          :actual_filter_hash => temp_filter
        }
      end
      disp_filter
    end

    def fetch_nested_display_filter field_obj,filter,nested_arr =[]
      nested_fields = field_obj.nested_fields
      if  !filter[:value].eql?("0")
        filter[:nested_rules].each do |nf| #For Level 2,3
          nested_obj = nested_fields.select{|i| i.name == nf[:name]}
          display_name = nested_obj.first.label
          nf[:operator] = "is" unless nf[:operator]#Handles for all old reports with nested filters as we haven't stored operator for them
          nested_operator_suffix = Itil::CustomReports::Constants::ReportConstants.translate_opertator(nf[:operator].to_sym)
          display_name = display_name + " " + nested_operator_suffix if nested_operator_suffix.present?
          nested_arr << {
            :name 	  => display_name,
            :operator => nf[:operator],
            :value	  => nf[:pick_val].is_a?(Array) ? nf[:pick_val].join(",") : nf[:pick_val],
            :actual_filter_hash => nf
          } if nested_obj.present? && !nf[:value].eql?("0")
        end
      end
      nested_arr
    end
    # rubocop:enable all
  end
end
