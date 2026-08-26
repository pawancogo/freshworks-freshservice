# frozen_string_literal: true

class Export::DefaultReports::Helper::ReportConstructor
  OPERATOR_MAP = Export::CustomReports::Constants::Operator::MAP
  def build_report(view, reports_meta, tkt_attribute_obj)
    rename_report(view, reports_meta)
    reconstruct_nested_filter(view.data_hash, reports_meta, tkt_attribute_obj)
    Export::DefaultReports::Helper::WidgetBuilder.reconstruct_widgets_and_layout(view, reports_meta, tkt_attribute_obj)
    # return updated meta to create new custom report.
    reports_meta
  end

  private

  def rename_report(view, reports_meta)
    begin
      new_cust_report_name = "#{Export::DefaultReports::Constants::Common::MIGRATED_VIEW_NAME_PREFIX}#{reports_meta[:reportsMeta].first[:name]} - #{view.filter_name}".strip[0, 500]
      Rails.logger.info("creating new custom report: #{new_cust_report_name}")
      # update the name, append default report name with with view filter name
      reports_meta[:reportsMeta][0][:name] = new_cust_report_name
    rescue => e
      raise e, "Exception in ReportConstructor.rename_report, Failed to construct new name for the Analytics report : #{e}", e.backtrace
    end
  end

  def reconstruct_nested_filter(data_hash, reports_meta, tkt_attribute_obj)
    # update existing nested filter indexes because analytics doesnt accepts advance filters at index "1"
    update_existing_indexes_and_equation(reports_meta, data_hash[:data_hash].size)

    # now prepending new filters from view and updating the equation
    begin
      fields_map = extend(Reports::ReportFields).show_options(Reports::Constants::DEFAULT_COLUMNS_ORDER, Reports::Constants::DEFAULT_COLUMNS_KEYS_BY_TOKEN, Reports::Constants::DEFAULT_COLUMNS_OPTIONS)
      Rails.logger.info("Account id: #{Account.current.id}, FS fields values Map: #{fields_map}")
      existing_equation = reports_meta[:reportsMeta][0][:nestedFilter][:equation]
      new_equation = ''
      new_index_in_filters_map = 1

      association_count = 0
      data_hash[:data_hash].each do |filter|
        attribute = tkt_attribute_obj.fetch_attribute_id(filter['condition'])
        field = field_by_name(fields_map, filter['condition'])
        next if attribute.nil? || field.nil?
        Rails.logger.info("Account id: #{Account.current.id}, Field config: #{field}")
        operator = field[:operator].to_sym
        analytics_value = []
        filter['value'].split(',').each do |selected_dropdown_value|
          options_array = field[:field_type].eql?('nested_field') ? field[:options].flatten.each_slice(2).to_a : field[:options]
          mapped_option = options_array.select { |option| option&.first.to_s == selected_dropdown_value }&.first&.second
          analytics_value << mapped_option unless mapped_option.nil?
        end
        next Rails.logger.info("[WARNING] Unable to resolve choices for condition / May be a modified field choice : #{filter['condition']}") if analytics_value.empty?
        Rails.logger.info("Mapping done for attribute:\nAttribute : #{filter['condition']}, analytics attribute_id: #{attribute['attributeId']}\n Operator: #{operator}, \nselected values: #{analytics_value}")
        filter_map = {
          "attribute": {
            "id": attribute['attributeId']
          },
          "operator": OPERATOR_MAP[operator][:name],
        }
        if operator.eql?(:is_any)
          filter_map[:filterValue] = nil
        else
          filter_map[:filterValue] = {
            type: OPERATOR_MAP[operator][:type],
          }
          if operator.eql?(:date_range)
            Rails.logger.info("Operator: #{operator}")
            date_arr = filter[:value].split(' - ')
            filter_map[:filterValue][:fromValue] = date_arr.first
            filter_map[:filterValue][:toValue] = date_arr.second
          else
            filter_map[:filterValue][:value] = operator.eql?(:is_in) ? analytics_value : analytics_value[0]
            # Rails.logger.info(filter_map[:filterValue][:value])
          end
          filter_map[:filterValue][:unit] = filter[:unit] if filter[:unit].present?
        end
        filter_map['association'] = attribute['association_id'].present? ? {"#{association_count += 1}": {id: attribute['association_id']}} : nil
        reports_meta[:reportsMeta][0][:nestedFilter][:filtersMap][new_index_in_filters_map.to_s] = filter_map
        new_equation = "#{new_equation}A" unless new_equation.eql?('')
        new_equation = "#{new_equation}#{new_index_in_filters_map}"
        new_index_in_filters_map += 1
      end
      reports_meta[:reportsMeta][0][:nestedFilter][:equation] = new_equation.eql?('') ? existing_equation : "((#{new_equation})A#{existing_equation})"
    rescue => e
      raise e, "Exception in ReportConstructor.reconstruct_nested_filter : #{e}", e.backtrace
    end
  end

  # this fun will update the nested filter indexes to higher indexes and then we will add new filters starting from index 1.
  # vice versa is not working. (Advance filter should be defined later)
  def update_existing_indexes_and_equation(reports_meta, no_of_new_filters)
    Rails.logger.info("\nNumber of filters in view : #{no_of_new_filters}")
    begin
      reports_meta[:reportsMeta][0][:nestedFilter][:filtersMap].keys.each do |old_key|
        new_key = "#{old_key.to_s.to_i + no_of_new_filters}"
        # Rails.logger.info("\n\n\n\n#{new_key}")
        reports_meta[:reportsMeta][0][:nestedFilter][:filtersMap]["#{new_key}"] = reports_meta[:reportsMeta][0][:nestedFilter][:filtersMap].delete old_key
        # Rails.logger.info("\n\n\n\n#{new_key}")
      end
      # Rails.logger.info("\n\n\n\n All indexes updated, now updating equation")
      existing_equation = reports_meta[:reportsMeta][0][:nestedFilter][:equation]
      new_equation = ''
      existing_equation.split('').each do |char|
        ch = numeric?(char) ? "#{char.to_i + no_of_new_filters}" : char
        new_equation = "#{new_equation}#{ch}"
      end
      reports_meta[:reportsMeta][0][:nestedFilter][:equation] = new_equation
    rescue => e
      raise e, "Exception in ReportConstructor.update_existing_indexes_and_equation : #{e}", e.backtrace
    end
  end

  def numeric?(chars)
    chars.match?(/[[:digit:]]/)
  end

  def current_account
    Account.current
  end

  def field_by_name(map, field_name)
    map.each do |field|
      return field if field[:condition].to_s == field_name
      field[:nested_fields].each do |nested_field|
        return field if nested_field[:condition].to_s == field_name
      end
    end
    return nil
  end
end
