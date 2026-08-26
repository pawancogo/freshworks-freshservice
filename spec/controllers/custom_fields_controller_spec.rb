# frozen_string_literal: true

require 'spec_helper'

# FS-350917 — Focused coverage for CustomFieldsController#process_field_details
# orphan section-flag cleanup (whitespace-normalized match against @inv_sec_fields).
# Drives only the private method to avoid the full update request stack while still
# exercising the line that resolves the field label via
# SectionHandler.normalize_section_label_for_lookup.
RSpec.describe CustomFieldsController, type: :unit do
  describe '#process_field_details — orphan section flag cleanup' do
    let(:controller_instance) { CustomFieldsController.allocate }

    before do
      allow(controller_instance).to receive(:sanitize_content_field)
      allow(controller_instance).to receive(:edit_field)
      controller_instance.instance_variable_set(:@fields_id_with_sections, [1])
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Field label has trailing whitespace; @inv_sec_fields holds the normalized
    #           "Test" entry produced by SectionHandler.normalize_section_label_for_lookup.
    # Impact: Stale field_options["section"] flag is removed so Field Manager and
    #         helpdesk_section_fields stay consistent for dynamic-section saves.
    it 'deletes field_options["section"] when @inv_sec_fields matches normalized label' do
      controller_instance.instance_variable_set(:@inv_sec_fields, ['Test'])
      f_det = {
        id: 999,
        action: 'edit',
        field_type: 'custom_dropdown',
        label: 'Test ',
        field_options: { 'section' => true }
      }

      controller_instance.send(:process_field_details, f_det)

      expect(f_det[:field_options]).not_to have_key('section')
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Field label is not present in @inv_sec_fields after normalization.
    # Impact: Valid section fields keep field_options["section"] = true.
    it 'keeps field_options["section"] when normalized label is absent from @inv_sec_fields' do
      controller_instance.instance_variable_set(:@inv_sec_fields, ['Test'])
      f_det = {
        id: 999,
        action: 'edit',
        field_type: 'custom_dropdown',
        label: 'AnotherLabel',
        field_options: { 'section' => true }
      }

      controller_instance.send(:process_field_details, f_det)

      expect(f_det[:field_options]['section']).to be true
    end

    # Classification: Low Importance
    # Type: Edge Case
    # Scenario: @inv_sec_fields is nil (no overflowed sections in this request).
    # Impact: Cleanup branch is skipped without raising; field_options unchanged.
    it 'leaves field_options untouched when @inv_sec_fields is nil' do
      controller_instance.instance_variable_set(:@inv_sec_fields, nil)
      f_det = {
        id: 999,
        action: 'edit',
        field_type: 'custom_dropdown',
        label: 'Test ',
        field_options: { 'section' => true }
      }

      controller_instance.send(:process_field_details, f_det)

      expect(f_det[:field_options]['section']).to be true
    end
  end
end
