# encoding: utf-8
class Helpdesk::Ticket
  module Esv2Methods
    extend ActiveSupport::Concern

  # Trigger push to ES only if ES fields updated
  #
  def esv2_fields_updated?
    @model_changes && (@model_changes.keys & esv2_columns).any?
  end
  
  # Columns to observe for model_changes
  #
  def esv2_columns
    @@ticket_es_columns ||= [:subject, :description, :requester_id, :to_emails, :cc_email, :priority,
                      :status, :ticket_type, :responder_id, :group_id, :source, :due_by,
                      :frDueBy, :spam, :deleted, :status_stop_sla_timer, :status_deleted, :multi_select_changes, :resolution_notes,
                      :tags_added, :tags_removed, :internal_group_id, :internal_agent_id, ::TicketConstants::DEPARTMENT_ID_COLUMN, :additional_data_changes
                    ].concat(esv2_ff_columns)
    v2_columns = @@ticket_es_columns
    v2_columns.concat([:category, :sub_category, :item_category]) if account.features_included?(:default_category)
    v2_columns.concat([:urgency, :impact]) if account.urgency_impact_present?
    v2_columns << :workspace_id
    v2_columns << :created_by
    v2_columns
  end

  # Flexifield columns supported in V2
  #
  def esv2_ff_columns
    @@esv2_flexi_txt_cols ||= Flexifield.column_names.select { |v| v =~ /(ffs_(0[1-9]|[1-7][0-9]|80|148|149|150)|ff_text(0[1-9]|10)|ff_int(0[1-9]|1[0-9]|20)|ff_boolean(0[1-9]|10)|ff_date(0[1-9]|1[0-9]|2[0-5])|ff_decimal(0[1-9]|10))$/ }.map(&:to_sym)
  end

  def esv2_additional_data_columns
    @@esv2_additional_data_columns ||= ::Import::CustomField::GLOBAL_FIELD_COLUMNS.slice(:custom_date, :custom_decimal, :custom_number).values.flatten.uniq
  end

  # Custom json used by ES v2
  #
  def to_esv2_json
    parameters = {
      root: false,
      tailored_json: true,
      methods: [
                  :department_id, :description, :es_cc_emails, :es_from, :es_fwd_emails, :human_display_id, :to_emails,
                  :itil_ticket_hierarchy, :itil_ticket_change_cause_id, :itil_ticket_change_id, :itil_ticket_problem_id,
                  :itil_ticket_project_id, :approval_status_id, :requested_for_id, :ticket_states_agent_responded_at, :ticket_states_closed_at,
                  :ticket_states_requester_responded_at, :ticket_states_resolved_at, :ticket_states_status_updated_at, :ticket_type_id, 
                  :status_stop_sla_timer, :status_deleted, :tag_names, :tag_ids, :watcher_ids, :post_incident_report_display_id, :post_incident_report_state
               ],
      only: [
              :account_id, :created_at, :deleted, :display_id, :group_id, :due_by, :priority, :subject,
              :responder_id, :requester_id, :status, :spam, :updated_at, :source, :frDueBy
            ]
    }
    parameters[:only] << :workspace_id
    parameters[:only] << :category << :sub_category << :item_category if account.features_included?(:default_category)
    parameters[:only] << :urgency << :impact if account.urgency_impact_present?
    parameters[:only] << :created_by
    parameters[:methods] << :created_by
    parameters[:methods] << :xla_score << :xla_score_level << :reliability_score << :reliability_score_level << :effort_score << :effort_score_level << :quality_score << :quality_score_level if account.itsm_ticket_xla_policy?
    preprocess_custom_fields
    parameters[:methods] << :custom_dropdown_tags << :custom_dropdown_values << :custom_paragraphs << :custom_boolean_tags << :ff_single_line_tf
    as_json(parameters, false).merge(attachments: es_v2_attachments, workspace_id: workspace_id, resolution_notes: resolution_notes_data).merge(ticket_doc_ms_fields).merge(esv2_custom_attributes).to_json
  end
  
  def ticket_type_id
    ::TicketConstants::ESM_TICKET_TYPES_BY_NAME[ticket_type]
  end
  # Flexifield denormalized
  def esv2_custom_attributes
    ff_json = flexifield.as_json(root: false, only: esv2_ff_columns)
    return ff_json if ticket_additional_data.blank?
    additional_values = ticket_additional_data.as_json(root: false, only: esv2_additional_data_columns)
    ff_json.merge(additional_values)
  end

  # ES v2 specific methods
  def es_v2_attachments
    attachments.map(&:content_file_name)
  end

  # Itil ticket attribute methods
  %w(hierarchy project_id).each do |attribute|
    define_method("itil_ticket_#{attribute}") do
      self.itil_ticket.send("#{attribute}")
    end
  end

  # itil_ticket_change_id, itil_ticket_change_cause_id, itil_ticket_problem_id
  %w(change change_cause ).each do |attribute|
    define_method("itil_ticket_#{attribute}_id") do
      safe_send("#{attribute.to_s.pluralize}_attribute_for_getter" , skip_multiple: true)
    end
  end

  def itil_ticket_problem_id
    problems_attribute_for_getter
  end

  # Ticket States attribute methods
  %w(resolved_at closed_at agent_responded_at requester_responded_at status_updated_at).each do |attribute|
    define_method("ticket_states_#{attribute}") do
      self.ticket_states.send("#{attribute}")
    end
  end

  def status_stop_sla_timer
    ticket_status.stop_sla_timer
  end

  def approval_status_id
    approval_status
  end

  def requested_for_id
    requested_for
  end

  def status_deleted
    ticket_status.deleted
  end

  def tag_names
    tags.map(&:name)
  end

  def tag_ids
    tags.map(&:id)
  end

  ##########################
  ### V1 Cluster methods ###
  ##########################

  #
  def es_flexifield_columns
    @@es_flexi_txt_cols ||= Flexifield.column_names.select { |v| v =~ /^ff/ }
  end

  # _Note_: Will be deprecated and removed in near future
  #
  def es_from
    from_email
  end

  # Being re-used in V2
  #
  def es_cc_emails
    cc_email_hash[:cc_emails] if cc_email_hash
  end

  # Being re-used in V2
  #
  def es_fwd_emails
    cc_email_hash[:fwd_emails] if cc_email_hash
  end

  def custom_field_data
    preprocess_custom_fields
    {
      custom_dropdown_tags: custom_dropdown_tags,
      custom_dropdown_values: custom_dropdown_values,
      custom_paragraphs: custom_paragraphs,
      custom_boolean_tags: custom_boolean_tags,
      ff_single_line_tf: ff_single_line_tf
    }
  end

  def preprocess_custom_fields
    @custom_dropdown_values, @custom_dropdown_tags = [], []
    workspace.custom_dropdown_fields_from_cache.each do |field|
      choice = find_choice(field, field.level1_choices) # todo: ESM enabled choices.
      add_custom_dropdown_values(field, choice)
    end
    custom_nested_fields
    custom_text_fields
  end

  def custom_dropdown_tags
    @custom_dropdown_tags
  end

  def custom_dropdown_values
    @custom_dropdown_values
  end

  def custom_boolean_tags
    custom_boolean_tags = Flexifield.column_names.each_with_object([]) { |column_name, bool_true_columns| bool_true_columns << column_name if column_name =~ /^ff_boolean/ && flexifield[column_name].present? }
    Import::CustomField::GLOBAL_FIELD_COLUMNS[:custom_checkbox].each_with_object(custom_boolean_tags) { |column_name, bool_true_columns| bool_true_columns << column_name if ticket_additional_data&.safe_send(column_name).present? }
  end

  def custom_paragraphs
    paragraph_values = Flexifield.column_names.each_with_object([]) { |column_name, paragraph_values| paragraph_values << flexifield[column_name] if column_name =~ /^ff_text/ && flexifield[column_name].present? }
    additional_para_values(paragraph_values) if non_filterable_data.present?
    paragraph_values
  end

  def ff_single_line_tf
    single_line_texts = Flexifield.column_names.each_with_object([]) { |column_name, single_line_texts| single_line_texts << CGI.unescapeHTML(flexifield[column_name]) if column_name =~ /^ffs/ && flexifield[column_name].present? }
    Import::CustomField::GLOBAL_FIELD_COLUMNS[:custom_dropdown].each_with_object(single_line_texts) { |column_name, single_line_texts| single_line_texts << CGI.unescapeHTML(ticket_additional_data.safe_send(column_name)) if ticket_additional_data&.safe_send(column_name).present? }
    @preferred_col_json ||= {}
    non_filterable_data&.text_blob&.each do |column_name, value|
      if (column_name.starts_with?(Import::CustomField::NON_FF_VIR_COL_PREFIX[:text]) || column_name.starts_with?(Import::CustomField::NON_FF_VIR_COL_PREFIX[:global_text])  ) && value.present?
        single_line_texts << CGI.unescapeHTML(value)
        column_name = column_name.gsub(Import::CustomField::NON_FF_VIR_COL_PREFIX[:text], Import::CustomField::NON_FF_OLD_COL_PREFIX[:text]) # todo: mohana check here
        @preferred_col_json[column_name] = value
      end
    end
    single_line_texts.uniq!
    single_line_texts
  end

  def watcher_ids
    subscriptions.map(&:user_id)
  end

  # can be cleaned up once we move indexing from api to central
  def post_incident_report_display_id
    post_incident_report&.display_id
  end

  def post_incident_report_state
    post_incident_report&.state_before_type_cast
  end

  def ticket_doc_ms_fields
    ms_hash = {}
    begin
      RequestStore.store[:search_results] = true # to send unassigned values in lookup fields
      ms_hash[:custom_multi_select_dropdown_tags] = multi_select_hash[:ids]
      ms_hash[:custom_multi_select_dropdowns] = multi_select_hash[:values]
    ensure
      RequestStore.store[:search_results] = nil
    end
    ms_hash
  end

  private

  def custom_nested_fields
    workspace.nested_fields_from_cache.each do |field|
      choice = find_choice(field, field.level1_choices)
      add_custom_dropdown_values(field, choice)
      field.nested_ticket_fields.each do |nested_field|
        choice = find_choice(nested_field, Array(choice&.sub_picklist_values))
        add_custom_dropdown_values(nested_field, choice)
      end
    end
  end

  def add_custom_dropdown_values(field, choice)
    if choice.blank?
      @custom_dropdown_values << "#{field.id}#{separator}#{field.level || 1}#{separator}#{Search::Utils::UNASSIGNED_VALUE}"
    else
      @custom_dropdown_values << "#{field.id}#{separator}#{field.level || 1}#{separator}#{CGI.unescapeHTML(choice.value)}"
      @custom_dropdown_tags << choice.display_id
    end
  end

  def custom_text_fields
    text_fields_data = non_filterable_data&.text_blob
    return if text_fields_data.blank?
    workspace.ticket_fields_only.where(field_type: 'custom_text').each do |text_field|
      value = text_fields_data.fetch(text_field.prefered_ff_col, nil)
      @custom_dropdown_values << "#{text_field.id}#{separator}1#{separator}#{CGI.unescapeHTML(value)}" if value.present?
    end
  end

  def additional_para_values(paragraph_values)
    @preferred_col_json ||= {}
    non_filterable_data.class.column_names.each do |column_name|
      if column_name =~ /^cpf_/ && non_filterable_data[column_name].present?
        paragraph_values << non_filterable_data[column_name]
        old_column_name = column_name.gsub(Import::CustomField::NON_FF_VIR_COL_PREFIX[:paragraph], Import::CustomField::NON_FF_OLD_COL_PREFIX[:paragraph]) # todo: mohana check here
        @preferred_col_json[old_column_name] = non_filterable_data[column_name]
      end
    end
    non_filterable_data&.paragraph_blob&.each { |key, value| paragraph_values << value if key.starts_with?(Import::CustomField::NON_FF_VIR_COL_PREFIX[:paragraph]) || key.starts_with?(Import::CustomField::NON_FF_VIR_COL_PREFIX[:global_paragraph]) }
  end

  def es_index_fields_changed?
    attribute_fields = [:workspace_id, :subject, :description, :responder_id, :group_id, :requester_id, TicketConstants::DEPARTMENT_ID_COLUMN, :resolution_notes, :updated_at,
      :status, :spam, :deleted, :source, :priority, :due_by, :to_emails, :cc_email, :ticket_type, :category, :sub_category, :item_category, :tags_removed, :tags_added, :frDueBy, :multi_select_changes, :additional_data_changes, :non_filterable_tf_changes ]
    attribute_fields << :urgency << :impact if account.urgency_impact_present?
    include_fields = es_flexifield_columns.map(&:to_sym)
    all_fields = attribute_fields | include_fields
    (@model_changes.keys & all_fields).any?
  end

  def find_choice(field, possible_choices)
    value = field.try(:global_field?) ? ticket_additional_data&.safe_send(field.prefered_ff_col) : flexifield[field.flexifield_def_entry.flexifield_name]
    return nil if value.blank?
    possible_choices.index_by { |choice| CGI.unescapeHTML(choice.value) }&.safe_send(:[], CGI.unescapeHTML(value))
  end

  def separator
    Search::Utils::FIELD_ID_VALUE_SEPARATOR
  end
  end
end
