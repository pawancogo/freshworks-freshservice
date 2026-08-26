# frozen_string_literal: true

module Export::CustomReports::Helpers::TransformationsHelper
  class TicketFilterTransformationHelper < Itil::CustomReports::Ticket::TicketTableTransformer
    # rubocop:disable all
    def fetch_display_filter tranformed_arr =[]
      filter_hash.each do |c_filter|
        cf_name = c_filter[:name].to_sym
        if default_filter_map.has_key?(cf_name) || dimension_data[:user_filter_map].key?(cf_name)
          if DATE_FILTERS.include?(cf_name)
            value = display_date_filters(c_filter)
          else
            value = c_filter[:value].eql?("-1") ? nil : fetch_equivalents(cf_name,c_filter[:value])
            if value.present? && c_filter[:value].is_a?(Array)
              value << I18n.t('none') if c_filter[:value].include?("-1")
              value = value.join(',')
            end
          end
          tranformed_arr << {
            :name     => c_filter[:name],
            :operator => c_filter[:operator],
            :value    => value || I18n.t('none'),
            :is_date  => default_date_filters.include?(cf_name),
            :actual_filter_hash => c_filter
          }
        elsif @sr_filter_map.key?(cf_name)
          fetch_service_request_items_display_filter(c_filter, tranformed_arr)
        else #Custom Filters
          field_obj = custom_fields.detect{|i| i.name == c_filter[:name]}
          if field_obj.present?
            value = custom_filter_value(c_filter,field_obj)
            tranformed_arr << {
              :name       => c_filter[:name],
              :operator   => c_filter[:operator],
              :value      => value || I18n.t('none'),
              :is_date    => field_obj.field_type.eql?("custom_date"),
              :nested_fields => c_filter[:rule_type].present? ? fetch_nested_display_filter(field_obj,c_filter) :  {},
              :actual_filter_hash => c_filter
            }
          end
        end
      end
      tranformed_arr
    end

    def fetch_service_request_items_display_filter(c_filter, tranformed_arr, item_id = nil)
      return unless c_filter
      cf_name = c_filter[:name].to_sym
      operator_suffix = Itil::CustomReports::Constants::ReportConstants.translate_opertator(c_filter[:operator].to_sym)
      if sr_filter_map.key?(cf_name)  #default fields
        value = c_filter[:value].eql?("-1") ? nil : fetch_equivalents(cf_name,c_filter[:value])
        if value.present? && c_filter[:value].is_a?(Array)
          value << I18n.t('none') if c_filter[:value].include?("-1")
          value = value.join(',')
        end
        tranformed_arr << {
          :name     => c_filter[:name],
          :operator => c_filter[:operator],
          :value    => value || I18n.t('none'),
          :is_date  => false,
          :actual_filter_hash => c_filter
        }
      elsif (field_obj = (item_id ? sr_custom_fields.where("item_id=?", item_id) : sr_custom_fields).find { |f| f.name == c_filter[:name] && f.field_type == c_filter[:fieldtype] }).present?
        value = custom_filter_value(c_filter,field_obj)
        tranformed_arr << {
          :name       => operator_suffix.present? ? "#{field_obj.label} #{operator_suffix}" : field_obj.label,
          :operator   => c_filter[:operator],
          :value      => value || I18n.t('none'),
          :is_date    => field_obj.field_type.eql?("custom_date"),
          :nested_fields => c_filter[:rule_type].present? ? fetch_nested_display_filter(field_obj,c_filter) :  {},
          :actual_filter_hash => c_filter
        }
      end

      if c_filter.key?(:subconditions)
        sub_condts = c_filter[:subconditions]
        if sub_condts
          sub_condts.each do |item_id,item_filters|
            item_filters.each do |sub_filter|
              fetch_service_request_items_display_filter(sub_filter, tranformed_arr, item_id)
            end
          end
        end
      end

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
