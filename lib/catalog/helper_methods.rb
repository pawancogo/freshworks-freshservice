module Catalog::HelperMethods
  
  include Cmdb::LocationsHelper
  include LookupFields::Constants
  include Marketplace::ApiHelper
	
 # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
	# :nocov:
	def construct_fields(field_obj, obj_name, field_value = nil, is_edit = false, is_mobile = false, **options)
    @br_item_id_name = "#{options[:item_id]}~#{field_obj.name}" if options[:item_id].present?

    label_data_attributes = {}
    label_data_attributes.merge!('field-label' => @br_item_id_name) if @br_item_id_name.present?

    field_label = ("#{field_obj.label}#{ (field_obj.required) ? '<sup class="required_star">*</sup>' : '' }").html_safe
    label = label_tag("#{obj_name}_#{field_obj.name}", field_label, data: label_data_attributes)
    element_class = " #{ (field_obj.required) ? 'required' : '' }"
    element_class+= " dynamic_section" if field_obj.has_section?
    @obj_name, @field_obj, @field_value, @element_class = obj_name, field_obj, field_value, element_class
    # obj_name = obj_name + "[#{additional_item.id}][requested_item_value_attributes]" unless additional_item.blank? && is_edit
    multiple = ""
    case field_obj.dom_type
    when "text", "decimal", "number" then
        element = label + construct_text_field
    when "dropdown" then 
      element = label + construct_dropdown_field
    when "lookup_bigint" then
       element = label + construct_lookup_field
    when "dropdown_blank" then
      element = label + construct_nested_field(is_mobile)
    when "paragraph" then
      element = label + construct_paragraph_field
    when "date" then
      element = label + construct_date_field
    when "checkbox" then
      checkbox_element = construct_checkbox_field
      element = content_tag(:div, (checkbox_element + label).html_safe)
    when "url" then
      element = label + construct_url_field
    when "multi_select_dropdown"
      multiple = "multiple"
      element = label + construct_dropdown_field(true)
    when "multi_lookup"
      multiple = "multiple"
      element = label + construct_lookup_field(true)
    when "static_rich_text" then
      element = CGI.unescapeHTML(label)
    end

    seciton_data_attributes = {'field-type' => field_obj.dom_type}
    seciton_data_attributes.merge!('field-section' => @br_item_id_name) if @br_item_id_name.present?
    # Added data attribute field_label_qa for handling UI automation of content field
    seciton_data_attributes.merge!('field-label-qa' => CGI.unescapeHTML(field_obj.field_options['content_name'])) if field_obj.dom_type == "static_rich_text"

    content_tag :li, element.html_safe, class: "#{field_obj.dom_type} #{field_obj.field_type} field #{multiple}", data: seciton_data_attributes
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  # :nocov:
  def construct_section_fields(field_obj, obj_name, in_portal = false, **options)
    section_info = JSON.parse(field_obj.field_options[:section_info])
    section_container = ""
    section_info.each do |sec|
      section_elements = ""
      sec["sectionFields"].each do |sec_field_id|
        sec_field = in_portal ? field_obj.fetch_portal_sec_field_with_content_field_by_id(sec_field_id) : field_obj.fetch_sec_field_with_content_field_by_id(sec_field_id)
        sec_field_check = in_portal ? sec_field&.requester_can_edit? : sec_field
        next unless sec_field_check
        next if sec_field.skip_field_type?
        if sec_field.content_field?
          section_elements += construct_fields(sec_field, obj_name, **options) if (current_user.is_agent && sec_field.field_options["visible_in_agent_portal"] == "true") || (in_portal && sec_field.field_options["visible_in_portal"] == "true")
        else
          section_elements += construct_fields(sec_field, obj_name, **options)
        end
      end
      sec["sectionChoices"].each do |sec_ch|
        picklist_id = sec_ch.gsub(/[[:space:]]/, "_")
        section_container += text_area_tag "", content_tag(:ul, section_elements.html_safe.gsub("</textarea>", "&lt;/textarea&gt;"),
                                                           class: 'custom-fields catalog_section', 'data-parent-section' => field_obj.name),
                                              :id => "catalog_section_#{field_obj.name}_#{picklist_id}", 
                                              :disabled => true,
                                              :class => "hide"
      end
    end
    section_container.html_safe
  end

	def nested_field_tag(_name, _fieldname, _field, _opt = {}, _htmlopts = {}, _field_values = {}, in_portal = false, is_mobile=false)
    _select_id = ("#{_name}_#{_fieldname}").gsub('[','_').gsub(']','')
    if is_mobile
        _select_id = "#{_select_id}_mobile"
        _htmlopts[:id] = _select_id
    end
    _category = select(_name, _fieldname, _field.html_unescaped_choices, _opt, _htmlopts)
    _javascript_opts = {
      data_tree: _field.nested_choices_sanitized,
      initValues: _field_values,
      disable_children: false
    }.merge!(_opt)

    _field.nested_levels.each do |l|
      unless l[:deleted]
        _nested_select_id = ("#{_name}_#{l[:name]}").gsub('[','_').gsub(']','')
        if is_mobile
          _nested_select_id = "#{_nested_select_id}_mobile"
          _htmlopts[:id] = _nested_select_id
        end
        _javascript_opts[(l[:level] == 2) ? :subcategory_id : :item_id] = _nested_select_id
        _htmlopts[:data] = {'domhelper-name' => l[:name]}

        nested_label_data = {}
        nested_section_data = {}
        if @br_item_id_name.present?
          br_name = "#{@br_item_id_name}_level_#{l[:level]}"
          _htmlopts[:data].merge!({'field-name' => br_name})

          nested_label_data = { 'field-label' => br_name }
          nested_section_data = { 'field-section' => br_name }
        end

        _category += content_tag :div, content_tag(:label, ((l[(!in_portal) ? :label : :label_in_portal]) + (_field.required ? '<sup class="required_star">*</sup>' : '') ).html_safe, data: nested_label_data) +
        					select(_name, l[:name], [], _opt, _htmlopts), class: "level_#{l[:level]}", data: nested_section_data
      end
    end
    js_tag = javascript_tag("jQuery('##{_select_id}').nested_select_tag(#{json_escape(_javascript_opts.to_json)});")
    ("#{_category}#{js_tag}").html_safe
  end

  def construct_text_field
    text_data = { 'domhelper-name' => domhelper_value }
    text_data.merge!('field-name' => @br_item_id_name) if @br_item_id_name.present?

    text_field(@obj_name, @field_obj.name, :value => @field_value, 
                            class: "#{@element_class} #{@field_obj.dom_type}", placeholder: (@field_obj.placeholder.try :html_safe), data: text_data)
  end

  def construct_url_field
    href_val = is_valid_url?(@field_value) ? @field_value : "javascript:void(0);"

    url_data = { 'domhelper-name' => domhelper_value }
    url_data.merge!('field-name' => @br_item_id_name) if @br_item_id_name.present?

    url_field(@obj_name, @field_obj.name, value: @field_value, href: href_val,
               class: "#{@element_class} #{@field_obj.dom_type}", placeholder: (@field_obj.placeholder.try :html_safe), data: url_data)
  end
  # :nocov:
  def construct_lookup_field(multiple = false)
    lookup_data = { 'domhelper-name' => domhelper_value, 'data-source' => @field_obj.field_options["data_source"] }
    lookup_data.merge!('field-name' => @br_item_id_name) if @br_item_id_name.present?

    lookup_data['field-condition'] = @field_obj.field_options[:conditions] if Account.current.itam_powered_from_device42?
    lookup_data.merge!({'bo_lookup' => "#{@field_obj.bo_lookup?}"}) if @field_obj.bo_lookup?

    case @field_obj.data_source
    when DATA_SOURCES_TOKEN_BY_KEY.key(:locations)
      options = {selected: @field_value}
      options[:include_blank] = "..." unless multiple
      options[:include_hidden] = false if multiple
      select(@obj_name, @field_obj.name, options_for_select(get_location_options), options,
             { multiple: multiple, class: "select2 #{@element_class}", placeholder: " ", data: lookup_data })
    else
      multi_class = multiple ? "multiple " : ""
      multi_lookup_class = "-multiple" if multiple
      text_field(@obj_name, @field_obj.name, value: @field_value, data_object_id: @field_obj._parent_form.id,
                 data_field_name: @field_obj.name, data_bo_lookup: "#{@field_obj.bo_lookup?}", id: "select2_new_#{@field_obj.id}",
                 class: "#{@element_class} #{@field_obj.dom_type} lookup-autocomplete#{multi_lookup_class} #{multi_class}",
                 placeholder: (@field_obj.placeholder.try :html_safe), data: lookup_data)
    end
  end
  # :nocov:

  def construct_dropdown_field(multiple = nil)
    dropdown_data = { 'domhelper-name' => domhelper_value }
    dropdown_data.merge!('field-name' => @br_item_id_name) if @br_item_id_name.present?

    html_options = { class: "select2 #{@element_class}", style: 'width:100%', data: dropdown_data }
    if multiple.present?
      options = { selected: @field_value, include_hidden: false }
      html_options[:multiple] = "multiple"
    else
      options = { include_blank: "...", selected: @field_value }
      html_options[:placeholder] = '-- Choose --'
    end
    select(@obj_name, @field_obj.name, ui_choices(@field_obj), options, html_options)
  end

  def construct_paragraph_field
    paragraph_data = { 'domhelper-name' => domhelper_value }
    paragraph_data.merge!('field-name' => @br_item_id_name) if @br_item_id_name.present?

    text_area(@obj_name, @field_obj.name, class: "#{@element_class} paragraph_limit", value: @field_value, rows: 5 , placeholder: (@field_obj.placeholder.try :html_safe), data: paragraph_data)
  end

  def construct_nested_field(is_mobile)
    nested_field_data = { 'domhelper-name' => domhelper_value }
    nested_field_data.merge!('field-name' => @br_item_id_name) if @br_item_id_name.present?

    nested_field_tag(@obj_name, @field_obj.name, @field_obj, {:include_blank => "...", 
          selected: @field_value}, {class: "select2 #{@element_class} nested_field", data: nested_field_data}, @field_value, false, is_mobile)
  end

  def construct_date_field
    date_time_data = {'domhelper-name' => domhelper_value}
    date_data = {'domhelper-name' => "#{domhelper_value}_date"}
    time_data = {'domhelper-name' => "#{domhelper_value}_time"}

    if @br_item_id_name.present?
      date_time_data = date_time_data.merge({'field-name' => @br_item_id_name})
      date_data = date_data.merge({'field-name' => "#{@br_item_id_name}_date"})
      time_data = time_data.merge({'field-name' => "#{@br_item_id_name}_time"})
    end

    if @field_obj.field_options.nil? || !(@field_obj.field_options["date_only"].to_s=="true")
      time_field = text_field(@obj_name, "#{@field_obj.name}_time", class: "datepair #{@element_class} time", placeholder: "HH:MM", value: account_date_format(@field_value, "time"), data: time_data)
      class_names = ""
    else
      time_field = hidden_field(@obj_name, "#{@field_obj.name}_time", class: "datepair #{@element_class} time", placeholder: "HH:MM", value: account_date_format(@field_value, "time"), data: time_data)
      class_names = " time_removed"
    end
    content_tag(:div, text_field(@obj_name, "#{@field_obj.name}_date", class: "datepair #{@element_class} date", placeholder: placeholder_format, value: account_date_format(@field_value, "date"), data: date_data) + time_field, class: "date_time_box" + class_names, data: date_time_data)
  end

  def construct_checkbox_field
    checkbox_data = { 'domhelper-name' => domhelper_value }
    checkbox_data.merge!('field-name' => @br_item_id_name) if @br_item_id_name.present?

    check_box_html = { class: @element_class, data: checkbox_data }
    @field_obj.required ? 
      check_box_tag(%{#{@obj_name}[#{@field_obj.name}]}, 1, !@field_value.blank?,  check_box_html) :
      check_box(@obj_name, @field_obj.name, check_box_html.merge!(checked: @field_value))
  end

  def view_icon(item, profile_size = :medium, profile_class = "preview_pic", options = {})
    img_tag_options = { :onerror => "imgerror(this)", :alt => item.name }
    img_tag_options.update({:width => options.fetch(:width), :height => options.fetch(:height)}) if options.include?(:width)
    content_tag( :div, (item.icon && !item.icon.new_record? && !item.icon.marked_for_destruction? ? (image_tag item.icon.expiring_url(profile_size,7.days.to_i),
    img_tag_options) : "<span class='#{item.icon_name || 'default_services'}'/>".html_safe), :class => profile_class, :size_type => profile_size )
  end

  def catalog_pageless(total_pages, url, container=nil, params = {}, paginate_container = "paginate-items", message=t("loading.items") , complete = "")
    opts = {
      :totalPages => total_pages,
      :url        => url,
      :loaderMsg  => message,
      :params => params,
      :currentPage => 1,
      :complete => complete
    }
    
    opts[:container] = container if container
    
    javascript_tag("jQuery('##{paginate_container}').pageless(#{opts.to_json});")
  end

  def ui_choices(field)
    field.ui_choices
  end

  def domhelper_value
    @field_obj.name
  end
end
