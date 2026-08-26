# frozen_string_literal: true
module OffboardingTickets
  module OffboardingVisibleFieldsHelper
    include Support::EmployeeOffboardingHelper
    include Offboarding::Constants
    # Asset specific methods
    def build_asset_field_data(asset = nil, mapping_data, default_field)
      field_hash = []
      check_list_entry = field_mapping(mapping_data, @account.offboarding_asset_form)
      return if check_list_entry.blank? && default_field.blank?
      # check for intersected asset fields & intersected common asset fields
      asset_data_list = asset&.id ? @assets_form_data[asset.id.to_s] : @assets_form_data['common_fields']
      asset_data_list.each do |asset_data|
        process_asset_fields(asset_data.deep_symbolize_keys, check_list_entry, field_hash, default_field)
      end
      field_hash
    end

    def process_asset_fields(asset_data, check_list_entry, field_hash, default_field)
      if asset_data[:options_meta].present?
        format_section_fields(asset_data, check_list_entry, field_hash, default_field)
      else
        data = get_field(asset_data)
        field_hash << data if get_handled_data(data, default_field, check_list_entry)
      end
    end

    def process_mapped_asset_data(check_list_entry, pred_tkt_id, form_field_data)
      @mapped_assets_form_data[check_list_entry.id].map do |group_id, assets|
        handle_mapped_asset_data(assets, group_id, check_list_entry, pred_tkt_id, form_field_data)
      end
    end

    def handle_mapped_asset_data(assets, group_id, check_list_entry, pred_tkt_id, form_field_data)
      options = { group_id: group_id, ws_id: assets.first.values.dig(0, :workspace_id) }
      ticket = save_assoc_ticket(check_list_entry, pred_tkt_id, form_field_data, options)
      merged_assets = assets.reduce({}, :merge)
      asset_ids = merged_assets.keys.map(&:to_s).map(&:to_i)
      associate_assets(ticket, asset_ids)
    end

    # Sw specific methods

    def build_sw_field_data(software = nil, mapping_data, default_field)
      field_hash = []
      check_list_entry = field_mapping(mapping_data, @account.offboarding_software_form)
      return if check_list_entry.blank? && default_field.blank?
      sw_data_list = software&.id ? @software_form_data[software.id.to_s] : @software_form_data['common_fields']
      sw_data_list.each do |sw_data|
        process_sw_fields(sw_data.deep_symbolize_keys, check_list_entry, field_hash, default_field)
      end
      field_hash
    end

    def process_sw_fields(sw_data, check_list_entry, field_hash, default_field)
      if sw_data[:options_meta].present?
        format_section_fields(sw_data, check_list_entry, field_hash, default_field)
      else
        data = get_field(sw_data)
        field_hash << data if get_handled_data(data, default_field, check_list_entry)
      end
    end

    def process_mapped_sw_data(sw_form_data, sw_filtered_list, check_list_entry, pred_tkt_id, form_field_data)
      sw_form_data.map do |sw_id, _form_data|
        next unless validate_sw_filtered_list(sw_filtered_list, sw_id)
        save_assoc_ticket(check_list_entry, pred_tkt_id, form_field_data, { software_name: sw_filtered_list[sw_id.to_i].name, sw_id: sw_id.to_i})
        sw_form_data.delete(sw_id)
      end
    end

    def get_other_software_data(check_list_entry, sw_id)
      sw_data = {}
      sw_common_fields = @sw_visible_data[check_list_entry.id.to_i]&.dig('common_fields')
      sw_data[sw_id] = @offboarding_request.software_enabled? ? @sw_visible_data[check_list_entry.id.to_i].dig(sw_id) : @mapped_sw_form_data[check_list_entry.id.to_i].dig(sw_id)
      sw_data['common_fields'] = sw_common_fields if sw_common_fields.present? && @offboarding_request.software_enabled?
      sw_data
    end

    def get_asset_data(check_list_entry, ticket_group_id)
      mapped_data = @mapped_assets_form_data.fetch(check_list_entry.id, {})
      asset_data = ticket_group_id.present? ? mapped_data.dig(ticket_group_id.to_s) : mapped_data['0']
      asset_data = asset_data ? {'assets_form_data': asset_data} : []
      (@offboarding_request.asset_enabled? && !check_list_entry.asset_template?) ? fetch_visible_data(check_list_entry, @asset_visible_data, check_list_entry.asset_template?) : asset_data
    end

    # Common Methods for Asset & Sw

    def field_mapping(mapping_data, form)
      return {} if mapping_data.blank?
      needed_info = {}
      mapping_data.each do |field|
        val = field.split('.')
        (needed_info[val[0].to_i] ||= []) << val[1]
      end
      needed_info[active_second_stakeholder_id(form)]
    end

    def format_section_fields(field_data, check_list_entry, field_hash, default_field)
      field_data_hash = retrieve_field_data(field_data, default_field, check_list_entry) # To store field hash if it's mapped field or template type is asset. For non - default pls make sure asset_id is updated with field_id
      field_data[:options_meta].each do |section_field|
        handle_transfer_ownership(section_field, field_data_hash, default_field)
        if check_list_entry&.include?(section_field[:id]) || dependent_field?(field_data, field_data_hash)
          visible_section_fields(section_field, field_data_hash, check_list_entry) if field_data_hash.present?
          field_hash << section_field if field_data_hash.blank?
        end
      end
      field_hash << field_data_hash if field_data_hash.present?
    end

    def retrieve_field_data(field_data, default_field, check_list_entry) # visible field data excluding options meta
      field_data = field_data.reject { |key, _| key == :options_meta }
      return (check_list_entry&.include?(get_field(field_data)[:id]) || default_field) ? field_data : []
    end

    def handle_transfer_ownership(section_field, field_data_hash, default_field)
      return unless section_field[:name].eql?('cf_transfer_ownership_to') && default_field
      visible_section_fields(section_field, field_data_hash)
    end

    def visible_section_fields(section_field, field_data_hash, check_list_entry = {})
      field_data_hash[:options_meta] ||= []
      if dependent_field?(section_field, field_data_hash)
        process_dependent_field(section_field, field_data_hash)
      else
        section_field = processed_field(section_field)
        field_data_hash[:options_meta] << section_field
      end
    end

    def fetch_visible_data(check_list_entry, data_source, spl_tkt_temp)
      data_source&.[](check_list_entry.id) || {}
    end

    # Build Initiator Visible Field Data
    def build_field_data_hash (check_list_entry, form_field_data)
      # Process looks complicated as the actor id is saved in a different column in onboarding_data table
      # and is concatenated to the field id in form_templates. This can be re-checked.
      field_hash, needed_info = [], {}
      check_list_entry.template_data[:field_data].each do |field|
        val = field.split('.')
        (needed_info[val[0].to_i] ||= []) << val[1]
      end
      needed_info.keys.each do |actor|
        actor_data = form_field_data[actor]
        if actor_data.present?
          needed_info[actor].each do |actor_field|
            field_hash << actor_data[actor_field].symbolize_keys if actor_data[actor_field]
          end
        end
      end
      field_hash
    end

    def fetch_default_field(fields)
      fields.find do |field|
        Offboarding::Constants.default_field_names.include?(field.name)
      end
    end

    def get_handled_data(data, default_field, check_list_entry)
      (default_field && non_editable_field(data[:name])) || check_list_entry&.include?(data[:id])
    end

    # Validate Checklist for Initiator Visible Data
    def validate_checklist? (template)
      @init_form_fields = @offboarding_form.form_data[:fields].keys if @offboarding_form.present?
      if template.get_field_data.present?
        valid_fields_in_form = template.get_field_data & @init_form_fields
        template.template_data[:custom_data][:fields] = valid_fields_in_form
      end
      true
    end

    def get_field(field_data)
      non_editable_field(field_data[:name]) ? field_data : processed_field(field_data)
    end

    def process_dependent_field(section_field, field_data_hash)
      field_data_hash[:options_meta] << section_field.reject { |key, _| key == :options_meta }
      section_field[:options_meta].each do |option|
        field_data_hash[:options_meta] << option
      end
    end

    def dependent_field?(field_data, field_data_hash)
      return false unless field_data[:options].eql?('dependent')
      !non_editable_field(field_data[:name]) && field_data_hash.present? && ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown].eql?(field_data[:type])
    end

    def non_editable_field(field_name)
      [ASSET_SELECT_ACTION_FIELD, SOFTWARE_SELECT_ACTION_FIELD].include?(field_name)
    end

    # Process Fields
    def processed_field(field)
      field_data = offboarding_field_data([field], {lookup_usr_resp_with_email: true}).first
      field_data[:id] = field[:id]
      field_data
    end
  end
end
