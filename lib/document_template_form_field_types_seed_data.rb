# frozen_string_literal: true

# Shared seed data/constants for document template form field type seeding.
# Used by both:
# - db/migrate/20260219120000_seed_document_template_form_field_types.rb
# - db/itil/fixtures/workspaces/10892w_document_template.rb
module DocumentTemplateFormFieldTypesSeedData
  SEED_DATA = [
    ['HR', 'Employee verification letter', "Today's Date", 'Date', '-'],
    ['HR', 'Employee verification letter', 'Bank Name', 'String', '-'],
    ['HR', 'Employee verification letter', 'Bank address line 1', 'String', '-'],
    ['HR', 'Employee verification letter', 'Bank address line 2', 'String', '-'],
    ['HR', 'Employee verification letter', 'Bank address line 3', 'String', '-'],
    ['HR', 'Employee verification letter', 'Bank address line 4', 'String', '-'],
    ['HR', 'Employee verification letter', "Employee's name", 'Dropdown Lookup field -> user', 'name'],
    ['HR', 'Employee verification letter', 'Start Date', 'Date', '-'],
    ['HR', 'Employee verification letter', 'salary', 'Number', '-'],
    ['HR', 'Employee verification letter', 'Contact Number', 'Number', '-'],
    ['HR', 'Travel letter for VISA', 'Date', 'Date', '-'],
    ['HR', 'Travel letter for VISA', 'Embassy Name', 'String', '-'],
    ['HR', 'Travel letter for VISA', 'Embassy Address Line 1', 'String', '-'],
    ['HR', 'Travel letter for VISA', 'Embassy Address Line 2', 'String', '-'],
    ['HR', 'Travel letter for VISA', 'Employee Name', 'Dropdown Lookup field -> user', 'name'],
    ['HR', 'Travel letter for VISA', 'Job Title', 'String', '-'],
    ['HR', 'Travel letter for VISA', 'He/She/They', 'String', '-'],
    ['HR', 'Travel letter for VISA', 'Start Date', 'Date', '-'],
    ['HR', 'Travel letter for VISA', 'Destination Country', 'String', '-'],
    ['HR', 'Travel letter for VISA', 'Start Travel Date', 'Date', '-'],
    ['HR', 'Travel letter for VISA', 'End Travel Date', 'Date', '-'],
    ['HR', 'Travel letter for VISA', 'Contact Number', 'Number', '-'],
    ['HR', 'Employment Offer letter', 'Date', 'Date', '-'],
    ['HR', 'Employment Offer letter', "Candidate's Name", 'String', '-'],
    ['HR', 'Employment Offer letter', "Candidate's Address", 'String', '-'],
    ['HR', 'Employment Offer letter', 'Job Title', 'String', '-'],
    ['HR', 'Employment Offer letter', 'Department', 'String', '-'],
    ['HR', 'Employment Offer letter', "Reporting manager's Name", 'String', '-'],
    ['HR', 'Employment Offer letter', 'Proposed Start Date', 'Date', '-'],
    ['HR', 'Employment Offer letter', 'Salary Amount', 'Number', '-'],
    ['HR', 'Employment Offer letter', "Candidate's Full Name", 'String', '-'],
    ['Legal', 'NDA', 'Date', 'Date', '-'],
    ['Legal', 'NDA', 'Employee name', 'Dropdown Lookup field -> user', 'User name'],
    ['Legal', 'Corporate credit card usage terms', 'Date', 'Date', '-'],
    ['Legal', 'Corporate credit card usage terms', 'Employee name', 'Dropdown Lookup field -> user', 'name'],
    ['Facilities', 'Corporate credit card usage terms', 'Date', 'Date', '-'],
    ['Facilities', 'Corporate credit card usage terms', 'Employee name', 'Dropdown Lookup field -> user', 'name'],
    ['Facilities', 'Visitor form', 'Date', 'Date', '-'],
    ['Facilities', 'Visitor form', 'Employee name', 'Dropdown Lookup field -> user', 'name'],
    ['Facilities', 'Visitor form', "Visitor's Name", 'String', '-'],
    ['Facilities', 'Visitor form', "Visitor's Full Name", 'String', '-'],
    ['Facilities', 'Visitor form', 'Date Time', 'Date Time', '-'],
    ['Facilities', 'Visitor form', 'Estimated Time', 'String', '-'],
    ['Facilities', 'Visitor form', 'Reason for the Visit', 'String', '-'],
    ['Facilities', 'Visitor form', 'Your Name', 'String', '-'],
    ['Facilities', 'Visitor form', 'Special requirements e.g., parking, equipment access, etc.', 'String', '-'],
    ['Facilities', 'Visitor form', 'specific areas, if applicable', 'String', '-'],
    ['Finance', 'Expense reimbursement letter', 'Date', 'Date', '-'],
    ['Finance', 'Expense reimbursement letter', "Employee's name", 'Dropdown Lookup field -> user', 'name'],
    ['Finance', 'Expense reimbursement letter', 'Project Name', 'String', '-'],
    ['Finance', 'Expense reimbursement letter', 'Date of Request', 'Date', '-'],
    ['Finance', 'Expense reimbursement letter', 'Expense Item 1', 'String', '-'],
    ['Finance', 'Expense reimbursement letter', 'Expense Item 2', 'String', '-'],
    ['Finance', 'Expense reimbursement letter', 'Expense Item 3', 'String', '-'],
    ['Finance', 'Expense reimbursement letter', 'Brief description 1', 'String', '-'],
    ['Finance', 'Expense reimbursement letter', 'Brief description 2', 'String', '-'],
    ['Finance', 'Expense reimbursement letter', 'Brief description 3', 'String', '-'],
    ['Finance', 'Expense reimbursement letter', 'Amount 1', 'Number', '-'],
    ['Finance', 'Expense reimbursement letter', 'Amount 2', 'Number', '-'],
    ['Finance', 'Expense reimbursement letter', 'Amount 3', 'Number', '-'],
    ['Finance', 'Expense reimbursement letter', 'Total Amount', 'Number', '-'],
    ['Finance', 'Expense reimbursement letter', 'Payment Date', 'Date', '-'],
    ['Finance', 'Corporate credit card usage terms', 'Date', 'Date', '-'],
    ['Finance', 'Corporate credit card usage terms', 'Employee name', 'Dropdown Lookup field -> user', 'name'],
    ['IT', 'Acceptable terms of use of an asset', 'Date', 'Date', '-'],
    ['IT', 'Acceptable terms of use of an asset', 'Asset name', 'String', '-'],
    ['IT', 'Acceptable terms of use of an asset', 'Employee name', 'Dropdown Lookup field -> user', 'name'],
    ['IT', 'New Software access request', 'Date', 'Date', '-'],
    ['IT', 'New Software access request', 'Application name', 'String', '-'],
    ['IT', 'New Software access request', 'Employee name', 'Dropdown Lookup field -> user', 'name'],
    ['IT', 'New Software access request', 'Access level', 'String', '-'],
    ['IT', 'New Software access request', 'purpose', 'String', '-'],
    ['General', 'Employee verification letter', 'Date', 'Date', '-'],
    ['General', 'Employee verification letter', "Today's Date", 'Date', '-'],
    ['General', 'Employee verification letter', 'Bank Name', 'String', '-'],
    ['General', 'Employee verification letter', 'Bank address line 1', 'String', '-'],
    ['General', 'Employee verification letter', 'Bank address line 2', 'String', '-'],
    ['General', 'Employee verification letter', 'Bank address line 3', 'String', '-'],
    ['General', 'Employee verification letter', 'Bank address line 4', 'String', '-'],
    ['General', 'Employee verification letter', "Employee's name", 'Dropdown Lookup field -> user', 'name'],
    ['General', 'Employee verification letter', 'Start Date', 'Date', '-'],
    ['General', 'Employee verification letter', 'salary', 'Number', '-'],
    ['General', 'Employee verification letter', 'Contact Number', 'Number', '-'],
    ['General', 'Training request approval', 'Date', 'Date', '-'],
    ['General', 'Training request approval', 'Employee name', 'Dropdown Lookup field -> user', 'name'],
    ['General', 'Training request approval', 'Training Program Name', 'String', '-'],
    ['General', 'Training request approval', 'City, Country', 'String', '-'],
    ['General', 'Training request approval', 'Start Date', 'Date', '-'],
    ['General', 'Training request approval', 'End Date', 'Date', '-'],
    ['General', 'Training request approval', 'Fee Amount', 'Number', '-'],
    ['General', 'Training request approval', 'Travel Cost Estimate', 'Number', '-'],
  ].freeze

  TYPE_MAP = {
    'date' => :date_time,
    'date time' => :date_time,
    'string' => :text,
    'number' => :number,
    'decimal' => :decimal,
    'dropdown lookup field -> user' => :lookup
  }.freeze

  LOOKUP_DATA_SOURCE = {
    'dropdown lookup field -> user' => :all_users
  }.freeze

  def self.normalize_label_for_match(label)
    label.to_s.strip.downcase.tr("'\u2019", '').gsub(/\s+/, ' ')
  end

  def self.build_label_to_row(template_rows)
    by_exact = template_rows.group_by { |r| r[2] }.transform_values(&:first)
    by_normalized = template_rows.group_by { |r| normalize_label_for_match(r[2]) }.transform_values(&:first)
    by_exact.merge(by_normalized) { |_key, exact, _norm| exact }
  end
end
