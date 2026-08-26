# frozen_string_literal: true

# Integration coverage for FS-350917 (PR #41020):
#
# TC-61828117 — dropdown section child with trailing space in label is linked
# under the parent section (helpdesk_section_fields row persisted).
# https://freshworks.freshrelease.com/FS/test-cases/TC-61828117
#
# TC-61828118 — checkbox section child with trailing space in label is linked
# under the parent section.
# https://freshworks.freshrelease.com/FS/test-cases/TC-61828118
#
# Exercises SectionHandler#process_sections with realistic jsonSectionData-shaped
# payloads (label stored stripped on ticket fields; section JSON retains
# trailing whitespace in field_name). Per repo policy, request/integration specs
# live under spec/integration/.

require_relative '../../integration_spec_helper'

RSpec.describe 'Ticket dynamic section trailing space label persistence', type: :request do
  include Ticket::TicketFieldsSpecHelper
  include WorkspaceHelper

  def restore_account_context!
    @account = make_account_current
    Workspace.primary_workspace&.make_current
    @account
  end

  # Mirrors admin Field Manager save: jsonSectionData entry with section_fields[].field_name.
  def persist_section_child_via_section_handler!(parent_field:, section_record:, child_field:, section_json_field_name:)
    picklist_id = parent_field.picklist_values.order(:position).first.id
    sections_data = [{
      id: section_record.id,
      action: 'save',
      label: section_record.label,
      parent_field_id: parent_field.id,
      picklist_ids: [{ picklist_value_id: picklist_id }],
      section_fields: [{
        action: 'create',
        field_name: section_json_field_name,
        field_type: child_field.field_type
      }]
    }]

    handler = SectionHandler.new('ticket', [])
    _sec_fields, fields_id_with_sections =
      handler.fetch_fields_with_sections(sections_data, Account.current)
    handler.instance_variable_set(:@fields_id_with_sections, fields_id_with_sections)
    handler.process_sections(sections_data, Workspace.current)
    section_record.reload
  end

  def parent_dropdown_with_empty_section!
    parent = create_custom_dropdown_field_and_add_section
    section = parent.sections.first
    section.section_picklist_mappings.build(
      picklist_id: parent.picklist_values.order(:position).first.id,
      picklist_type: Helpdesk::SectionPicklistValueMapping::PICKLIST_TYPE[:helpdesk]
    )
    section.save!
    clear_ticket_field_cache
    [parent, section]
  end

  def next_helpdesk_picklist_display_id
    Helpdesk::PicklistValue.where(account_id: @account.id).maximum(:display_id).to_i + 1
  end

  def parent_checkbox_with_empty_section!
    parent = create_custom_field_ticket("cb_parent_#{SecureRandom.hex(3)}", :checkbox)
    parent.update!(field_options: parent.field_options.merge('section_present' => true))
    section = FactoryBot.create(
      :section,
      account_id: @account.id,
      field_id: parent.id,
      field_type: Helpdesk::SectionPicklistValueMapping::PICKLIST_TYPE[:helpdesk],
      label: random_ticket_field_label(10)
    )
    # Checkbox parents need a picklist row for section mapping. Set display_id from DB max+1
    # so RedisDisplayId does not reuse an id already taken on the shared CI account (FS-350917).
    picklist = FactoryBot.create(
      :picklist_value,
      account_id: @account.id,
      display_id: next_helpdesk_picklist_display_id,
      value: "Checked-#{SecureRandom.hex(6)}",
      pickable_id: parent.id,
      pickable_type: parent.class.name,
      position: 1
    )
    section.section_picklist_mappings.build(
      picklist_id: picklist.id,
      picklist_type: Helpdesk::SectionPicklistValueMapping::PICKLIST_TYPE[:helpdesk]
    )
    section.save!
    clear_ticket_field_cache
    parent.reload
    [parent, section]
  end

  before do
    restore_account_context!
  end

  # Classification: High Importance
  # Type: Happy Path
  # Scenario: Dropdown section child; section JSON field_name has trailing whitespace.
  # Impact: helpdesk_section_fields row links child to section (Field Manager visibility).
  it 'persists section linkage for dropdown child when field_name has trailing space', testID: '61828117' do
    parent_field, section = parent_dropdown_with_empty_section!
    child = create_custom_field_ticket("dd_sec_child_#{SecureRandom.hex(3)}", :dropdown, section: true)
    section_json_name = "#{child.label} "

    persist_section_child_via_section_handler!(
      parent_field: parent_field,
      section_record: section,
      child_field: child,
      section_json_field_name: section_json_name
    )

    linkage = section.section_fields.find_by(base_field_id: child.id, base_field_type: 'Helpdesk::TicketField')
    expect(linkage).to be_present
  end

  # Classification: Medium Importance
  # Type: Happy Path
  # Scenario: Checkbox parent with section child; section JSON field_name has trailing whitespace.
  # Impact: Same normalization path as dropdown; section-field mapping survives save.
  it 'persists section linkage for checkbox parent when field_name has trailing space', testID: '61828118' do
    parent_field, section = parent_checkbox_with_empty_section!
    child = create_custom_field_ticket("cb_sec_child_#{SecureRandom.hex(3)}", :dropdown, section: true)
    section_json_name = "#{child.label} "

    persist_section_child_via_section_handler!(
      parent_field: parent_field,
      section_record: section,
      child_field: child,
      section_json_field_name: section_json_name
    )

    linkage = section.section_fields.find_by(base_field_id: child.id, base_field_type: 'Helpdesk::TicketField')
    expect(linkage).to be_present
  end
end
