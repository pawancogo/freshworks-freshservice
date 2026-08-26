# frozen_string_literal: true

class Export::CustomReports::Helpers::TransformationHelper
  # rubocop:disable all
  include Cmdb::CmdbHelper
  include Itil::CustomReports::ReportsHelper

  def initialize(custom_report)
    @c_report = custom_report.deep_dup
    @c_report.filter_hash = custom_report.filter_hash.deep_dup
    delete_unwanted_conditions(@c_report.filter_hash)
  end

  def get_transformer_object(module_name, stateless_request)
    case module_name
      when 'cmdb'
        return Export::CustomReports::Helpers::TransformationsHelper::CmdbFilterTransformationHelper.new(stateless_request)
      when 'ticket'
        return Export::CustomReports::Helpers::TransformationsHelper::TicketFilterTransformationHelper.new(stateless_request)
      when 'change'
        return  Export::CustomReports::Helpers::TransformationsHelper::ChangeFilterTransformationHelper.new(stateless_request)
    end
  end

  def get_transformed_filter
    stateless_request = construct_stateless_request([:table], {}, @c_report.filter_hash, [])
    transformer_obj = get_transformer_object(current_module, stateless_request)
    transformer_obj.fetch_display_filter
  end

  def transformed_filter_params(custom_report)
      return if custom_report.blank?
      filter_hash = @c_report.filter_hash.deep_dup
      transformed_filter = extend(Itil::CustomReports::ReportsHelper).get_transformed_filter.clone
      @c_report.filter_hash = filter_hash
      time_zone = @c_report.user&.time_zone || Export::CustomReports::Helpers::CommonHelperMethods.fetch_account_admin_user&.time_zone
      transformed_filter = transformed_filter_params_helper(filter_hash, transformed_filter, time_zone)
      transformed_filter
    end

    def delete_unwanted_conditions(filter_hash)
      # service bundle is not supported in analytics
      # we are migrating the reports without the subconditions for service item includes filter
      filter = filter_hash.find { |x| x[:name] == 'service_item' && x[:operator] == 'in' && x[:subconditions].present? }
      filter.delete(:subconditions) if filter.present?
    end

    def attribute_transform(attr, is_attribute_blob = false, is_metric = false)
      return if attr.nil?
      attribute = {}
      if attr['association_id'] && !is_metric
        attribute['association'] = {
          "1": {
            "id": attr['association_id']
          }
        }
      elsif attr['association_id'] && is_metric
        attribute['association'] = {
          "id": attr['association_id']
        }
      else
        attribute['association'] = nil
      end
      if is_attribute_blob
        attribute['attribute'] = {
          "id": attr['attributeId'],
          "label": attr['attributeLabel'],
          "resource": {
            "id": attr['resourceId']
          }
        }
      else
        attribute['id'] = attr['attributeId']
      end
      attribute['index'] = attr['index'] if attr['index']
      if attr['group_by'].present? || attribute['index'].to_i == 1
        attribute['sortColumn'] = true
        attribute['sortType'] = 'desc'
      end
      attribute['resourceId'] = attr['currentResourceId'] || attr['resourceId']
      attribute['unit'] = 'DAY_OF_THE_MONTH' if attr['dataType']&.casecmp('Timestamp').zero?
      attribute['buckets'] = [{ "startValue": 0.0, "endValue": 9223372036854775807.0, "timeUnit": nil }] if attr_is_aws_account(attr) || attr_is_aws_region(attr)
      attribute
    end

    def transformed_filter_value(value, data_type, is_list = false)
      value = value.is_a?(Array) ? value : value.split(',') if is_list
      if data_type.casecmp('Boolean').zero?
        value = is_list ? value.map { |val| Export::CustomReports::Constants::Common::BOOLEAN_EQUIVALENT_VALUES.include?(val) } :
                  Export::CustomReports::Constants::Common::BOOLEAN_EQUIVALENT_VALUES.include?(value)
      end
      value
    end

    private

    def current_account
      Account.current
    end

    def current_module
      @c_report.module_name
    end

    def transform_report_date_to_analytics(filter, report_user_time_zone = Time.zone)
      Time.use_zone(report_user_time_zone) do
        case filter[:operator]
        when 'time_period'
          time_period_params = Export::CustomReports::Constants::Common::TIME_PERIOD_BY_KEY[filter[:value].to_i]
          operator_suffix = time_period_params.first
          value = time_period_params.second
          unit = time_period_params.third
          filter[:operator] = operator_suffix.eql?('any_time') ? 'is_any' : "#{filter[:operator]}_#{operator_suffix}"
          filter[:value] = value
          filter[:unit] = unit
        when 'greater_date'
          filter[:value] = "#{(Time.zone.parse(filter[:value] + ' UTC') - 1.day).beginning_of_day.strftime '%Y-%m-%d %H:%M:%S'}"
        when 'lesser_date'
          filter[:value] = "#{(Time.zone.parse(filter[:value] + ' UTC') + 1.day).beginning_of_day.strftime '%Y-%m-%d %H:%M:%S'}"
        when 'date_range'
          date_range_arr = filter[:value].split(' - ')
          from_date = Time.zone.parse(date_range_arr[0] + ' UTC').strftime '%Y-%m-%d %H:%M:%S'
          to_date = Time.zone.parse(date_range_arr[1] + ' UTC').strftime '%Y-%m-%d %H:%M:%S'
          filter[:value] = "#{from_date} - #{to_date}"
        when 'on_date'
          day         = Time.zone.parse(filter[:value] + ' UTC')
          start_date  = day.beginning_of_day.strftime '%Y-%m-%d %H:%M:%S'
          end_date    = day.end_of_day.strftime '%Y-%m-%d %H:%M:%S'
          filter[:value] = "#{start_date} - #{end_date}"
        end
      end
    end

    def transform_timer(filter, timer_type)
      unit = Export::CustomReports::Constants::Common::CR_TIMER_TYPES_ID_BY_KEY[timer_type.to_i]
      filter[:value] = filter[:value].to_i
      filter[:unit] = unit
      filter[:operator] = "td_#{filter[:operator]}"
    end

    def transform_filter_name(transformed_filter, current_filter_hash)
      transformed_filter[:name] = current_filter_hash[:name]
    end

    def transform_special_cases_for_operators(transformed_filter, actual_filter_hash)
      transformed_filter[:operator] = 'equal' if %w[default_aws_region default_aws_account].include?(actual_filter_hash[:fieldtype]) && transformed_filter[:operator].casecmp('is').zero?
    end

    def transform_special_cases_for_values(transformed_filter, actual_filter_hash)
      transformed_filter[:value] = actual_filter_hash[:value] if actual_filter_hash[:fieldtype] == 'default_aws_account'
      transformed_filter[:value] = '---' if transformed_filter[:value].eql?('None') || transformed_filter[:value].eql?('-1')
      case actual_filter_hash[:field_type]
      when 'default_product', 'default_vendor', 'default_asset_state', 'default_domain', 'default_in'
        choice_map = cmdb_default_choices(actual_filter_hash[:fieldtype])
        case actual_filter_hash[:operator]
          when 'is', 'is not'
            transformed_filter[:value] = choice_map[actual_filter_hash[:value]]
          when 'in', 'not in'
            transformed_filter[:value] = []
            actual_filter_hash[:value].each do |value|
              transformed_filter[:value] << choice_map[value]
            end
        end
      when 'default_aws_region', 'default_aws_account'
        transformed_filter[:value] = actual_filter_hash[:value]
      end
    end

    def integer_to_string_operator_conversion(operator)
      case operator
      when 'equal'
        'is'
      when 'not_equal'
        'is_not'
      when 'greater_than', 'greater_than_or_eql'
        'not_in'
      when 'less_than', 'less_than_or_eql'
        'in'
      end
    end

    def bigint_to_string_operator_conversion(operator)
      case operator
      when 'equal'
        'is'
      when 'not_equal', 'greater_than', 'less_than', 'greater_than_or_eql', 'less_than_or_eql'
        'is_not'
      end
    end

    def string_to_integer_operator_conversion(operator, transformed_filter)
      final_op = nil
      case operator
      when 'is'
        final_op = 'equal'
      when 'in'
        final_op = 'equal'
      when 'is_not'
        final_op = 'not_equal'
      when 'not_in'
        final_op = 'not_equal'
      end
      final_op
    end

    def transform_special_cases(transformed_filter, actual_filter_hash, filters)
      return if actual_filter_hash[:column_name].nil? ||
        %w[integer_ci_01 string_ci_03 bigint_ci_01 bigint_ci_02 bigint_ci_03].exclude?(actual_filter_hash[:column_name])
      case actual_filter_hash[:column_name]
      when 'integer_ci_01', 'string_ci_03'
        return if actual_filter_hash[:level].to_i > 0 && actual_filter_hash[:fieldtype] != 'default_memory'
        transformed_filter[:operator] = integer_to_string_operator_conversion(actual_filter_hash[:operator]) || transformed_filter[:operator]
        if !actual_filter_hash[:value].kind_of?(Array) && (transformed_filter[:operator] == 'in' || transformed_filter[:operator] == 'not_in')
          transformed_filter[:value] = []
          limit = actual_filter_hash[:value].to_i
          limit = limit - 1 if actual_filter_hash[:operator] == 'greater_than_or_eql' || actual_filter_hash[:operator] == 'less_than'
          for a in 0..limit
            transformed_filter[:value] << a.to_s
          end
          if transformed_filter[:value].blank?
            tfilter = transformed_filter.deep_dup
            tfilter[:operator] = 'is_not_empty'
            tfilter[:metric_filter] = true
            filters << tfilter
            transformed_filter[:operator] = 'is_not'
            transformed_filter[:value] = '0'
            transformed_filter[:should_add_general_ci_type] = true
          end
        end
      when 'bigint_ci_01', 'bigint_ci_02', 'bigint_ci_03'
        return if actual_filter_hash[:level].to_i > 0 && actual_filter_hash[:fieldtype] != 'default_aws_account'
        if actual_filter_hash[:level].to_i == 1
          transformed_filter[:operator] = string_to_integer_operator_conversion(actual_filter_hash[:operator], transformed_filter) || transformed_filter[:operator]
        else
          return if %w[is is_not in not_in].include?(transformed_filter[:operator])
          transformed_filter[:operator] = bigint_to_string_operator_conversion(actual_filter_hash[:operator]) || transformed_filter[:operator]
        end
        transformed_filter[:split_condition_by_value] = true if actual_filter_hash[:operator] == 'in' || actual_filter_hash[:operator] == 'not_in'
        transformed_filter[:combining_operator] = 'O' if actual_filter_hash[:operator] == 'in'
        transformed_filter[:combining_operator] = 'A' if actual_filter_hash[:operator] == 'not_in'
      end
    end

    def transform_default_ci_type(transformed_filter)
      transformed_filter[:name] = 'Asset Family List'
      transformed_filter[:operator] = 'in'
    end

    def add_sub_conditions_to_filter_hash(index, filter_hash, subconditions = {})
      subconditions.each do |item_id, filters|
        item_fields = Account.current.catalog_item_fields.visible.includes([:nested_fields]).where("item_id=?", item_id)
        valid_filters = []
        filters.each do |filter|
          valid_filters << filter if (filter[:fieldtype].exclude?('custom')) || (item_fields.find { |f| f.name == filter[:name] && f.field_type == filter[:fieldtype] }.present?)
        end
        next if valid_filters.length() == 0
        filter_hash.insert(index + 1, *valid_filters)
        index = index + 1
      end
    end

    def form_conditions_to_be_appended(transformed_filter, filters)
      return if transformed_filter[:value] == '---'
      group_id = SecureRandom.uuid
      transformed_filter[:value].each do |value|
        new_template = transformed_filter.deep_dup
        new_template[:value] = value
        new_template[:ignore] = true
        new_template[:group_id] = group_id
        filters << new_template
      end
    end

    def custom_transformed_ci_type_filter(ci_type_name)
      ci_type_object = {
        name: 'ci_type_id',
        operator: 'is',
        value: ci_type_name,
        custom: true,
        is_date: false,
      }
      ci_type_object
    end

    def transformed_filter_params_helper(filter_hash, transformed_filters, report_user_time_zone)
      default_ci_type_value = nil
      filters = []
      filter_to_be_ignored = []
      general_ci_type_available = false
      add_general_ci_type = false
      default_asset_filter = nil
      transformed_filters.each_with_index do |transformed_filter, _index|
        next if transformed_filter.blank?
        current_filter_hash = transformed_filter[:actual_filter_hash]
        # add_sub_conditions_to_filter_hash(index, filter_hash, current_filter_hash[:subconditions]) if current_filter_hash[:subconditions].present?
        transform_filter_name(transformed_filter, current_filter_hash)
        if current_module.eql?('cmdb') && current_filter_hash[:fieldtype].eql?('default_ci_type')
          transform_default_ci_type(transformed_filter)
          default_asset_filter = transformed_filter
          default_ci_type_value = transformed_filter[:value]
        end
        transform_report_date_to_analytics(transformed_filter, report_user_time_zone) if transformed_filter[:is_date].to_s.to_bool
        transform_timer(transformed_filter, current_filter_hash[:timer_type]) if transformed_filter[:is_date].to_s.to_bool && current_filter_hash[:timer_type].present?
        transformed_filter[:operator] = 'is_any' if Export::CustomReports::Constants::Common::IS_ANY_VALUES.include?(transformed_filter[:value])
        transform_special_cases_for_operators(transformed_filter, current_filter_hash)
        transform_special_cases_for_values(transformed_filter, current_filter_hash)
        transform_special_cases(transformed_filter, current_filter_hash, filters) if current_module.eql?('cmdb')
        if transformed_filter[:split_condition_by_value]
          form_conditions_to_be_appended(transformed_filter, filters)
          filter_to_be_ignored << transformed_filter
        end
        add_general_ci_type = !!transformed_filter[:should_add_general_ci_type]
        transformed_filter_params_helper(current_filter_hash[:nested_rules], transformed_filter[:nested_fields], report_user_time_zone) if transformed_filter[:nested_fields].present?
        if current_module.eql?('cmdb') && current_filter_hash[:fieldtype].eql?('general_ci_type')
          transformed_filter[:metric_filter] = true
          general_ci_type_available = true
        end
        transformed_filter.delete(:actual_filter_hash)
      end
      if !general_ci_type_available && add_general_ci_type
        filter = custom_transformed_ci_type_filter(default_ci_type_value)
        filter[:metric_filter] = true
        filter[:custom] = true
        filters << filter
        filter = default_asset_filter.deep_dup
        filter[:metric_filter] = true
        filters << filter
      end
      transformed_filters -= filter_to_be_ignored
      transformed_filters += filters
      return transformed_filters unless default_ci_type_value.present? && default_ci_type_value != 'All Assets'
      transformed_filters << custom_transformed_ci_type_filter(default_ci_type_value)
      transformed_filters
    end

    def cmdb_default_choices(field_type)
      choice_map = {}
      case field_type.to_sym
      when :default_product
        products = Account.current.itil_products.select('itil_products.name,itil_products.id').where(['itil_products.status != ?', Itil::Product::STATUS_KEYS_BY_TOKEN[:retired]])
        products.map { |p| choice_map[p.id.to_s] = p.name }
      when :default_vendor
        Account.current.itil_vendors.select('id, name').map { |v| choice_map[v.id.to_s] = v.name }
      when :default_asset_state
        Cmdb::CiTypeFieldValues.fetch_ci_asset_states(Account.current).map { |state| choice_map[state[1].to_s] = state[0] }
      when :default_domain
        Account.current.domains.map { |p| choice_map[p.id.to_s] = p.name }
      end
      choice_map
    end

    def attr_is_aws_account(attr)
      @c_report.attributes_list[:group_by][:field_type].eql?('default_aws_account') && attr['dataType'].eql?('Long') && attr['physicalColumnName'].eql?('l1_bigint_ci_01') && attr['attributeLabel'].eql?('Account')
    end

    def attr_is_aws_region(attr)
      @c_report.attributes_list[:group_by][:field_type].eql?('default_aws_region') && attr['dataType'].eql?('Integer') && attr['physicalColumnName'].eql?('l1_integer_ci_01') && attr['attributeLabel'].eql?('Region')
    end
  # rubocop:enable all
end
