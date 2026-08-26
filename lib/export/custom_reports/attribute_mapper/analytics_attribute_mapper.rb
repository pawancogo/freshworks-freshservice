# frozen_string_literal: true

module Export::CustomReports::AttributeMapper
  class AnalyticsAttributeMapper
    # rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
    def initialize
      @account_id = Account.current.id
      @resource_attributes = AnalyticsResourceAttributes.instance
    end

    def fetch_attribute_id(name, field_type = nil)
      attribute = fetch_application_attribute(name)
      return attribute unless attribute.nil?
      attribute = fetch_association_attribute(name)
      return attribute unless attribute.nil?
      attribute = fetch_custom_attribute_internal(name, field_type)
      return attribute unless attribute.nil?
      attribute = fetch_analytic_resource_attribute(name)
      attribute.deep_dup
    end

    def fetch_resource_id(module_text = module_name)
      @resource_attributes.fetch_resource_id(module_text)
    end

    protected

    def module_name
      raise 'Not implemented exception'
    end

    def fetch_association_attribute(name)
      return if name.nil?
      attribute = nil
      attribute_association = attribute_association(name.to_sym)
      Rails.logger.info("1 :::: #{attribute_association} ==> #{name}") # TODO for testing only, should be removed later.
      return if attribute_association.nil?
      if same_association(attribute_association[:resource]) and !association_with_same_resource?(attribute_association[:association_label])
        attribute = fetch_analytic_resource_attribute(attribute_association[:label])
      else
        association_list = @resource_attributes.association_attributes(module_name)
        Rails.logger.info("2 :::: #{association_list} ==> #{name}") # TODO for testing only, should be removed later.
        association = association_list.find do |x|
          x['toPhysicalTableName'].casecmp(attribute_association[:resource]).zero? &&
            x['associationLabel'].casecmp(attribute_association[:association_label]).zero?
        end
        Rails.logger.info("3 :::: #{association} ==> #{name}") # TODO for testing only, should be removed later.
        association_module_key = @resource_attributes.fetch_resource_label(association['toResourceId'])
        if association_module_key.blank?
          @resource_attributes.add_resource(association['toResourceId'])
          association_module_key = @resource_attributes.fetch_resource_label(association['toResourceId'])
        end
        Rails.logger.info("4 :::: #{association_module_key} ==> #{name}") # TODO for testing only, should be removed later.
        association_attributes = @resource_attributes.resource_attributes(association_module_key)
        attr = association_attributes.find { |x| x['attributeLabel']&.casecmp(attribute_association[:label])&.zero? || x['physicalColumnName']&.casecmp(name)&.zero? }
        unless attr.nil?
          attribute = attr.deep_dup
          attribute['association_id'] = association['associationId']
          attribute['currentResourceId'] = association['fromResourceId']
        end
      end
      attribute
    end

    def association_with_same_resource?(association_label)
      return false
    end

    def fetch_analytic_resource_attribute(name)
      return if name.nil?
      attributes = @resource_attributes.resource_attributes(module_name)
      attribute = attributes.find do |x|
        x['attributeLabel']&.casecmp(name)&.zero? || x['physicalColumnName']&.casecmp(name)&.zero?
      end
      attribute.nil? ? attribute : attribute.deep_dup
    end

    def fetch_application_attribute(name)
      return if name.nil?
      attributes = @resource_attributes.get_application_attributes
      attribute = attributes.find do |x|
        x['attributeLabel']&.casecmp(name)&.zero? || x['physicalColumnName']&.casecmp(name)&.zero?
      end
      attribute.nil? ? attribute : attribute.deep_dup
    end

    def initialize_optional_params(params)
      raise 'Not implemented exception'
    end

    def fetch_custom_attribute_internal(name, field_type = nil)
      attribute = fetch_custom_attribute(name)
      if attribute == 'INVALID_FIELD'
        if field_type&.starts_with?('custom')
          Rails.logger.info("#{Account.current.id} - ticket Attribute #{name} is not present in product")
          attribute = 'FIELD_MISSING_IN_PRODUCT'
        else
          attribute = nil
        end
      end
      attribute
    end
    # rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  end
end
