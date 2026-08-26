# frozen_string_literal: true
module Itil
  module PersonalisedViewHelper
    include MspContentChange

    def headers_response
      headers = []
      fetch_all_fields.each do |field|
        headers << header_field(field)
      end
      headers
    end

    def header_field(field)
      hsh = {
        name: field[:name],
        position: field[:position],
        nested: field[:nested],
        selected: field[:selected],
        fixed: field[:fixed],
        field_type: field[:field_type],
        date_only: field[:date_only],
        frozen: field[:frozen] || false,
        label: get_label_name(field),
        include: field[:association],
        default: field[:default] || false,
        key: field[:key]
      }
      hsh[:is_sortable], hsh[:sort_key] = field[:is_sortable] || false, field[:sort_key] if %w(change release).include?(cname)
      hsh
    end

    def get_label_name(field)
      ItilMspHashLocaleExtractor.extract(:label, field, nil, i18n_path: "#{cname}_fields.fields", column: :label, locale_options: { default: field[:label] })
    end

    def fetch_all_fields
      personalised_columns_view = controller.send('load_personalised_columns')
      header_fields = []
      @selected_columns = personalised_columns_view ? personalised_columns_view.data_set['columns'].symbolize_keys! : {}
      @frozen_columns = personalised_columns_view ? personalised_columns_view.data_set['frozen_columns'] : nil
      header_fields.concat(format_fields("::Itil::Api#{cname.camelize}Constants".constantize.send("#{cname}_table_ui_columns")))
      header_fields.concat(format_fields("::Itil::Api#{cname.camelize}Constants".constantize.send(:workload_table_ui_columns))) if Account.current.workload_management_enabled?
      fetch_position_and_selected(header_fields) if personalised_columns_view
      if %w(change release).include?(cname)
        header_fields.concat(list_enhancement_fields)
        header_fields.concat(due_by_field) if cname.eql?('change') && Account.current.change_sla_policy_enabled?
      end
      header_fields.concat(fetch_category_fields) if Account.current.features_included?(:default_category)
      header_fields + fetch_cust_fields
    end

    def format_fields(arr_hash)
      arr_hash.map { |c| c.select { |key, _| ::Ticket::ApiTicketConstants::TABLE_UI_FIELDS.include?(key) } }
    end

    def fetch_position_and_selected(header_fields)
      header_fields.map! do |column|
        position = @selected_columns[column[:name]]
        column[:position] = position
        column[:selected] =  (column[:fixed] || !!position)
        column[:frozen] = frozen_field?(column[:name])
        column
      end
    end

    def fetch_category_fields
      [::Ticket::ApiTicketConstants.category_fields.each_with_object({}) do |field, res|
        position = @selected_columns[field[:name]]
        if field[:name] == :category
          category_hash = get_category_hash(field, position)
          res.merge!(category_hash)
          next
        end
        res[:nested] ||= []
        res[:selected_child_position] = position if position
        nf_hash = get_category_hash(field, position, true)
        res[:nested] << nf_hash
      end]
    end

    def get_category_hash(field, position, nested_field = false)
      hsh = {
        name: field[:name],
        label: nested_field ? ItilMspHashLocaleExtractor.extract(:label, field, nil, i18n_path: "#{cname}_fields.fields", column: :label, locale_options: { default: field[:label] }) : field[:label],
        selected: !!position,
        position: position,
        frozen: frozen_field?(field[:name]),
        key: field[:name]
      }
      hsh[:default] = field[:default] unless nested_field
      hsh[:is_sortable], hsh[:sort_key] = true, hsh[:name] if %w(change release).include?(cname)
      hsh
    end

    def fetch_cust_fields
      table_custom_fields.each_with_object([]) do |field, res|
        position = @selected_columns[field.name.to_sym]
        h = get_custom_field_hash(field, position)
        h[:date_only] = true if field.field_type.to_sym == :custom_date && field.date_only?
        fetch_nested_custom_field(h, field) if field.nested_field?
        res << h
      end
    end

    def get_custom_field_hash(field, position)
      {
        name: field.name,
        label: field.label,
        selected: !!position,
        position: position,
        field_type: field.field_type,
        custom: true,
        frozen: frozen_field?(field.name),
        key: "custom_fields.#{field.field_display_name}"
      }
    end

    def fetch_nested_custom_field(hsh, field)
      field.safe_send(:nested_fields).each do |nf|
        hsh[:nested] ||= []
        position = @selected_columns[nf.name.to_sym]
        selected = !!position
        hsh[:selected_child_position] = position if selected
        nf_hash = {
          name: nf.name,
          label: (nf.label ? CustomTranslate.label(nf.label) : nf.label),
          selected: selected,
          position: position,
          frozen: frozen_field?(nf.name),
          key: "custom_fields.#{nf.field_display_name}"
        }
        hsh[:nested] << nf_hash
      end
    end

    def list_enhancement_fields
      format_fields("::Itil::Api#{cname.camelcase}Constants".constantize.send("#{cname}_filters_v2_columns"))
    end

    def due_by_field
      format_fields(::Itil::ApiChangeConstants.due_by_table_ui_columns)
    end

    def table_custom_fields
      workspace = fetch_workspace
      workspace.send("#{cname}_fields_from_cache").select { |field| !field.is_default_field? && field.field_type != 'custom_paragraph' }
    end

    def fetch_workspace
      params = (defined?(params) && !params.nil?) ? params : {workspace_id: Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id}
      if Workspace.multi_workspace_mode?
        Account.current.workspaces_from_cache_by_display_ids.fetch(params[:workspace_id].to_i, Account.current.workspaces_from_cache_by_display_ids[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
      elsif Workspace.single_workspace_mode
        Account.current.workspaces_from_cache_by_display_ids.fetch(params[:workspace_id].to_i, Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id])
      else
        Account.current
      end
    end

    def frozen_field?(column)
      @frozen_columns.nil? ? false : @frozen_columns.include?(column.to_s)
    end
  end
end
