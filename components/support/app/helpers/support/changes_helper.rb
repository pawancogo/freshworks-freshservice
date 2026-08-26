module Support::ChangesHelper
  include SupportSortFilterUtil
  include Itil::ConstructLookupField
  PORTAL_CHANGES_FILTER = [:all_changes, :my_unclosed, :my_closed].deep_freeze
  DEFAULT_PORTAL_CHANGE_FILTER = :my_unclosed.freeze
  EXCLUDABLE_PROPERTY_LIST = %W(default_description default_subject default_agent).deep_freeze
  REQUESTED_BY_ALL = -1
  REQUESTED_BY_ME = 0
  INCLUDE_BLANK = "...".freeze
  DISPLAY_CONTENT_FIELD_ACTIONS = %w(new apply_workspace)

  def rfc_enabled_fields(workspace)
  	visible_fields = []
    current_portal.change_fields_from_cache(with_content: DISPLAY_CONTENT_FIELD_ACTIONS.include?(action_name), workspace: workspace).each do |field|
      if "status".eql?(field.name)
        visible_fields.unshift(field)
      else
        field_options = JSON.parse(field[:field_options]) rescue {} if field[:field_options]
        visible_fields.push(field) if field_options && field_options['meta'] && field_options['meta']['visible_in_portal']
      end
    end
    visible_fields
  end

  def item_url
    @item = @change if @change
    support_change_path({:id => @item.display_id})
  end

  def post_persist
    flash[:notice] = I18n.t(:"flash.general.#{params[:action]}.success", human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase)) unless params[:redirect_to]
    redirect_to item_url
  end

  def build_item
    @item = self.instance_variable_set('@' + cname, Itil::Change.new(params["itil_change"]))
    set_item_user
    @item
  end

  def set_item_user
    @item.account_id ||= current_account.id if @item.respond_to?('account_id=')
    @item.requester_id ||= current_user.id
  end

  def cname
    @cname ||= controller_name.singularize
  end

  def change_label(object_name, field)
    required = (field.required_in_portal? && field.editable_in_portal?)
    element_class = "#{required ? 'required' : '' } control-label #{field[:name]}-label"
    label_for = "#{object_name}_#{field.field_name}"
    label_for = "#{label_for}_date" if field.dom_type.eql? 'date'
    label_tag label_for, sanitize(get_change_label_in_portal(field)), :class => element_class, 'data-field-label' => field.field_name if field.field_name.present?
  end

  def get_approval_status(status)
    Itil::Approval::APPROVAL_NAMES_BY_KEY[status].to_s.downcase
  end

  def approval_status_translation(status)
    Itil::Approval.translate_status_by_key(status)
  end

  def get_user_profile(user_id)
    user = current_account.users.find_by(id: user_id)
    {
      'profile_url' => user.nil? ? "#{asset_host_url}/assets/misc/profile_blank_thumb.gif" : (user.avatar_url_with_expiry(:thumb) || "#{asset_host_url}/assets/misc/profile_blank_thumb.gif"),
      'name' => user.nil? ? 'Deleted'.freeze : user.name
    }
  end

  def change_attachments(change)
    cloud_attachments = change.cloud_files || []
    render_attachments(change.attachments, cloud_attachments,  change.id, change, true)
  end

  def render_planning_fields(change)
    @planning_items.each do |field|
      concat "<div id='planning-field-#{field[:id]}' data-field-section='#{field[:name]}'>".html_safe
      concat label_tag(field[:label], field[:label])
      concat "<div class='planning-desc'>".html_safe + field[:value].html_safe + '</div>'.html_safe
      concat planning_fields_attachments(field, change)
      concat '</div>'.html_safe
    end
  end

  def filter_list
    new_filter_change_list = [:all_changes, :my_closed].each_with_object({}) { |key, hsh| hsh[key] = t("portal.changes.#{key}") }
    filter_list = PORTAL_CHANGES_FILTER.map { |f|
                    [ new_filter_change_list[f] || t("support.changes.filter_fields.#{f}"),
                      filter_support_changes_path(wf_change_filter: f),
                      (@current_change_filter == f) ]
                  }
    dropdown_menu filter_list, get_toolbar_link_options('change'.freeze)
  end

  def user_departments_as_hash
    @user_associated_depts ||= current_user.departments.select(:id, :name).each_with_object({}) { |dept, hsh| hsh[dept.id] = dept.name }
  end

  def curr_department_filter
    session[:wf_change_dept_filter]
  end

  def user_department_list
    dept_filter_names = { REQUESTED_BY_ME => t("ticket.myself"), REQUESTED_BY_ALL => t('all')}
    dept_filter_present = false
    dept_filter_list = [REQUESTED_BY_ME, REQUESTED_BY_ALL, user_departments_as_hash.keys].flatten.map do |dept_filter|
      dept_filter_present ||= curr_department_filter.eql?(dept_filter)
      [dept_filter_names[dept_filter] || user_departments_as_hash[dept_filter], filter_support_changes_path(wf_change_dept_filter: dept_filter), curr_department_filter == dept_filter ]
    end
    # When existing departments selected are removed from user, making REQUESTED_BY_ME as selected.
    dept_filter_list.first.last = true unless dept_filter_present
    dropdown_menu(dept_filter_list, get_toolbar_link_options('change'.freeze))
  end

  def changes_raised_by
    if curr_department_filter == REQUESTED_BY_ME
      (t("ticket.myself"))
    elsif curr_department_filter == REQUESTED_BY_ALL
      (t("all"))
    else
      user_departments_as_hash[curr_department_filter] || (t("ticket.myself"))
    end
  end

  def change_sorting
    sort_fields = Change::Filter.portal_sort_field_options.map { |field|
                    [ field[0],
                      filter_support_changes_path(wf_change_order: field[1]),
                      (field[1] == @current_change_order) ]
                  }.push([:divider]) # Adding a divider that will show up under the sort list

    sort_order = Change::Filter.sort_order_field_options.map { |so|
                    [ so[0],
                      filter_support_changes_path(wf_change_order_type: so[1]),
                      (so[1] == @current_change_order_type) ]
                  }

    # Constructing the dropdown
    dropdown_menu sort_fields.concat(sort_order), get_toolbar_link_options('change'.freeze)
  end

  def generate_form_elements(form)
    rfc_enabled_fields(@item.workspace).each do |field|
      required = field.required
      if(field.field_options && field.field_options[:meta] && field.field_options[:meta][:visible_in_portal] == true && field.field_options[:meta][:editable_in_portal] == true)
        field_options = JSON.parse(field[:field_options])
        required = field_options['meta']['required_in_portal']
        is_edit = field_options['meta']['editable_in_portal'] || false
        is_edit = false if field.name == 'requester'
        field_value = change_field_form_value(field, @item) if (field.is_default_field? && action_name == 'new') || action_name == 'apply_workspace'
        field_label_in_portal = get_change_label_in_portal(field)
        if @item.errors.any? && field.name.eql?('status'.freeze)
          @item.status = @item.status_was
        end
        dom_type = field.dom_type
        if dom_type == 'requester'
          field_label = ( '<span data-ellipsis="true">'"#{field_label_in_portal}"'</span>').html_safe
          label = label_tag 'itil_change_email', field_label
          text_field = text_field(:itil_change, :email, :value => (@item.requester_info), :disabled => true)
          help_content = content_tag(:div, field.helptext, {:class => :"helptext-info"}) if field.helptext
          element = content_tag(:li, label + text_field + help_content, :class => 'field requester-email clearfix')
          concat element
        else
          concat construct_itil_field_element form, :itil_change, field, field_label_in_portal, dom_type, required, field_value, '', true, is_edit, @item
        end
      end
    end
  end

  def listable_property?(field_type)
    EXCLUDABLE_PROPERTY_LIST.exclude?(field_type)
  end

  # Renders note body HTML safely by re-parsing large HTML content as a
  # Nokogiri DocumentFragment to avoid rendering issues with bigger content.
  # Use only for note fields.
  def safe_note_body_html(note)
    Nokogiri::HTML::DocumentFragment.parse(note&.body_html).to_html
  end

  private

  def get_change_label_in_portal(field)
    field.field_type.start_with?('default_'.freeze) ? ((Account.current.change_fields_rename? && field.editable_label?) ? Itil::ChangeField.change_fields_custom_labels[field.field_name.to_sym] : t("change_fields.fields.#{field.name}", default: field.label)) : CustomTranslate.label(field.label_in_portal)
  end

  def planning_fields_attachments(planning_field, change)
    attachments = planning_field[:attachments]
    render_attachments(attachments, [], planning_field[:id], change, false)
  end

  def render_attachments(attachments = [], cloud_attachments, attachment_parent_id, change, enable_business_rules_for_attachments)
    attachments_size = attachments.length + cloud_attachments.length
    return if attachments_size < 1
    output = []
    output << %(<div class="cs-g-c attachments" id="@change-#{attachment_parent_id}-attachments">)
    change_attachment_section = "attachment_ids" if enable_business_rules_for_attachments
    output << %(<div class="attachments-wrap clearfix" data-field-section=#{change_attachment_section}>
              <div class="attachment-info-wrapper">
              <span>#{pluralize(attachments_size, t('attachment'), t('attachments'))}</span>)
    output << %(<span class="attachment-tooltip" data-placement="right" title="#{t('support.changes.attachments_virus_scan_info')}"><i class="icon-info"></i></span>)
    output << %(</div>)
    # Have to uncomment this while enabling edit for show details screen
    can_delete = (change.requester_id && (change.requester_id == User.current.id))

    attachments.each do |a|
      output << attachment_item(a.to_liquid, can_delete)
    end
    cloud_attachments.each do |c|
      output << cloud_file_item(c.to_liquid, can_delete)
    end
    output << %(</div>)
    output << %(</div>)
    output.join('').html_safe
  end

  def change_field_form_value(field, change)
    form_value = field.is_default_field? ? change.safe_send(field.field_name) : change.all_custom_field_values(field.name, nil)
    if(Itil::CustomFormField::ALL_NESTED_FIELDS.include?(field.field_type))
      form_value = {}
      field.nested_levels.each do |ff|
           form_value[(ff[:level] == 2) ? :subcategory_val : :item_val] = change.safe_send(ff[:name])
      end
      form_value.merge!({ category_val: change.send(field.name)})
    end
    form_value
  end

  def change_field_container(form_builder, object_name, field, field_value = '')
    dom_type = Itil::CustomFormField::ALL_NESTED_FIELDS.include?(field.field_type) ? Itil::CustomFormField::NESTED_FIELD : field.dom_type

    object_name = field.is_default_field? ? object_name.to_s : "#{object_name.to_s}[custom_field_attributes]"

    case dom_type
    when 'checkbox' then
      required = (field.required_in_portal? && field.editable_in_portal?)
      %(  <div class="controls checkbox-group">
					<label class="checkbox #{required ? 'required' : '' }" data-field-label="#{field.field_name}">
						#{ change_form_element form_builder, object_name, field, field_value } #{  get_change_label_in_portal(field) }
					</label>
				</div> ).html_safe
    when Itil::CustomFormField::NESTED_FIELD then
      %( <div class="nested_controls">
				#{ change_label object_name, field }
      #{ change_form_element form_builder, object_name, field, field_value }
				</div>).html_safe
    when "content" then
      sanitize(%( #{ change_form_element form_builder, object_name, field, field_value }))
    when "date" then
      %( #{ change_label object_name, field }
	   			<div class="controls">
	   				#{ change_form_element form_builder, object_name, field, field_value }
	   			</div> <div class="error"></div>).html_safe
    else
      %( #{ change_label object_name, field }
	   			<div class="controls">
	   				#{ change_form_element form_builder, object_name, field, field_value }
	   			</div> ).html_safe
    end
  end

  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  def change_form_element(form_builder, object_name, field, field_value = "", html_opts = {})
    dom_type = Itil::CustomFormField::ALL_NESTED_FIELDS.include?(field.field_type) ? Itil::CustomFormField::NESTED_FIELD : field.dom_type
    required = (field.required_in_portal? && field.editable_in_portal?)
    element_class = "#{required ? 'required' : '' } #{ dom_type }"
    field_name = field_name.blank? ? field.field_name : field_name
    placeholder = field.placeholder

    case dom_type
    when "content" then
      field.field_options.stringify_keys!
      element_class = CGI.unescapeHTML(field.field_options["content_details"])
    when 'requester' then
      render(partial: '/support/shared/requester', locals: {object_name: object_name, field: field, html_opts: html_opts, value: field_value})
    when 'text', 'number', 'decimal' then
      text_field(object_name, field_name, {class: element_class + ' span12', value: field_value, "data-field-name": field_name}.merge(html_opts))
    when 'paragraph' then
      text_area(object_name, field_name, {class: element_class + ' span12', value: field_value, rows: 6, "data-field-name": field_name}.merge(html_opts))
    when 'dropdown' then
      if field.field_type.eql?('default_workspace')
        ws_logo_data = Account.current.ws_logo_from_cache[@change.workspace_id]
        field_choices = [[ CGI.unescapeHTML(ws_logo_data[:name]), ws_logo_data[:display_id],  {'data-logo-url' => ws_logo_data[:workspace_logo], 'data-logo-present' => ws_logo_data[:logo_present], 'data-logo-id' => ws_logo_data[:logo_id]} ]]
        disabled = true
      else
        field_choices = field.html_unescaped_choices(@change)
        disabled = false
      end
      selected_hash = {selected: (field.is_default_field? and is_num?(field_value)) ? field_value.to_i : field_value}
      selected_hash[:include_blank] = INCLUDE_BLANK if field.field_type == 'custom_dropdown'.freeze
      selected_hash[:include_blank] = placeholder if placeholder
      select(object_name, field_name, field_choices, selected_hash, {class: element_class, "data-field-name": field_name, disabled: disabled})
    when 'dropdown_blank' then
      if field.field_type.eql?("default_department".freeze) && department_search_enabled?
        department = current_account.departments.find_by(id: field_value) unless field_value.blank?
        requested_for_user = @change.try(:default_requester)
        element =   render(partial: "/itil/departments/department_scripts", locals: { department: (department ), id: "#{object_name}_#{field_name}",
                                                                                      allowclear: (@change.new_record? ? true : false), user_id: requested_for_user.try(:id) , for_requester: true })
        element += text_field(object_name, field_name, class: element_class, value: '', "data-field-name": field_name) # rubocop:disable Lint/UselessAssignment
      elsif field.all_lookup_field?
         construct_lookup_field(field, object_name, field_name, element_class, field_value, field.multi_lookup_field?)
      elsif field.multi_select_field?
        selected_value = field_value.present? ? field_value.map { |x| x[:id] } : []
        options = { selected: selected_value }
        html_opts = { class: element_class, multiple: true, 'data-field-name': field_name }
        html_opts[:placeholder] = placeholder if placeholder.present?
        select(object_name, field_name, field.html_unescaped_choices(@change), options, html_opts)
      else
        options = { include_blank: (placeholder.presence || INCLUDE_BLANK), selected: (field.is_default_field? and is_num?(field_value)) ? field_value.to_i : field_value }
        # Disable the deactivated agent choice value if it's deactivated agent
        options[:disabled] = options[:selected] if field.field_type.eql?('default_agent') && @change.responder&.deactivated_agent?
        select(object_name, field_name, field.html_unescaped_choices(@change), options, {class: element_class, "data-field-name": field_name})
      end
    when 'nested_field' then
      # only xss injected in nested field is executed in UI
      if field_value.is_a?(String)
        field_value = RailsFullSanitizer.sanitize(field_value)
      elsif field_value.is_a?(Hash)
        field_value.each { |k, v| field_value[k] = RailsFullSanitizer.sanitize(v) }
      end
      nested_options = {
        selected: field_value,
        include_blank: field.placeholder.presence || INCLUDE_BLANK,
        sub_cat_default: "<option value='' class='dd-placeholder'>#{field.level2_placeholder.presence || INCLUDE_BLANK}</option>",
        item_cat_default: "<option value='' class='dd-placeholder'>#{field.level3_placeholder.presence || INCLUDE_BLANK}</option>"
      }
      nested_html_options = {class: element_class, "data-field-name": field_name}
      nested_field_tag(object_name, field_name, field, nested_options, nested_html_options, field_value, true, required)
    when 'hidden' then
      hidden_field(object_name, field_name, value: field_value)
    when 'checkbox' then
      check_box_html = {class: element_class, "data-field-name": field_name}
      (required ? check_box_tag(%{#{object_name}[#{field_name}]}, 1, !field_value.blank?, check_box_html) :
         check_box(object_name, field_name, check_box_html.merge!({checked: field_value.to_s.to_bool})))
    when "html_paragraph" then
      _output = []
      form_builder.fields_for(:change_body, @change.change_body) do |ff|
        element_class = " #{required ? 'required_redactor' : '' } #{ dom_type }"
        text_area_opts = { class: element_class + " span12", value: field_value, rows: 6, "data-field-name": "description_html" }.merge(html_opts)
        _output << %( #{ ff.text_area(field_name, text_area_opts) } )
      end
      _output << %( #{ render(partial: "/support/shared/attachment_form") } ) if params[:action] != 'apply_workspace'
      _output.join
    when 'date' then
      element_class = "#{required ? 'required' : ''}"
      time_field = text_field(object_name, "#{field_name}_time", class: "datepair time_input #{element_class}", placeholder: 'HH:MM', value: account_date_format(field_value, 'time'), maxlength: 10, 'data-field-name': "#{field_name}_time")
      content_tag(:div, content_tag(:span, I18n.t('clear'), class: 'clear_date_time ' + ((account_date_format(field_value, 'date') != '' || account_date_format(field_value, 'time') != '') ? 'active' : '')) +
        text_field(object_name, "#{field_name}_date", :class => "datepair date #{element_class}", :placeholder => placeholder_format,
                   :value => account_date_format(field_value, 'date'), 'data-dateformat' => current_account.dateformat_type(:form_datepicker), :"data-field-name" => "#{field_name}_date") + time_field, class: 'date_time_box')
    end
  end
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity
end
