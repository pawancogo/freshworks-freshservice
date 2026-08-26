# frozen_string_literal: true

module Export::CustomReports::AttributeMapper
  class TicketAttributeMapper < Export::CustomReports::AttributeMapper::AnalyticsAttributeMapper
    # rubocop:disable MCop/CopDisableFinder, Metrics/AbcSize
    def initialize(init_params = nil)
      super()
      set_account_manager
      @ticket_report_properties = Itil::CustomReports::Ticket::TicketReportProperties.new
      User.find_by(account_id: Account.current.id, user_role: User::USER_TYPE_CODE[:system_user]).make_current
      @ticket_nested_level_fields = Account.current.nested_ticket_fields
      initialize_optional_params(init_params)
    end

    def set_account_manager
      account_managers = Account.current.account_managers
      active_user = account_managers.select { |user| user.active }.first
      if active_user.nil?
        account_managers.first.make_current
        Rails.logger.info("[RD]: No Active Account Manager for acc #{Account.current.id}, marking first non active account manager as current user #{User.current.id}")
      else
        active_user.make_current
      end
    end

    def module_name
      Export::CustomReports::Constants::Ticket::RESOURCE
    end

    def attribute_association(name)
      Export::CustomReports::Constants::Ticket::RESOURCE_MAPPING[name]
    end

    def same_association(association_resource)
      association_resource == module_name
    end

    def association_with_same_resource?(association_label)
      Export::CustomReports::Constants::Ticket::SAME_RESOURCE_ASSOCIATION_ATTRIBUTE.include? association_label
    end

    def fetch_custom_attribute(name)
      return if name.nil?
      field_entry = @ticket_report_properties.custom_fields.find { |x| x[:name].casecmp(name).zero? } || @ticket_nested_level_fields.find { |x| x[:name].casecmp(name).zero? }
      mapping_column_name = nil
      label = nil
      if field_entry.present?
        flex_entry = Account.current.flexifield_def_entries.find(field_entry.flexifield_def_entry_id)
        mapping_column_name = flex_entry.flexifield_name
        label = field_entry.label
      elsif @catalog_item_custom_fields_map.present?
        mapping_field = @catalog_item_custom_fields_map[name]
        if mapping_field.present?
          mapping_column_name = mapping_field[:column_name]
          label = mapping_field[:label]
        elsif @product_fields.present?
          field = @product_fields.find { |x| x[:name].casecmp(name).zero? }
          if field.present?
            mapping_column_name = field[:column_name]
            label = field[:label]
          end
        end
      end
      return "INVALID_FIELD" if mapping_column_name.nil?
      Rails.logger.info("fetch_custom_attribute - mapped custom attribute column is #{mapping_column_name} for name #{name} with label #{label}")
      analytics_resource = fetch_analytic_resource_attribute(mapping_column_name)
      analytics_resource['attributeLabel'] = label
      analytics_resource
    end

    def initialize_optional_params(params)
      begin
        catalog_item_id = params[:catalog_item_id]
        catalog_item = Account.current.catalog_items.find(catalog_item_id)
        @product_fields = Account.current.catalog_item_fields.visible.includes([:nested_fields]).where("item_id=?", catalog_item_id) if params[:fallback_accounts].include?(Account.current.id)
        @catalog_item_custom_fields_map = {}
        catalog_item.formserv_item_fields(false).map do |field|
          @catalog_item_custom_fields_map[field.name] = {}
          @catalog_item_custom_fields_map[field.name][:label] = field.label
          @catalog_item_custom_fields_map[field.name][:column_name] = field.column_name
          unless field.nested_fields.nil?
            field.nested_fields.each do |nested_field|
              @catalog_item_custom_fields_map[nested_field.name] = {}
              @catalog_item_custom_fields_map[nested_field.name][:label] = nested_field.label
              @catalog_item_custom_fields_map[nested_field.name][:column_name] = nested_field.column_name
            end
          end
          unless field.sec_fields.nil?
            field.sec_fields.each do |section_field|
              @catalog_item_custom_fields_map[section_field.name] = {}
              @catalog_item_custom_fields_map[section_field.name][:label] = section_field.label
              @catalog_item_custom_fields_map[section_field.name][:column_name] = section_field.column_name
            end
          end
        end
      rescue => e
        Rails.logger.error("An error occurred while initiating params #{e.inspect} #{e.backtrace.first}")
      end
    end

    # rubocop:enable MCop/CopDisableFinder, Metrics/AbcSize
  end
end
