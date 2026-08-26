# frozen_string_literal: true

workspace = Workspace.current
account = Account.current
SEED_DATA = DocumentTemplateFormFieldTypesSeedData::SEED_DATA
TYPE_MAP = DocumentTemplateFormFieldTypesSeedData::TYPE_MAP
LOOKUP_DATA_SOURCE = DocumentTemplateFormFieldTypesSeedData::LOOKUP_DATA_SOURCE

def self.normalize_label_for_match(label)
  DocumentTemplateFormFieldTypesSeedData.normalize_label_for_match(label)
end

def self.build_label_to_row(template_rows)
  DocumentTemplateFormFieldTypesSeedData.build_label_to_row(template_rows)
end

def self.seed_workspace_name_for(workspace_type)
  case workspace_type.to_s
  when 'hr' then 'HR'
  when 'it' then 'IT'
  when 'facilities' then 'Facilities'
  when 'finance' then 'Finance'
  when 'legal' then 'Legal'
  when 'all_purpose', 'general' then 'General'
  else
    Workspace.current.name
  end
end

def self.seed_form_field_types_for_template(template, workspace_type)
  DocumentGenerator::FormHelper.sync_default_form(template) if template.form.blank?

  seed_workspace_name = seed_workspace_name_for(workspace_type)
  template_rows = SEED_DATA.select do |row|
    row[0].to_s == seed_workspace_name && row[1].to_s == template.name.to_s && row[2].to_s.strip.present?
  end
  return if template_rows.blank?

  form = template.reload.form
  return if form.blank?

  apply_form_field_types_from_seed(form, template_rows)
  form.save!
end

def self.apply_form_field_types_from_seed(form, template_rows)
  label_to_row = build_label_to_row(template_rows)
  form.fields.each do |field|
    update_attrs = build_seed_field_update_attrs(field, label_to_row)
    form.update_field(field.id, update_attrs, false) if update_attrs
  end
end

def self.build_seed_field_update_attrs(field, label_to_row)
  row = label_to_row[field.label] || label_to_row[normalize_label_for_match(field.label)]
  return nil unless row

  _ws, _template, _label, data_type, display_name = row
  data_type_norm = data_type.to_s.strip.downcase
  type_key = TYPE_MAP[data_type_norm]
  return nil unless type_key

  type_id = DocumentTemplateForm::NAME_TO_TYPE[type_key]
  update_attrs = { type: type_id }

  if type_key == :lookup
    ds_token = LOOKUP_DATA_SOURCE[data_type_norm]
    return nil unless ds_token

    ds_id = ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[ds_token]
    display_attr = (display_name.present? && display_name != '-') ? display_name.strip : 'name'
    update_attrs[:field_options] = (field.field_options || {}).symbolize_keys.merge(
      data_source: ds_id.to_s,
      link: DocumentTemplateForm::LOOKUP_CHOICES_LINK,
      display_attribute: display_attr
    )
  end

  update_attrs
end

# rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize
def self.generate_document_template_with_s3file(doc, workspace_type)
  s3_object = fetch_s3_object(doc[1])
  file_body = s3_object.get.body.read
  file_contents = Base64.strict_encode64(file_body)
  file_attributes = {
    content: "data:#{s3_object.content_type};base64,#{file_contents}",
    content_updated_at: Time.now.to_i,
    content_file_name: "#{doc[0]}.docx",
    content_file_size: s3_object.content_length,
    content_content_type: s3_object.content_type
  }

  pdf_file_attributes = prepare_pdf_attributes(doc[1])

  DocumentTemplate.seed(:account_id, :name, :workspace_id, true) do |doc_template|
    populate_document_template(doc_template, doc, file_attributes)
  end

  template = DocumentTemplate.find_by(account_id: account.id, name: doc[0], workspace_id: workspace_id)
  if template.present?
    result = DocumentGenerator::PlaceholderUtils.extract_placeholders_from_docx_new(template.attachment)
    template.placeholders = result.value if result.success?
    template.save! if template.changed?

    seed_form_field_types_for_template(template, workspace_type) if Account.current.esm_doc_list_view?

    if pdf_file_attributes.present?
      pdf_attachment = Account.current.itil_attachments.document_template.build(pdf_file_attributes)
      pdf_attachment.attachable = template
      pdf_attachment.save!
      template.extract_and_store_page_dimensions_from_pdf(pdf_attachment)
      template.save! if template.changed?
    end
  end
