module Cmdb::ItemsHelper

    include Itil::ItilHelperMethods
    include Cmdb::LocationsHelper
    include Cmdb::CmdbHelper
    include Cmdb::ComponentsHelper
    include Asset::CommonHandler
    include Asset::SanitizerHelper
    include Cmdb::CiTypesHelper
    include Asset::AssetFilterMethods
    include Marketplace::ApiHelper
    include Asset::RelMapHelper
    include Cmdb::AssetPricingHelper

    CMDB_ITEMS_TAB_WHITELIST = ["#relationships", "#requests", "#contracts", "#activities", "#overview", "#software", "#component", "#virtual_machines", "#expenses", "#purchase_orders", "#assignment_history"]

    def construct_fields(field_obj,depth,ci_type_label,field_value=nil)
      automate_id = get_automate_id(ci_type_label,field_obj.label)
      error_refresh = [:create, :update].include?(@action)
      field_value = get_field_value(field_obj, error_refresh) if @config_item
      object_name = ci_type_label=="default_fields" ? "cmdb_config_item" :  "cmdb_config_item#{'[level_field_attributes]'}"
      element_class   = " "
      element_class = " #{@bulk_update_form ? 'bulk_required' : 'required'} " if field_obj.required
      field_obj.label = " #{field_obj.label} (#{@currency_symbol})" if field_obj.label == "Cost"
      label = label_tag (ci_type_label == 'default_fields') ? "cmdb_config_item_#{field_obj.field_name}" : "cmdb_ci_level_#{depth.to_s}_field_#{field_obj.field_name}", (field_obj.required && !@bulk_update_form) ? required_star(RailsFullSanitizer.sanitize(field_obj.label)) : RailsFullSanitizer.sanitize(field_obj.label)
      label = construct_bulk_update_checkbox(field_obj) + label if @bulk_update_form
      label_input = ""
      case field_obj.dom_type
        when "text" then
          label_input = label + text_field(object_name,field_obj.field_name, :class =>"field #{element_class}" , :value => field_value, :automate => automate_id )
          element = content_tag(:span, label_input, :class => "span6")
        when "number","integer","bigint" then
          if(field_obj.field_type == "default_warranty")
            label_input = content_tag(:span, select("warranty","years", (1..10).collect { |val| [val,val] },{:include_blank => "0",selected: field_value ? field_value/12 : nil},{:name => "warranty_years" ,:class => "select2 warranty_validity year field", :automate => "#{automate_id}_years"}), :class => "years_container") + content_tag(:span, I18n.t('cmdb.items.new.years_label'), :class => "duration_container") + content_tag(:span, select("warranty","months", (1..11).collect { |val| [val,val] },{include_blank: "0",selected: field_value ? field_value%12 : nil }, {:name => "warranty_months" ,:class => "select2 field months", :automate => "#{automate_id}_months"}), :class => "months_container") + content_tag(:span, I18n.t('cmdb.items.new.months_label'), :class => "duration_container")
            label_input = label + content_tag(:div, label_input, :class => "clearfix")
            label_input += hidden_field_tag(object_name+field_obj.field_name, nil, { :class => "field" })
            element = content_tag(:span, label_input, :class => "span6")
          elsif(field_obj.field_type == "default_license_validity")
            label_input = content_tag(:span, select("validity","years", (1..10).collect { |val| [val,val] },{:include_blank => "0",selected: field_value ? field_value/12 : nil},{:name => "validity_years" ,:class => "select2 warranty_validity year field", :automate => "#{automate_id}_years"}), :class => "years_container") + content_tag(:span, "Years", :class => "duration_container") + content_tag(:span, select("validity","months", (1..11).collect { |val| [val,val] },{include_blank: "0",selected: field_value ? field_value%12 : nil }, {:name => "validity_months" ,:class => "select2 field months", :automate => "#{automate_id}_months"}), :class => "months_container") + content_tag(:span, "Months", :class => "duration_container")
            label_input = label + content_tag(:div, label_input, :class => "clearfix")
            label_input += hidden_field_tag(object_name+field_obj.field_name, nil, { :class => "field" })
            element = content_tag(:span, label_input, :class => "span6")
          elsif  ["default_cost","default_cloud_cost"].include? field_obj.field_type
            label_input = label + text_field(object_name,field_obj.field_name, :value => number_with_precision(field_value, :precision => 2), :class => "cost decimal field #{element_class}" , :automate => automate_id ) 
            label_input = content_tag(:span, label_input, :class => "span6")
            element = content_tag(:span, label_input, :class => "span6")

          else
            label_input = label + text_field(object_name,field_obj.field_name, :value => field_value, :class => "#{element_class} #{field_obj.dom_type=='number' ? 'decimal' : 'number'} field", :automate => automate_id  ) 
            label_input = content_tag(:span, label_input, :class => "span6")
            element = content_tag(:span, label_input, :class => "span6")
          end
        when "date_only" then # Added for Associating EOL to Product Catalog
          label_input = label + content_tag(:div, construct_clear_option(field_value) + text_field(object_name, "#{field_obj.field_name}", class: "datepair date field  default-asset-eol #{element_class} ", automate: "#{automate_id}_date" , placeholder: placeholder_format, value: account_date_format(field_value, 'date')), class: 'date_time_box' )
          element = content_tag(:span, label_input, class: "span6")
        when "date" then
          if field_obj.field_type == "default_acquisition_date"
            css_class = "acquisition install_acquisition"
          elsif field_obj.field_type == "default_warranty_expiry_date"
            css_class = "expiry expiry_license"
          elsif field_obj.field_type == "default_installation_date"
            css_class = "software_installation install_acquisition"
          elsif field_obj.field_type == "default_license_expiry_date"
            css_class = "software_expiry expiry_license"
          end
          unless field_obj.field_type.eql?("custom_date")
            element_class += " itil_default_date"
          end
          label_input = label + content_tag(:div, construct_clear_option(field_value) + text_field(object_name, "#{field_obj.field_name}_date", class: "datepair date field #{element_class} #{css_class}", automate: "#{automate_id}_date" , placeholder: placeholder_format, value: account_date_format(field_value, 'date')) +
              text_field(object_name, "#{field_obj.field_name}_time", class: "datepair time field #{element_class}", automate: "#{automate_id}_time", placeholder: 'HH:MM', value: account_date_format(field_value, 'time') ), class: 'date_time_box'  )
          element = content_tag(:span, label_input, :class => "span6")
        when "dropdown" then
          case field_obj.field_type
            when "default_vendor"
              label_input = ( current_user.privilege?(:manage_configuration_settings) && !@list_product_vendors && !@bulk_update_form ) ? (label + link_to(t('cmdb.items.new.add_new_link'), "#",{:id=> "new_vendor", :title => I18n.t('cmdb.items.new.vendor_new_label'), :class => "pull-right ficon-plus-0 lightgrey itil-add-link","style" => "padding-bottom: 0 !important;","data-target" => "#add_vendor","data-submit-label" => t('create'),"data-close-label" => I18n.t('cmdb.items.new.close_label'),:rel => "freshdialog", "data-classes" => "side-modal"})) : label
              if Account.current.itam_vendor_component?
                label_input = label_input + construct_vendors(object_name, field_obj, automate_id, field_value, element_class)
              else
                vendors_list = "<option></option>".html_safe
                if @config_item
                  vendors_list << construct_options_tag(current_account.itil_vendors, field_value)
                elsif @list_product_vendors
                  vendors_list << construct_options_tag(@list_product_vendors, nil)
                end
                label_input = label_input + select(object_name, field_obj.field_name, vendors_list, { selected: field_value }, { class: "vendor select2 field #{element_class}", style: 'width:100%', placeholder: I18n.t('catalog.category.item.choose'), automate: automate_id})
              end
            when 'default_region'
              label_input = Account.current.itam_dynamic_dropdown? ? build_dropdown_label_input(label, object_name, field_obj, field_value, element_class, automate_id) : label + construct_region(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_cd_availability_zone'
              label_input = Account.current.itam_dynamic_dropdown? ? build_dropdown_label_input(label, object_name, field_obj, field_value, element_class, automate_id) : label + construct_availability_zone(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_provider_type'
              label_input = label + construct_provider_type(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_cd_instance_type'
              label_input = Account.current.itam_dynamic_dropdown? ? build_dropdown_label_input(label, object_name, field_obj, field_value, element_class, automate_id) : label + construct_instance_type(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_key_pair_state'
            label_input = label + construct_key_pair_state(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_subscription_state'
              label_input = label + construct_subscription_state(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_ag_sku_name'
              label_input = label + construct_ag_sku_name(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_ag_sku_tier'
              label_input = label + construct_ag_sku_tier(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_ag_provisioning_state'
              label_input = label + construct_ag_provisioning_state(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_operational_state'
              label_input = label + construct_operational_state(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_datastore_type'
              label_input = label + construct_datastore_type(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_database_class'
              label_input = label + construct_database_class(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_database_status'
            label_input = label + construct_database_status(object_name, field_obj, automate_id, field_value, element_class)
            when "default_product"
              label_input = current_user.privilege?(:manage_configuration_settings) && !@bulk_update_form ? (label + link_to(t('cmdb.items.new.add_new_link'), "#",{:id=> "new_product", :title => I18n.t('cmdb.items.new.add_product_label'), :class => "pull-right ficon-plus-0 lightgrey itil-add-link required","style" => "padding-bottom: 0 !important;","data-target" => "#add_product","data-submit-label" => t('create'),"data-close-label" => I18n.t('cmdb.items.new.close_label'),:rel => "freshdialog"})) : label
              label_input = label_input + construct_products(object_name, field_obj, automate_id, field_value)
            when "default_installed_machine"
              label_input = label + construct_installed_on(object_name,field_obj,automate_id,field_value,element_class)
            when "default_domain"
              label_input = label + construct_domains(object_name,field_obj,automate_id,field_value,element_class)
            when "default_asset_state"
              label_input = label + construct_asset(object_name,field_obj,automate_id,field_value,element_class)
            when "default_aws_account"
              label_input = label + construct_aws_accounts(object_name,field_obj,automate_id,field_value,element_class)
            when "default_aws_region"
              label_input = label + construct_aws_regions(object_name,field_obj,automate_id,field_value,element_class)
            when "default_location"
              label_input = label + construct_locations(object_name,field_obj,automate_id,field_value,element_class)
            when "default_department"
              label_input = label + construct_departments(object_name,field_obj,automate_id,field_value,element_class)
            when "default_group"
              label_input = label + construct_groups(object_name,field_obj,automate_id,field_value,element_class)
            when "default_managed_by"
              label_input = label + construct_agents(object_name,field_obj,automate_id,field_value,element_class)
            when "default_used_by"
              label_input = label + construct_users(object_name,field_obj,automate_id,field_value,element_class)
            when "default_impact"
              label_input = label + construct_impact(object_name,field_obj,automate_id,field_value,element_class)  
            when 'default_health'
              label_input = label + construct_health(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_compute_type'
              label_input = label + construct_compute_type(object_name, field_obj, automate_id, field_value, element_class)
          when 'default_physical_subtype'
              label_input = Account.current.itam_dynamic_dropdown? ? build_dropdown_label_input(label, object_name, field_obj, field_value, element_class, automate_id) : label + construct_physical_subtype(object_name, field_obj, automate_id, field_value, element_class)
            when 'default_virtual_subtype'
              label_input = label + construct_virtual_subtype(object_name, field_obj, automate_id, field_value, element_class)
            when "custom_lookup"
              value_to_show = get_value_by_lookup_field(field_obj, field_value)&.dig(:value)
              label_input = label + construct_lookup_field(object_name, field_obj, automate_id, field_value, element_class, value_to_show)
            else
              label_input = build_dropdown_label_input(label, object_name, field_obj, field_value, element_class, automate_id)
            end
            element = content_tag(:span, label_input, :class => "span6")
        when "checkbox" then
            label_input = check_box(object_name, field_obj.field_name, :class => "field #{element_class}",:checked => field_value,:automate => automate_id ) + label
            element = content_tag(:span, label_input, :class => "span6")
        when "dropdown_blank" then
          label_input = label + nested_field_tag(object_name, field_obj.field_name, field_obj, {:include_blank => "...", :selected => field_value}, {:class => "select2 field #{element_class} nested_field",:automate => automate_id}, field_value)
          element = content_tag(:span, label_input, :class => "span6")
        when "paragraph" then
          element = label + text_area(object_name, field_obj.field_name, :class => "field #{element_class}", :value => field_value, :rows => 5,:automate => automate_id)
        end
        element
    end

    def build_dropdown_label_input(label, object_name, field_obj, field_value, element_class, automate_id)
      label + select(object_name, field_obj.field_name, field_obj.html_unescaped_choices, { include_blank: '...', selected: field_value }, { class: "select2 field #{element_class}", style: 'width:100%', placeholder: '-- Choose --', automate: automate_id })
    end

    def get_depreciation
      field_value = @config_item.depreciation_id if @config_item
      select("cmdb_config_item", "depreciation_id", "<option value=''>...</option>".html_safe << construct_options_tag(current_account.cmdb_depreciations,field_value), {:selected => field_value},{:class => "depreciation select2 ", :style => 'width:100%', :placeholder => '-- Choose --'})
    end
 
    def get_salvage
      number_with_precision(@config_item.salvage, :precision => 2) if @config_item
    end

    def get_expense_options
      @expense.is_purchase_cost? ? Cmdb::Expense.expense_options : Cmdb::Expense.ui_form_options
    end

    def get_automate_id ci_type_label, field_name
      "#{ci_type_label}_#{field_name}"
    end

    def construct_vendors(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      render(partial: "itil/vendors_dropdown", locals: {
        field_name: "#{object_name}[#{field_obj.name}]",
        field_id: "#{field_obj.name}",
        class_names: "vendor field #{element_class} w100",
        selected_vendor_id: field_value,
        placeholder_value: I18n.t('lookup_fields.placeholders.input_placeholder'),
        automate_id: automate_id,
        no_match_text:  I18n.t('lookup_fields.placeholders.no_data_found'),
      })
    end

    def nested_field_tag(_name, _fieldname, _field, _opt = {}, _htmlopts = {}, _field_values = {}, in_portal = false)
      _category = select(_name, _fieldname, _field.html_unescaped_choices, _opt, _htmlopts)
      _javascript_opts = {
        :data_tree => _field.nested_choices,
        :initValues => _field_values,
        :disable_children => false
      }.merge!(_opt)
      _field.nested_levels.each do |l|
        unless l[:deleted]
          _javascript_opts[(l[:level] == 2) ? :subcategory_id : :item_id] = (_name +"_"+ l[:name]).gsub('[','_').gsub(']','')
          _category += content_tag :div, content_tag(:label, (l[(!in_portal)? :label : :label_in_portal]).html_safe) + select(_name, l[:name], [], _opt, _htmlopts), :class => "level_#{l[:level]}"
        end
      end
      (_category + javascript_tag("jQuery('##{(_name +"_"+ _fieldname).gsub('[','_').gsub(']','')}').nested_select_tag(#{_javascript_opts.to_json});")).html_safe
    end

    def construct_domains(object_name,field_obj,automate_id,field_value=nil,element_class='')
      select(object_name, field_obj.field_name, "<option></option>".html_safe << construct_options_tag(current_account.domains, field_value), {:selected => field_value},{:class => "select2 field #{element_class}", :style => 'width:100%',:placeholder => '-- Choose --',:automate => automate_id})
    end

    def construct_aws_accounts(object_name,field_obj,automate_id,field_value=nil,element_class='')
      select(object_name, field_obj.field_name, "<option></option>".html_safe << construct_options_tag(current_account.aws_accounts, field_value), {:selected => field_value},{:class => "select2 field #{element_class}", :style => 'width:100%',:placeholder => '-- Choose --',:automate => automate_id})
    end

    def construct_aws_regions(object_name,field_obj,automate_id,field_value=nil,element_class='')
      select(object_name, field_obj.field_name, "<option></option>".html_safe << construct_region_options_tag(Itil::AwsConstants::REGION_NAMES_BY_ID.invert, field_value), {:selected => field_value},{:class => "select2 field #{element_class}", :style => 'width:100%',:placeholder => '-- Choose --',:automate => automate_id})
    end

    #For Add New CI, Edit CI page
    def construct_asset(object_name,field_obj,automate_id,field_value=nil,element_class='')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe<<options_for_select(Cmdb::CiTypeFieldValues.fetch_ci_asset_states(current_account, @config_item), field_value), {:selected => field_value},{:class => "select2 field #{element_class}", :style => 'width:100%',:automate => automate_id})
    end

    def construct_health(object_name, field_obj, automate_id, field_value, element_class = '')
      field_value = field_value || Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational]
      select_options = Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY.map { |k, v| [I18n.t("ci_type_fields.health.#{v}"), k] }
      select(object_name, field_obj.field_name, options_for_select(select_options, field_value), { selected: field_value }, { class: "select2 field #{element_class}", style: 'width:100%', automate: automate_id })
    end

    def construct_installed_on(object_name,field_obj,automate_id,field_value=nil,element_class='')
      config_items = current_account.ci_types.computer.fetch_subtree_ci_items
      select(object_name, field_obj.field_name, config_items.to_a.flatten.collect { |ci| [ci.name, ci.id] }, {include_blank: '...', selected: field_value}, {class: 'select2 field #{element_class}', style: 'width:100%', automate: automate_id})
    end

    def construct_options_tag(options, selected)
      options_for_select(options.collect { |p| [p.name,p.id] }, selected)
    end

    def construct_ci_options_tag(obj_array, selected)
      options_for_select(obj_array.collect { |p| [p.label,p.id] }, selected)
      # get_select_options(obj_array,selected)
    end

    def construct_region_options_tag(options,selected)
      options_for_select(options, selected)
    end

    def construct_bulk_update_checkbox(field=nil)
      if @root_changed && field.present?
        check_and_freeze = field.required || (@group_fields_info[:pv_group].has_key?(field.field_type.to_sym) && @group_fields_info[:pv_group][:found_required]) || (@group_fields_info[@group_hash_key].try(:has_key?, field.field_type.to_sym) && @group_fields_info[@group_hash_key][:found_required])
        check_box_tag('', '', check_and_freeze, {:class => "inline update-check-for-fields"}.merge(check_and_freeze ? {:disabled => ''} : {}))
      else
        check_box_tag('', '', false, :class => "inline update-check-for-fields")
      end
    end

    def construct_locations(object_name,field_obj,automate_id,field_value=nil,element_class='')
      render(partial: "itil/location_dropdown", locals: {
        field_name: "cmdb_config_item[location_id]",
        class_names: "select2 field #{element_class} w100",
        selected_location_id: field_value
      })
    end

    def construct_lookup_field(object_name, field_obj, automate_id, field_value = nil, element_class = '', value_to_show = '')
      render(partial: "itil/custom_lookup", locals: {
        field_name: "#{object_name}[#{field_obj.name}]",
        field_id: "#{field_obj.name}",
        class_names: "field #{element_class} w100",
        lookup_url: field_obj.lookup_config_base_url,
        no_match_text:  I18n.t('lookup_fields.placeholders.no_data_found'),
        placeholder_value: I18n.t('lookup_fields.placeholders.input_placeholder'),
        selected_values: (field_value.present? ? { id: field_value, value: value_to_show } : {}).to_json
      })
    end

    def construct_products(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      render(partial: "itil/products_dropdown", locals: {
        field_name: "#{object_name}[#{field_obj.name}]",
        field_id: "#{field_obj.name}",
        class_names: "#{@bulk_update_form ? 'bulk_required' : 'required'} #{element_class} field w100",
        selected_product_id: field_value,
        placeholder_value: I18n.t('lookup_fields.placeholders.input_placeholder'),
        automate_id: automate_id,
        no_match_text:  I18n.t('lookup_fields.placeholders.no_data_found'),
      })
    end

    def construct_departments(object_name,field_obj,automate_id,field_value=nil,element_class='')
      select(object_name, field_obj.column_name, "<option value>...</option>".html_safe << options_for_select(current_account.departments.map { |d| [CGI.unescapeHTML(d[:name]), d[:id]] }.to_h, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_department_id", style: 'width:100%', automate: automate_id})
    end

    def construct_groups(object_name,field_obj,automate_id,field_value=nil,element_class='')
      select(object_name, field_obj.column_name, options_for_select(current_account.groups_from_cache.collect{ |d| [d[:name],d[:id]] }.to_h, field_value), {:include_blank => "...", :selected => field_value},{:class => "select2 field #{element_class}", :id => "cmdb_config_item_group_id", :style => 'width:100%', :automate => automate_id})
    end

    def construct_agents(object_name,field_obj,automate_id,field_value=nil,element_class='')
      select(object_name, field_obj.column_name, "<option value>...</option>".html_safe<<options_for_select(current_account.agents_from_cache.collect { |p| [p.user.name,p.user.id] }, field_value), {:selected => field_value},{:class => "select2 field #{element_class}", :style => 'width:100%',:automate => automate_id})
    end

    def construct_impact(object_name,field_obj,automate_id,field_value=nil,element_class='')
      select(object_name, field_obj.column_name, options_for_select(Cmdb::ConfigItem.business_impact_values, field_value), {:selected => field_value},{:class => "select2 field #{element_class}", :id => "cmdb_config_item_department_id", :style => 'width:100%',:automate => automate_id})
    end

    def construct_region(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::REGIONS.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_region", style: 'width:100%', automate: automate_id})
    end

    def construct_availability_zone(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::AZ_LIST.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_availability_zone", style: 'width:100%', automate: automate_id})
    end

    def construct_instance_type(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::INSTANCE_TYPE_LIST.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_instance_type", style: 'width:100%', automate: automate_id})
    end

    def construct_key_pair_state(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::KEY_PAIR_STATE_LIST.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_key_pair_state", style: 'width:100%', automate: automate_id})
    end

    def construct_subscription_state(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::SUBSCRIPTION_STATE_LIST.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_key_pair_state", style: 'width:100%', automate: automate_id})
    end

    def construct_ag_sku_name(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::AG_SKU_NAME_LIST.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_key_pair_state", style: 'width:100%', automate: automate_id})
    end

    def construct_ag_sku_tier(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::AG_SKU_TIER_LIST.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_key_pair_state", style: 'width:100%', automate: automate_id})
    end

    def construct_ag_provisioning_state(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::AG_PROVISIONING_STATE_LIST.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_key_pair_state", style: 'width:100%', automate: automate_id})
    end

    def construct_operational_state(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::OPERATIONAL_STATE_LIST.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_key_pair_state", style: 'width:100%', automate: automate_id})
    end

    def construct_datastore_type(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::DATASTORE_TYPE.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_datastore_type", style: 'width:100%', automate: automate_id})
    end

    def construct_database_class(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::DATABASE_CLASS_LIST.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_database_class", style: 'width:100%', automate: automate_id})
    end

    def construct_database_status(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::DATABASE_STATUS.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_database_status", style: 'width:100%', automate: automate_id})
    end

    def construct_provider_type(object_name, field_obj, automate_id, field_value = nil, element_class = '')
      select(object_name, field_obj.field_name, "<option value>...</option>".html_safe << options_for_select(Asset::CloudDiscoveryDataConstants::PROVIDER_TYPE.map { |e| [e, e] }, field_value), {selected: field_value}, {class: "select2 field #{element_class}", id: "cmdb_config_item_provider_type", style: 'width:100%', automate: automate_id})
    end
  def construct_compute_type(object_name, field_obj, automate_id, field_value = nil, element_class = '')
    construct_select_field(object_name, field_obj, automate_id, Asset::CloudDiscoveryDataConstants::COMPUTE_TYPE, field_value, element_class, 'cmdb_config_item_type')
  end

  def construct_physical_subtype(object_name, field_obj, automate_id, field_value = nil, element_class = '')
    construct_select_field(object_name, field_obj, automate_id, Asset::CloudDiscoveryDataConstants::PHYSICAL_SUBTYPE, field_value, element_class, 'cmdb_config_item_physical_subtype')
  end

  def construct_virtual_subtype(object_name, field_obj, automate_id, field_value = nil, element_class = '')
    construct_select_field(object_name, field_obj, automate_id, Asset::CloudDiscoveryDataConstants::VIRTUAL_SUBTYPE, field_value, element_class, 'cmdb_config_item_virtual_subtype')
  end

    def construct_users(object_name,field_obj,automate_id,field_value=nil,element_class='')
         content_tag(:div,render(:partial => "helpdesk/shared/user_autocomplete_for_bulk", :locals => {
            :url => search_autocomplete_requesters_path,
            :container_name => "cmdb_config_item[user_id]",
            :container_id => "cmdb_config_item_user_id",
            :field_class => "field",
            :max_limit => "1",
            :placeholder_text => I18n.t('cmdb.items.bulk_update.search_users_label'),
            :no_match_text => I18n.t('cmdb.items.bulk_update.no_user_label'),
            :length_exceed_text => I18n.t('cmdb.items.bulk_update.user_limit_lable'),
            :selected_values => ({}).to_json
            }))
    end

    def association_count
      requestable_type_to_exclude = %w(Itil::Change Itil::FormTemplate)
      association_count = @config_item.cmdb_requests.where('requestable_type not in (?)', requestable_type_to_exclude).size
      change_ids = @config_item.asset_requests.where(requestable_type: 'Itil::Change').distinct.pluck(:requestable_id) # Doing .distinct to handle scenarios where a CI can be added as an asset & impacted service to a change.
      association_count += change_ids.size if change_ids.present? # Adding nil handling here as .distinct can return empty array when no changes are associated.
      association_count += associated_freshrelease_item_count(@config_item.display_id, 'Asset') if is_freshrelease_enabled
      alerts = get_alerts_with_asset_id(@config_item)
      association_count += alerts.size if alerts # Getting alerts with same asset_id and adding the size to the count
      association_count
    end

    def translation_name
      t('freshrelease.associations')
    end

    def cmdb_item_tabs(showList)
          tabs =[ 
            ['overview', t('cmdb.overview'), "", "icon-cord", "", ""],
            ['relationships', t('cmdb.relationships.name'), @config_item.ci_relationships.size + @config_item.reverse_ci_relationships.size, "icon-flow-tree", view_tab_cmdb_item_path(:id => @config_item.display_id,:type => "relationships", :showList => showList)],
            ['requests', translation_name, association_count , "icon-ticket", view_tab_url("requests")],
            ['activities', t('cmdb.activities.name'), '' , "icon-busy", view_tab_url("activities")]
          ]
          tabs.insert(3, ['purchase_orders', t('admin.placeholders.purchase_orders'), "", "", view_tab_url("purchase_orders")]) if current_account.features_included?(:purchase_order) && (@config_item.roots_ref_id == Cmdb::CmdbConstants::CI_TYPES[:hardware] || @config_item.roots_ref_id == Cmdb::CmdbConstants::CI_TYPES[:consumable])
          tabs.insert(2, ['component' , t('cmdb.components.name') , get_components_count, "icon-meter2", view_tab_url("components")]) if Cmdb::CiType.has_components? @config_item.ci_type.ref_id
          if(@config_item.is_vmware_server?)
            tabs.insert(2, ['virtual_machines' , t('cmdb.vmware.vmware_machines'), get_vms_count, "icon-vmware", view_tab_url("virtual_machines")])
          elsif @config_item.is_compute_vmware_vcenter_host?
            tabs.insert(2, ['virtual_machines' , t('cmdb.vmware.vmware_machines'), get_vms_count, "icon-vmware", view_tab_url("virtual_machines")])
            tabs.insert(3, ['software' , t('cmdb.software.name'),  "", "icon-cd", view_tab_url("software")])
          else
            tabs.insert(2, ['software' , t('cmdb.software.name'),  "", "icon-cd", view_tab_url("software")]) if software_installations_supported?
          end
          tabs.insert(tabs.length - 1, ['contracts', t('cmdb.contracts.title'), @config_item.active_contracts.size , "icon-contract", view_tab_url("contracts")]) if current_account.features_included?(:contract) && @current_user.privilege?(:view_contracts)
          tabs.insert(tabs.length-1, ['expenses', t('cmdb.expense.title'), @config_item.cmdb_expenses.size , "icon-ticket", view_tab_url("expenses")]) if current_account.features_included?(:finance) && @config_item.roots_ref_id == Cmdb::CmdbConstants::CI_TYPES[:hardware]
          tabs.insert(tabs.length - 1, ['assignment_history', t('cmdb.assignment_history.tab_name'), '', 'icon-busy', view_tab_url("assignment_history")])
          ul tabs.map{ |t|
                  next if !t[4].nil? && !t[4]
                  link_to (t[1] + (content_tag :span, "#{t[2]}", :class => "#{ (t[2] == 0 || t[2] == '') ? 'hide' : 'tab_count'}", 
                    :id => "#{t[0]}Count")).html_safe, "##{t[0]}", "data-remote-load" => t[4], :id => "#{t[0]}Tab", 
                    :class => "#{t[3]}"
                }, { :class => "tabs", "data-tabs" => "tabs" }
    end

    def overview_fields(asset)
      fields_hash = Asset::FieldsWrapper.new.asset_overview_fields
      fields_data = Asset::Services::AssetData.new({asset: asset, fields: fields_hash, is_translate: true, date_only_format: { format: :short_day_separated, include_year: true }, date_format: { include_year: true }}).call
      fields_hash.each do |field|
        field['field_value'] = fields_data[field['field_name']].presence || '--'
      end
      fields_hash
    end

    def software_installations_supported?
      @config_item.is_computer? || @config_item.is_virtual_machine? || ( current_account.cloud_host_software? && @config_item.is_host? )
    end

    def view_tab_url(type)
      send("view_tab_cmdb_item_path", {:id => @config_item.display_id, :type => type})
    end

    def populate_nested_field_values(nested_field,parent_check)      
      field_value = parent_check ? @config_item.send(nested_field.name) : nil
      element = content_tag(:td,nested_field.label,:class => "light-color")
      element += content_tag(:td,field_value ? field_value : '--', :title => field_value, :class => "showAll", :"data-ellipsis-cmdb" => "true")
    end
    
    def level_check(level1,level2)
      (@config_item.send(level1.name).present? && @config_item.send(level2.name).present?) ? true : false
    end

    def populate_field_values(ci_type_field)
      
      field_value = @config_item.send(ci_type_field.name)
      element = content_tag(:td, CGI.unescapeHTML(ci_type_field.label), class: "light-color")
      
      case ci_type_field.col_type
        when "checkbox"
          return element += content_tag(:td, field_value ? "Yes" : "No")
        when "paragraph"
          return element += content_tag(:td, content_tag(:pre, field_value ? field_value : '--' ), :title => field_value, :class =>  "showAll paragraph", :colspan => '3',:"data-ellipsis-cmdb" => "true")
        when "date"
          field_value = formated_date(field_value, { include_year: true }) if field_value.present?
          return element += content_tag(:td, field_value ? field_value : '--', :title => field_value, :class =>  "showAll", :"data-ellipsis-cmdb" => "true") 
      end

      return element += content_tag(:td, '--') if field_value.blank?
      
      case ci_type_field.field_type
        when "default_vendor" then
          vendor = current_account.itil_vendors.where("id=?",field_value).first
          field_value = current_user.privilege?(:manage_configuration_settings) ? link_to(vendor.name, itil_vendor_path(vendor.id), :target=>"_blank") : vendor.name
        when "default_warranty" then
          field_value = calculate_duration(field_value)
        when "default_license_validity" then
          field_value = calculate_duration(field_value)
        when "default_installed_machine" then
          installed_ci = current_account.config_items.find_by(id: field_value)
          field_value = installed_ci && installed_ci.is_active? ? link_to(installed_ci.name, cmdb_item_path(installed_ci), :target=>"_blank") : nil
        when "default_domain" then
          field_value = current_account.domains.where("id=?",field_value).select("name").first.name
        when "default_asset_state" then
          field_value = Cmdb::CiTypeFieldValues.translate_state_name(current_account.ci_asset_states.find_by(state_id: field_value), Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES)
        when "default_product" then
          product = current_account.itil_products.where("id=?",field_value).first
          field_value = current_user.privilege?(:manage_configuration_settings) ? link_to(product.name, itil_product_path(product.id), :target=>"_blank") : product.name
        when "default_cost","default_cloud_cost" then
          field_value = "#{@currency_symbol} " + number_with_precision(field_value, :precision => 2)
        when "default_aws_account" then
          field_value = current_account.aws_accounts.find_by(id: field_value).try(:name)
        when "default_aws_region" then
          field_value = Itil::AwsConstants::REGION_NAMES_BY_ID[field_value]
        when "default_health" then
          field_value = I18n.t("ci_type_fields.health.#{Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS.key(field_value)}")
        when 'custom_lookup' then
          field_value = get_value_by_lookup_field(ci_type_field, field_value)&.dig(:value)
      end
      element += content_tag(:td, field_value ? (field_value.instance_of?(String) ? CGI.unescapeHTML(field_value) : field_value) : '--', class: "showAll", "data-ellipsis-cmdb": "true")
      element
    end

    def construct_asset_state(field_array)
      dom_element = ""
      field_array[0][:ci_field].each do |field|
        if field.is_default_asset_state?
          # element = content_tag(:li, :class => "dropdown default_status field")
          # element = "<li class='dropdown default_status field'>"
          element = label_tag("asset_state", field.label)
          element += select_tag "cmdb_config_item[level_field_attributes][#{field.name}]", 
          options_for_select(Cmdb::CiTypeFieldValues.fetch_ci_asset_states(current_account, @config_item), 
            @config_item.send(field.table_name.singularize).send(field.column_name)), "data-domhelper-name" => "asset_state", :class => "dropdown"
          dom_element = content_tag(:li, element, class: "dropdown default_status field")
          # element+="</li>"
        end
      end
      dom_element
    end

  def construct_select_field(object_name, field_obj, automate_id, options, field_value = nil, element_class = '', element_id)
    select(object_name, field_obj.field_name,
             '<option value>...</option>'.html_safe << options_for_select(options.map { |e| [e, e] }, field_value),
             { selected: field_value },
             { class: "select2 field #{element_class}", id: element_id, style: 'width:100%', automate: automate_id })
  end

    def form_hash(items, associated)
      hashes = {}
      items.each do |i|
        # next if (i.send(associated).respond_to?(:deleted) && i.send(associated).deleted?)
        hashes[i.relationship_id] ||= []
        hashes[i.relationship_id] << i
      end
      hashes
    end

    def get_components_count
      cnt = 0
      @config_item.cmdb_components.map {|m| cnt += m.data_set.length}
      cnt
    end

    def get_vms_count
      vms_count = 0
      vms_count = @config_item.cmdb_virtual_machine.vm_count unless @config_item.cmdb_virtual_machine.blank?
      vms_count
    end
    def other_software_count
      other_software_data = @config_item.cmdb_software      
      (other_software_data.nil? || other_software_data.software_data_set.nil?) ? 0 : other_software_data.software_data_set.count
    end

    def associated_ci_count
      @config_item.associated_software_count
    end

    def get_url(item)
      case item
        when Cmdb::ConfigItem then
          cmdb_item_path(id: item.display_id)
        when Cmdb::Application then
          '/a/applications/' + item.id.to_s
        else
          item
      end
    end

    def get_item_type(item)
      case item
        when Cmdb::ConfigItem then
          item.ci_type.try(:label)
        when Itil::Department then
          msp_enabled? ? I18n.t("user.department_msp") : I18n.t("user.department")
        when User then
          msp_enabled? ? I18n.t("user.contact_msp") : I18n.t("user.contact")
        when Agent then
          I18n.t("itil.activities.config_item.relationship.agent")
        when Cmdb::Application then
          I18n.t('cmdb.applications.list.software')
        else
          demodulize_item(item).camelcase
      end
    end

    def deleted_entity?(item)
      if item.respond_to?(:deleted) && item.deleted?
        true
      elsif item.is_a?(Cmdb::ConfigItem) || item.is_a?(Cmdb::Application)
        Account.current.archived_ws_ids_from_cache.include?(item.workspace_id)
      else
        false
      end
    end

    def get_relationship_hash(item)
        if item.is_a?(Cmdb::ConfigItem)
          ci_type_cls = get_cmdb_cls(item)
          link = cmdb_item_path(:id => item.display_id)+ "?showList=false#relationships"
          type= "item"
        elsif item.is_a?(User)
          ci_type_cls = item.deleted ? 'deleted requester' : 'requester'
          link  = itil_requester_path(:id => item.id)
          type= "requester"
        elsif item.is_a?(Itil::Department)
          ci_type_cls = 'department'
          link = itil_department_path(:id =>item.id)
          type= "department"
        elsif item.is_a?(Cmdb::Application)
          ci_type_cls = 'software'
          link = '/a/application/' + item.id.to_s
          type = 'software'
        else
          ci_type_cls = 'agent'
          link = agent_path(:id =>item.id)
          type= "agent"
        end
        {name: escape_quotes(item.name), ciTypeCls: ci_type_cls || item.class.name.demodulize.downcase, link: link, asset_id: item.id, type: type }.tap do |hsh|
          hsh[:health] = item.health if item.is_a?(Cmdb::ConfigItem) && item.service_aware?
        end
    end

    def default_view_title
      t(ci_type_to_asset_type('cmdb.items.list.title'))
    end

    def numeric_filter_options
      options = {'equal' => 'is',  'greater_than' => 'is_greater_than', 'greater_than_or_eql' => 'is_greater_than_or_equal', 'less_than' => 'is_less_than', 'less_than_or_eql' => 'is_less_than_or_equal'}
      options_for_select options.map{|k,v| [I18n.t("custom_reports.operator.comparison.#{k}"),v]}
    end

  def construct_clear_option(field_value)
    content_tag(:span, I18n.t('clear'), class: 'clear_date_time ' + ((account_date_format(field_value, 'date') != '' || account_date_format(field_value, 'time') != '') ? 'active' : ''))
  end

  def fetch_groups(config_item)
    scoper = current_account.groups_from_cache
    workspace_id = config_item&.workspace_id
    workspace_id = Workspace.primary_workspace.display_id if workspace_id.nil? && Workspace.single_workspace_mode
    if workspace_id
      scoper = Workspace.current_workspace(workspace_id).groups_from_cache
    else
      scoper = []
    end
    scoper
  end

  def show_empty_state?
    return can_show_empty_state? && current_user.privilege?(:manage_ci) && !current_account.config_items.exists?
  end

    def asset_usage_limit_banner?
      usage_res = assets_usage_pricing_v2
      (usage_res[:total_used] >= usage_res[:purchased] * 0.8)
    end

  def get_asset_pack_stat
    Account.current.itam_asset_pricing_v2? ? assets_usage_pricing_v2 : assets_usage_pricing_v1
  end

  def empty_state_config
    import_item_card = {
      title: 'cmdb.items.empty_state.cta.import.title',
      desc: 'cmdb.items.empty_state.cta.import.desc',
      icon: 'itil/import.svg',
      id: 'ci_import_btn'
    }

    scan_assets_card = {
      title: 'cmdb.items.empty_state.cta.scan_assets.title',
      desc: 'cmdb.items.empty_state.cta.scan_assets.desc',
      url: '/itil/probes_ui',
      icon: 'itil/setting.svg',
      id: 'scan-asset'
    }

    config = {
      module: 'inventory',
      moduleKey: 'inventory',
      title: 'cmdb.items.empty_state.title',
      desc: 'cmdb.items.empty_state.desc',
      img: 'itil/cmdb/assets-empty-state.svg'
    }
    cta = {
      type: 'cards',
      cards: [
        {
          title: 'cmdb.items.empty_state.cta.create_assets.title',
          desc: 'cmdb.items.empty_state.cta.create_assets.desc',
          url: '/cmdb/items/new',
          icon: 'itil/create.svg',
          id: 'create-asset'
        }
      ]
    }
    cta[:cards].unshift(scan_assets_card, import_item_card) if current_user.privilege?(:manage_configuration_settings)
    config[:cta] = cta;
    return config
  end

  private
    def calculate_duration(value)
      value > 0 ? ((value/12) > 0 ? (value/12) > 1 ? I18n.t('date.year_plural', :number => (value/12)): I18n.t('date.year_singular'): "")+" "+((value%12) > 0 ? (value%12) > 1 ? I18n.t('date.month_plural', :number => (value%12)) : I18n.t('date.month_singular'): "" ): I18n.t('date.month_plural', :number => 0)
    end
end
