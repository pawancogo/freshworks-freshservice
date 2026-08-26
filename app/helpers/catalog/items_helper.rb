module Catalog::ItemsHelper
  include Catalog::HelperMethods

  def construct_ci_options_tag(obj_array, selected)
    options_array = obj_array.collect { |p| [p.label, p.id] }
    options_array.unshift(["...", ""])
    options_for_select(options_array, selected)
  end

  def construct_category_options_tag(obj_array, selected)
    parent = ""
    obj_array.each do |key|
        parent << "<option data-ref_id=\"#{key.ref_id}\""
        parent << "selected=\"selected\"" if selected && key.id == selected
        parent << "value=#{key.id}> "
        parent << ERB::Util.html_escape(CGI.unescapeHTML(key.name.to_s))
        parent << "</option>"
    end
    parent
  end

  def construct_group_options_tag(obj_array)
    obj_array.each_with_object("") do |group, output_tag|
      output_tag << "<option data-id=\"#{group.id}\" value=#{group.id}>#{escape_javascript(CGI.unescapeHTML(group.name))}</option>"
    end
  end

  def construct_ws_options_tag(workspaces)
    workspaces.each_with_object("") do |workspace, tag|
      tag <<
        "<option data-id=\"#{workspace.display_id}\" value=#{workspace.display_id} data-logo-url=\"#{workspace.logo_url}\" data-logo-present=\"#{workspace.workspace_logo.present?}\" data-logo-id=\"#{workspace.logo_id}\">" +
          "#{escape_javascript(CGI.unescapeHTML(workspace.name))}" +
        "</option>"
    end
  end

  def construct_visibility_type_options_tag(obj_array, type)
    all_users_id = (type == 'requester') ? Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters] : WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents]
    options = ""
    obj_array.each do |key, value|
      options << "<option "
      options << "selected='selected'" if key == all_users_id
      options << "value=#{key}>"
      options << ((type == 'requester') ? "#{msp_content_change("catalog.category.item.#{type}.#{value}")}" : "#{I18n.t("catalog.category.item.#{type}.#{value}")}")
      options << "</option>"
    end
    options
  end

  def categories_tree(hashArg, add_new_link=false, arrayArg=[])
  hashArg.each do |key,val|
    this_node = {
        :data =>  (key.name),
        :metadata => { :id => key.id,
                       :level => key.depth,
                       :name => key.name },
        :children => categories_tree(val)
    }
    arrayArg << this_node
  end
  arrayArg
  end

  def subject_place_holders(item)
    place_holders = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('subject_place_holders')

    unless item.new_record?
      item.subject_placeholder_eligible_fields.select { |field| field.field_type != :custom_paragraph }.each do |custom_field|
          render_ci_field(custom_field, place_holders)
          if custom_field.has_section?
            custom_field.sec_fields.each do |fld|
              next if fld.rich_text_field? || fld.attachment_field?
              render_ci_field(fld, place_holders)
            end
          end
      end
    end
    place_holders
  end

  def document_generation_place_holders(item)
    place_holders = WorkspaceStrategies::Helpers::ServiceCatalog.fetch('subject_place_holders')

    unless item.new_record?
      item.document_placeholder_eligible_fields.select { |field| field.field_type != :custom_paragraph }.each do |custom_field|
        render_ci_field(custom_field, place_holders)
        if custom_field.has_section?
          custom_field.sec_fields.each do |fld|
            next if fld.field_type == Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT
            render_ci_field(fld, place_holders)
          end
        end
      end
    end
    place_holders
  end

  def render_ci_field custom_field, place_holders
    # added below return when multiple ms fields would have been added & limit is about to exceed.
    # In this scenario field wouldn't be created & field.name will return nil.
    return unless custom_field.name
    nested_vals = []
    if custom_field.dependent?
      custom_field.nested_fields.each do |nested_field|
        nested_vals << render_field(nested_field)
      end
    end
    placeholder_array = render_field(custom_field)
    options = placeholder_array[4] || {}
    options = options.merge({ nested: nested_vals })
    set_lookup_field_options(custom_field, options)
    placeholder_array[4] = options
    place_holders[:custom_fields] << placeholder_array

    # Add duplicate entry with field_type: 'text' for lookup fields
    # This allows the same lookup field to be rendered as either a lookup object or text value
    return unless custom_field.respond_to?(:all_lookup_field?) && custom_field.all_lookup_field? && Account.current&.esm_doc_list_view?
    text_placeholder = [
      placeholder_array[0],  # placeholder text
      placeholder_array[1],  # label
      placeholder_array[2],  # description
      placeholder_array[3],  # id
      { field_type: 'text', nested: options[:nested] || [] }
    ]
    place_holders[:custom_fields] << text_placeholder
  end

  def formula_placeholders(item)
    custom_field_placeholders = []
    unless item.new_record?
      item.formula_placeholder_eligible_fields.each do |custom_field|
        custom_field_placeholders << render_formula_ci_field(custom_field)
        if custom_field.has_section?
          custom_field.sec_fields.each do |fld|
            next if fld.rich_text_field? || fld.attachment_field? || fld.formula_field?
            custom_field_placeholders << render_formula_ci_field(fld)
          end
        end
      end
    end

    { service_item: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('formula_default_placeholders') + custom_field_placeholders }
  end

  def custom_validation_placeholders(item)
    custom_field_placeholders = []
    validation_placeholders_field_type_mapping = {}
    unless item.new_record?
      item.custom_validation_placeholder_eligible_fields.each do |custom_field|
         custom_field_placeholder = render_custom_validation_ci_field(custom_field)
         placeholder_key = custom_field_placeholder[0].to_s.gsub(FormService::Formula::FieldConstants::STRIP_PLACEHOLDER_BRACES_REGEX, '')
         validation_placeholders_field_type_mapping[placeholder_key] = custom_field.field_type
         custom_field_placeholders << custom_field_placeholder
        if custom_field.has_section?
          custom_field.sec_fields.each do |fld|
            next if Catalog::ItemFormField::UNSUPPORTED_FIELD_TYPES_CUSTOM_VALIDATION.include?(fld.field_type) || fld.formula_field?
            custom_field_placeholders << render_custom_validation_ci_field(fld)
          end
        end
      end
    end

    {
      placeholder: { service_item: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('custom_validation_default_placeholders') + custom_field_placeholders },
      field_type_mapping: validation_placeholders_field_type_mapping
    }
  end

  def render_formula_ci_field(custom_field)
    # Separate method for formula placeholders to avoid modifying render_ci_field
    return unless custom_field.name
    nested_vals = []
    if custom_field.dependent?
      custom_field.nested_fields.each do |nested_field|
        nested_vals << render_field_for_formula_placeholder(nested_field, true)
      end
    end
    result = render_field_for_formula_placeholder(custom_field)
    result[4] = (result[4] || {}).merge(nested: nested_vals)
    result
  end

  def render_custom_validation_ci_field(custom_field)
    # Separate method for custom validation placeholders to avoid modifying render_ci_field
    return unless custom_field.name
    nested_vals = []
    if custom_field.dependent?
      custom_field.nested_fields.each do |nested_field|
        nested_vals << render_field_for_custom_validation_placeholder(nested_field)
      end
    end
    render_field_for_custom_validation_placeholder(custom_field) << { nested: nested_vals }
  end

  def render_field_for_formula_placeholder(field, is_nested = false)
    # Strip item_id/item_field_id/account_id prefix of custom_field is not needed for formula placeholder
    rindex = field.name&.rindex(/_\d+\z/)
    name = rindex ? field.name[0...rindex] : field.name
    # For nested fields (level 2 and 3), insert cd_ after cf_ prefix to match form_fields API
    name = "cf_cd_#{name[3..]}" if is_nested && name.start_with?('cf_')
    placeholder_text = "{{#{name}}}"
    field_type = determine_field_type_from_field(field, placeholder_text)
    ["{{#{name}}}", field.label, '', "custom_field_#{name}", { field_type: field_type }]
  end

  def render_field_for_custom_validation_placeholder(field)
    # Strip item_id/item_field_id/account_id prefix of custom_field is not needed for custom validation placeholder
    rindex = field.name&.rindex(/_\d+\z/)
    name = rindex ? field.name[0...rindex] : field.name
    ["{{#{name}}}", field.label, '', "custom_field_#{name}"]
  end

  def render_field field
    #Strip item_id/item_field_id/account_id
    rindex = field.name&.rindex(/_\d+\z/)
    name = rindex ? field.name[0...rindex] : field.name
    placeholder_text = "{{custom_field.#{name}}}"
    field_type = determine_field_type_from_field(field, placeholder_text)
    ["{{custom_field.#{name}}}", field.label, "", "custom_field_#{name}", { field_type: field_type }]
  end

  def user_placeholder_fields
    placeholder_arr = Account.current.contact_form.public_contact_fields_from_cache.each_with_object([]) do |user_field, arr|
      if user_field.name.eql?('department')
        field_name = 'department_ids'
      elsif user_field.name.eql?('reporting_manager')
        field_name = 'reporting_manager_id'
      else
        field_name = user_field.name
      end
      arr << ["{{requester.#{field_name}}}", user_field.label, user_field.label, field_name]
    end
    placeholder_options = {logged_in_user: placeholder_arr}
    placeholder_options[:system_placeholder] = [["{{system.queryString}}", t('catalog.category.item.query_string'), t('catalog.category.item.query_string'), "queryString", { field_type: 'text' }]] if Account.current.api_requested_for_lookup?
    placeholder_options
  end

  def document_generator_fields
    hr_data_management_supported = Account.current.old_sandbox? ? false : true
    placeholders = ticket_placeholders(false, hr_data_management_supported).tap do |place_holder_hash|
      place_holder_hash[:problem_fields] = [
        ['{{ticket.problem.workaround}}', I18n.t('admin.placeholders.problem_workaround', module: I18n.t('ticket.problem')), I18n.t('admin.placeholders.problem_workaround', module: I18n.t('ticket.problems')), 'problem_workaround', { field_type: 'paragraph' }],
        ['{{ticket.problem.solution}}', I18n.t('admin.placeholders.problem_solution', module: I18n.t('ticket.problem')), I18n.t('admin.placeholders.problem_solution', module: I18n.t('ticket.problems')), 'problem_solution', { field_type: 'paragraph' }],
        ['{{ticket.problem.last_note}}', I18n.t('admin.placeholders.problem_lastnote', module: I18n.t('ticket.problem')), I18n.t('admin.placeholders.problem_lastnote', module: I18n.t('ticket.problems')), '', { field_type: 'paragraph' }]
      ] if current_account.features_included?(:itil_modules)
      place_holder_hash[:system_fields] = [['{{current_date}}', I18n.t('js_translations.business_rules.filter_component.current_date'), '', 'current_date', { field_type: 'date_time' }]]
    end
    add_last_approval_placeholders(placeholders)
    placeholders[:tickets].push(['{{ticket.id_numeric}}', I18n.t('itil.email_notifications.placeholders.ticket_orginal_id'), I18n.t('itil.email_notifications.placeholders.ticket_orginal_id'), 'id_numeric', { field_type: 'number' }])
    placeholders[:tickets].push(add_placeholders_details('ticket.department_head', 'itil.departments.department_head',  'department_head_name'))
    if !Account.current.old_sandbox?
      additional_information_group = Account.current.user_additional_info_field_group
      placeholders[:requester][additional_information_group.id.to_s][:placeholders].push(add_placeholders_details('ticket.requester.reporting_manager', 'user.reporting_manager',  'reporting_manager'))
      placeholders[:requester][additional_information_group.id.to_s][:placeholders].push(['{{ticket.requester.id}}', CustomTranslate.by_strategy('admin.placeholders.requester_id'), '', 'requester_id', { field_type: 'text' }])
      placeholders[:requested_for][additional_information_group.id.to_s][:placeholders].push(add_placeholders_details('ticket.actual_requester.reporting_manager', 'user.reporting_manager',  'reporting_manager'))
      placeholders[:requested_for][additional_information_group.id.to_s][:placeholders].push(['{{ticket.actual_requester.id}}', I18n.t('admin.placeholders.requested_for_id'), '', 'requested_for_id', { field_type: 'text' }])
    else
      placeholders[:requester].push(add_placeholders_details('ticket.requester.reporting_manager', 'user.reporting_manager', 'reporting_manager'))
      placeholders[:requested_for].push(add_placeholders_details('ticket.actual_requester.reporting_manager', 'user.reporting_manager',  'reporting_manager'))
    end
    associated_asset_placeholders("ticket",  placeholders[:tickets])
    placeholders[:tickets].push(['{{ticket.total_billable_hrs}}', I18n.t('admin.placeholders.billable_hrs'), '', 'total_billable_hrs', { field_type: 'number' }])
    placeholders[:tickets].push(['{{ticket.total_non_billable_hrs}}', I18n.t('admin.placeholders.non_billable_hrs'), '', 'total_non_billable_hrs', { field_type: 'number' }])
    placeholders[:tickets].push(['{{ticket.acknowledged_by.name}}', I18n.t('admin.placeholders.acknowledged_by_name'), '', 'acknowledged_by_name', { field_type: 'text' }]) if Account.current.oncall_scheduling_enabled?
    nested_vals = [['{{ticket.created_at_iso}}', I18n.t('itil.change.filers.sort_fields.created_at_iso'), '', 'created_at_iso', { field_type: 'text' }]]
    placeholders[:ticket_fields].push(['{{ticket.created_at}}', I18n.t('itil.change.filers.sort_fields.date_created'), '', 'created_at', { nested: nested_vals, field_type: 'date_time' }])
    add_requester_placeholders(placeholders, :ticket, hr_data_management_supported)
    nested_date_time = [['{{current_date_and_time_iso}}', I18n.t('admin.placeholders.current_date_and_time_iso'), "", 'current_date_and_time_iso', { field_type: 'text' }]]
    placeholders[:system_fields].push(['{{current_date_and_time}}', I18n.t('admin.placeholders.current_date_and_time'), '', 'current_date_and_time', { nested: nested_date_time, field_type: 'text' }])

    add_lookup_placeholders(placeholders, hr_data_management_supported) if Account.current&.esm_doc_list_view?

    placeholders
  end

  def add_lookup_placeholders(placeholders, hr_data_management_supported)
    all_users_placeholders = lookup_placeholders_for_document_generator
    placeholders[:tickets] ||= []
    placeholders[:tickets].concat(all_users_placeholders[:tickets]) if all_users_placeholders[:tickets]
    placeholders[:ticket_fields] ||= []
    placeholders[:ticket_fields].concat(all_users_placeholders[:ticket_fields]) if all_users_placeholders[:ticket_fields]

    add_user_lookup_placeholders(placeholders, :requester, all_users_placeholders[:requester], hr_data_management_supported)
    add_user_lookup_placeholders(placeholders, :requested_for, all_users_placeholders[:requested_for], hr_data_management_supported)
  end

  def add_user_lookup_placeholders(placeholders, user_key, user_placeholders, hr_data_management_supported)
    return unless user_placeholders

    if hr_data_management_supported
      additional_information_group = Account.current.user_additional_info_field_group
      placeholders[user_key] ||= {}
      placeholders[user_key][additional_information_group.id.to_s] ||= { placeholders: [] }
      placeholders[user_key][additional_information_group.id.to_s][:placeholders].concat(user_placeholders)
    else
      placeholders[user_key] ||= []
      placeholders[user_key].concat(user_placeholders)
    end
  end

  def lookup_placeholders_for_document_generator
    {
      tickets: [
        ['{{ticket.agent}}', I18n.t('module_names.Agent'), '', 'ticket_agent', { field_type: 'lookup', data_source: 5 }],
        ['{{ticket.department_head}}', I18n.t('itil.departments.department_head'), '', 'ticket_department_head', { field_type: 'lookup', data_source: 5 }]
      ],
      requester: [
        ['{{ticket.requester}}', I18n.t('module_names.Requester'), '', 'ticket_requester', { field_type: 'lookup', data_source: 5 }],
        ['{{ticket.requester.reporting_manager}}', I18n.t('user.reporting_manager'), '', 'ticket_requester_reporting_manager', { field_type: 'lookup', data_source: 5 }],
        ['{{ticket.requester.location_name}}', I18n.t('itil.email_notifications.placeholders.requester_location_name'), '', 'ticket_requester_location_name', { field_type: 'lookup', data_source: 1 }]
      ],
      requested_for: [
        ['{{ticket.actual_requester}}', I18n.t('js_translations.default_field_labels.requested_for'), '', 'ticket_actual_requester', { field_type: 'lookup', data_source: 5 }],
        ['{{ticket.actual_requester.reporting_manager}}', I18n.t('user.reporting_manager'), '', 'ticket_actual_requester_reporting_manager', { field_type: 'lookup', data_source: 5 }],
        ['{{ticket.actual_requester.location_name}}', I18n.t('itil.email_notifications.placeholders.requested_for_location_name'), '', 'ticket_actual_requester_location_name', { field_type: 'lookup', data_source: 1 }]
      ]
    }
  end

  def add_last_approval_placeholders(placeholders)
    # delete approval_comments placeholder from tickets as it will be rendered as a HTML table which is not suitable in document placeholders
    approval_comments_index = placeholders[:tickets].find_index { |ticket| ticket[0] == '{{approval.comments}}' }
    placeholders[:tickets].delete_at(approval_comments_index)

    # find the last_approver_name placeholder and add last_approval_remark and last_approval_status placeholders to be in its nested dropdown
    last_approver_index = placeholders[:tickets].find_index { |ticket| ticket[0] == '{{approval.last_approver_name}}' }
    nested_placeholder_data_index = placeholders[:tickets][last_approver_index].find_index { |placeholder_data| placeholder_data.is_a?(Hash) && placeholder_data[:nested] }

    add_nested_placeholders_under_last_approver_name(placeholders, last_approver_index, nested_placeholder_data_index, 'last_approval_remark')
    add_nested_placeholders_under_last_approver_name(placeholders, last_approver_index, nested_placeholder_data_index, 'last_approval_status')
  end

  def add_nested_placeholders_under_last_approver_name(placeholders, last_approver_index, nested_placeholder_data_index, placeholder_name)
    nested_placeholder = ["{{approval.#{placeholder_name}}}", I18n.t("itil.email_notifications.placeholders.#{placeholder_name}"), I18n.t("itil.email_notifications.placeholders.#{placeholder_name}"), placeholder_name]
    # Determine field_type based on regex patterns: remarks -> paragraph, status -> text
    nested_field_type = placeholder_name.include?('remark') ? 'paragraph' : 'text'
    placeholders[:tickets][last_approver_index][nested_placeholder_data_index][:nested].push(nested_placeholder << { field_type: nested_field_type })
  end

  def determine_field_type_from_field(field, placeholder_text)
    return 'date_time' if placeholder_text.to_s.include?('_iso')
    return 'text' unless field.respond_to?(:field_type)

    field_type = field.field_type.to_s.sub(/^custom_/, '')
    field_type = DocumentTemplateForm::FIELD_TYPE_MAPPING[field_type] || field_type

    DocumentTemplateForm::CUSTOM_FIELDS_SUPPORTED.include?(field_type.to_sym) ? field_type : DocumentTemplateForm::TYPE_TO_NAME[1]
  end

  def default_clients_options
    [
      [I18n.t('catalog.category.item.applicable_to.none'), 'none'],
      [I18n.t('catalog.category.item.applicable_to.all_clients'), 'all_clients'],
      [I18n.t('catalog.category.item.applicable_to.specific_clients'), 'specific_clients']
    ]
  end

  def load_selected_requester_groups_data(item, include_workspace = false)
    # Load selected requester group names with workspace info for autocomplete initialization
    selected_requester_groups = []

    # Return early if @item is not present, ensuring instance variable is initialized
    return selected_requester_groups unless item && item.id

    requester_group_visibilities = item.requester_group_visibilities
    return selected_requester_groups if requester_group_visibilities.empty?

    # Single query to fetch all requester groups with workspaces
    group_ids = requester_group_visibilities.pluck(:group_id)
    requester_groups = Itil::RequesterGroup
    requester_groups = requester_groups.includes(:workspace) if include_workspace
    requester_groups = requester_groups.where(id: group_ids, account_id: current_account.id).index_by(&:id)

    return selected_requester_groups if requester_groups.empty?
    # Build selected groups array using the cached results
    selected_requester_groups = group_ids.filter_map do |id|
      requester_group = requester_groups[id]
      {
        id: requester_group.id,
        name: CGI.unescapeHTML(requester_group.name),
      }.tap do |group|
        group[:workspace] = {
          id: requester_group.workspace.display_id,
          name: requester_group.workspace.name
        } if include_workspace
      end
    end
    selected_requester_groups
  end
end