rescue => e
  Rails.logger.error "Failed to generate document template for #{doc[0]}: #{e.message}"
end
# rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize

def self.fetch_s3_object(key)
  CloudAdapter::Storage.get_object(key, S3_CONFIG[:bucket])
end

def self.populate_document_template(doc_template, doc, file_attributes)
  doc_template.account_id = account.id
  doc_template.name = doc[0]
  doc_template.state = DocTemplate::Constants::TEMPLATE_STATE[:inactive]
  doc_template.workspace_id = workspace_id
  doc_template.attachment = Account.current.itil_attachments.document_template.build(file_attributes)
  doc_template.configs = signature_config_for(doc[1])
  doc_template.delete_documents_on_ticket_delete = true
end

def self.seed_workspace_template_data(workspace_templates, workspace_type)
  workspace_templates.each do |doc|
    begin
      generate_document_template_with_s3file(doc, workspace_type)
    rescue => e
      Rails.logger.info "Workspace Fixtures failed while seeding document template for #{doc[0]}: #{e.message} - Backtrace: #{e.backtrace}"
    end
  end
end

def self.seed_workspace_templates(workspace_type)
  templates = DocTemplate::Constants::TEMPLATES_BY_WORKSPACE[workspace_type]
  if templates
    seed_workspace_template_data(templates, workspace_type)
  else
    Rails.logger.info "No templates found for workspace type: #{workspace_type}"
  end
end

def self.signature_config_for(doc_path)
  signature_info = signature_info_for(doc_path)
  signature_info ? { signature_info: [signature_info] } : nil
end

def self.prepare_pdf_attributes(docx_path)
  pdf_path = docx_path.sub(/\.docx$/, '.pdf')
  pdf_s3_object = fetch_s3_object(pdf_path)

  pdf_contents = Base64.strict_encode64(pdf_s3_object.get.body.read)
  {
    content: "data:#{pdf_s3_object.content_type};base64,#{pdf_contents}",
    content_updated_at: Time.now.to_i,
    content_file_name: "#{File.basename(docx_path, '.docx').tr(' ', '_')}.pdf",
    content_file_size: pdf_s3_object.content_length,
    content_content_type: pdf_s3_object.content_type,
    attachment_data: DocumentTemplate::PDF_ATTACHMENT_DESC
  }
rescue => e
  Rails.logger.info "PDF not found in S3 at #{pdf_path}, skipping PDF attachment: #{e.message}"
  nil
end

def self.signature_info_for(doc_path)
  signature_configs = {
    DocTemplate::Constants::EXPENSE_REIMBURSEMENT_DOC_PATH => { x: 74.528, y: 681.5769230769231 },
    DocTemplate::Constants::CREDIT_CARD_USAGE_DOC_PATH => { x: 72.896, y: 595.0879120879121 },
    DocTemplate::Constants::NDA_DOC_PATH => { x: 72.352, y: 620.6538461538462 }
  }

  config = signature_configs[doc_path]
  return nil unless config

  build_signature_info(config)
end

def self.build_signature_info(config)
  {
    'name' => 'Signature',
    'id' => 1,
    'x' => config[:x],
    'y' => config[:y],
    'height' => 22.846153846153847,
    'width' => 108.8,
    'page' => 1,
    'order' => 0
  }
end

begin
  send(:seed_workspace_templates, Current.workspace_creation_seeding[:template_type].to_sym) if !Workspace.current.cloned_workspace?
rescue => e
  Rails.logger.info "Workspace Fixtures failed while seeding document template #{e&.message} and backtrace #{e&.backtrace}"
end
