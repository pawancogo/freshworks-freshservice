# frozen_string_literal: true

class Export::CustomReports::RequestObjects::NestedFilter < Blueprinter::Base
  OPERATOR_MAP = Export::CustomReports::Constants::Operator::MAP

  view :custom_report do
    field :requestResource do |_filter, _options|
      nil
    end

    field :resource do |_filter, _options|
      nil
    end

    field :filtersMap do |filters, options|
      filter_map = {}
      attribute_handler = options["attribute_handler_#{filters[:module_name]}"]
      @filters = filters[:filter_hash].dup
      @filters.each_with_index do |filter, index|
        @filters.insert(index + 1, *filter[:nested_fields]) if filter[:nested_fields].present?
        current_filter = "#{index + 1}"
        attribute = attribute_handler.fetch_attribute_id(filter[:name])
        operator = filter[:operator].to_sym
        filter_map[current_filter] = {
          attribute: {
            id: attribute['attributeId'],
            label: nil,
            dataType: nil,
            attributeTypeValue: nil,
            measureUnit: nil,
            resource: nil,
            association: nil,
            unitType: nil,
            fetchCustom: false,
            belongsTo: nil,
            parentAttributeId: nil,
            derivedFilterAttributes: nil,
            type: nil,
            dependantAttributeIds: nil,
            defaultDateAttribute: nil,
            isHistoricOrTimeSpent: false,
            formula: nil,
            function: nil,
            physicalAttribute: nil,
            functions: nil,
            description: nil,
            dynamicFiltersSupported: nil,
            oneToManyCol: false,
            filterMandatory: false,
            dependant: false,
            enumerated: false,
            searchEnabled: false,
            userDefined: false
          },
          operator: OPERATOR_MAP[operator][:name],
          filterType: nil,
          restricted: false,
          global: false
        }
        unless operator.eql?(:is_any) || operator.eql?(:is_not_empty)
          filter_map[current_filter].merge!(
            filterValue: {
              type: OPERATOR_MAP[operator][:type]
            })
          if [:date_range, :on_date].include?(operator)
            date_arr = filter[:value].split(' - ')
            filter_map[current_filter][:filterValue][:fromValue] = date_arr.first
            filter_map[current_filter][:filterValue][:toValue] = date_arr.second
          else
            filter_map[current_filter][:filterValue][:value] = options[:transformation_helper].transformed_filter_value(filter[:value], attribute['dataType'], OPERATOR_MAP[operator][:type].eql?('LIST'))
          end
          filter_map[current_filter][:filterValue][:unit] = filter[:unit] if filter[:unit].present?
        else
          filter_map[current_filter].merge!(filterValue: nil)
        end
        filter_map[current_filter].merge!("association": attribute['association_id'].present? ? { '1': { id: attribute['association_id'] } } : nil)
      end
      filter_map
    end

    field :equation do |filters, _options|
      Export::CustomReports::Helpers::FilterHelper.new(filters[:module_name]).generate_equation(filters[:filter_hash].dup)
    end

    field :nestedFilterModule do |_filter, _options|
      'REPORT'
    end

    field :updatable do
      true
    end

    field :empty do
      false
    end
  end

  view :default_view do
    field :requestResource do |_filter, _options|
      nil
    end

    field :resource do |_filter, _options|
      nil
    end

    field :filtersMap do |filters, options|
    end

    field :equation do |filters, _options|
    end

    field :nestedFilterModule do |_filter, _options|
      'REPORT'
    end

    field :updatable do
      true
    end

    field :empty do
      false
    end
  end
end
