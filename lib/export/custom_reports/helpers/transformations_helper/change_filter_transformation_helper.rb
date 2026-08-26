# frozen_string_literal: true

module Export::CustomReports::Helpers::TransformationsHelper
  class ChangeFilterTransformationHelper < Itil::CustomReports::Change::ChangeTableTransformer
    # rubocop:disable all
    def fetch_display_filter tranformed_arr =[]
      filter_map        = get_filter_map
      default_filter    = field_translator(filter_map)
      transform_fields  = Itil::CustomReports::ConstantFactory.get_native_fields_by_etl_fields(module_type)
      filter_dates 	  = Itil::CustomReports::ConstantFactory.get_date_fields_by_etl_fields(module_type)
      filter_hash.each do |c_filter|
        if default_filter.has_key?(c_filter[:name].to_sym)
          value = ""
          if filter_dates.include?(c_filter[:name].to_sym)
            value = c_filter[:value]
          else
            if c_filter[:value].is_a?(Array)
              c_filter[:value].each { |i| value =  c_filter[:value].collect{|i| i.eql?("-1") ? I18n.t('none') : fetch_equivalents(transform_fields[c_filter[:name].to_sym],i)}.join(",")}
            else
              value = fetch_equivalents(transform_fields[c_filter[:name].to_sym],c_filter[:value])
            end
          end
          tranformed_arr << {
            :name     => c_filter[:name],
            :operator => c_filter[:operator],
            :value	  => !value.present? || value.eql?("-1") ? I18n.t('none') : value,
            :is_date  => filter_dates.include?(c_filter[:name].to_sym) ? true : false,
            :actual_filter_hash => c_filter
          }
        else #Custom Filter
          field_obj= @custom_fields.find{|i| i.name == c_filter[:name]}
          if field_obj.present?
           value = field_obj.field_type.eql?("custom_checkbox") ? I18n.t(CHECKBOX_OPTIONS_KEY_BY_TEXT[c_filter[:operator].to_sym]) : c_filter[:value]
            tranformed_arr << {
              :name 	  	=> c_filter[:name],
              :operator	=> c_filter[:operator],
              :value	  	=> !value.present? || value.eql?("-1") ? I18n.t('none') : (value.is_a?(Array) ? value.map!{|i| i.eql?("-1") ? I18n.t('none') : i}.join(",") : value) ,
              :is_date  	=> field_obj.field_type.eql?("custom_date"),
              :nested_fields => value.present? && c_filter[:rule_type].present? ? fetch_nested_display_filter(field_obj,c_filter) :  {},
              :actual_filter_hash => c_filter
            }
          end
        end
      end
      tranformed_arr
    end

    def fetch_nested_display_filter field_obj,filter,nested_arr =[]
      nested_fields = module_nested_fields(field_obj)
      filter[:nested_rules].each do |nf|
        nested_obj = nested_fields.select{|i| i.name == nf[:name]}
        nf[:operator] = "is" unless nf[:operator]#Handles for all old reports with nested filters as we haven't stored operator for them
        nested_arr << {
          :name 	  => nf[:name],
          :operator => nf[:operator],
          :value	  => pick_val_display(nf),
          :actual_filter_hash => nf
        } if nested_obj.present? && nested_child_value_exists?(nf[:value])
      end
      nested_arr
    end
    # rubocop:enable all
  end
end
