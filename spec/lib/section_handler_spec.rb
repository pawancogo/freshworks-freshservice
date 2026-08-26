# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SectionHandler, type: :unit do
  describe '.normalize_section_label_for_lookup' do
    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Section JSON field_name matches ticket field label after strip (FS-350917)
    # Impact: Field Manager lists section children; DB mapping stays consistent
    it 'strips leading and trailing ASCII whitespace to match Helpdesk::TicketField#strip_label' do
      expect(described_class.normalize_section_label_for_lookup('  MyLabel  ')).to eq('MyLabel')
    end

    # Classification: Low Importance
    # Type: Edge Case
    # Scenario: Nil or blank section names from payload edge cases
    # Impact: Avoid raising on missing field_name
    it 'treats nil as empty string' do
      expect(described_class.normalize_section_label_for_lookup(nil)).to eq('')
    end
  end

  describe '#tkt_field_label_id_hash' do
    let(:handler) { described_class.new('ticket', []) }
    let(:account) { instance_double(Account) }
    let(:field) { instance_double(Helpdesk::TicketField, id: 42, label: '  NestedChild  ') }

    before do
      allow(handler).to receive(:field_scoper_ordered_by_created_date).with(account).and_return([field])
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: Label id map keys are normalized so UI whitespace cannot miss lookup
    # Impact: helpdesk_section_fields row is created for section children
    it 'indexes ticket fields by normalized label' do
      expect(handler.send(:tkt_field_label_id_hash, account)).to eq('NestedChild' => 42)
    end
  end
end
