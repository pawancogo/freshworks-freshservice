# frozen_string_literal: true

# ApprovableCustomFieldHelper uses ActiveSupport's #present? on optional :level (unit helper has no Rails).
unless NilClass.method_defined?(:present?)
  class NilClass
    def present?
      false
    end
  end
end

# Nested constants live under the real Itil::Approval model class, not a module.
unless defined?(Itil::Approval)
  module Itil
    class Approval
    end
  end
end

# Helper is autoloaded in the app; `load` avoids a second `require` (UnitSpec/RequireOnlyDescribedClass).
load "#{ROOT}/app/models/itil/approval/approvable_custom_field_helper.rb"
require "#{ROOT}/app/models/itil/approval/approvable_custom_fields"

RSpec.describe Itil::Approval::ApprovableCustomFields, type: :unit do
  subject(:approvable_custom_fields) { described_class.new(approval: approval) }

  let(:approval) { double('Itil::Approval', approvable: approvable) }
  let(:account_stub) { double('Account', context_enhancement_in_ticket_view_phase2?: false) }

  before do
    stub_const('Account', Class.new) unless defined?(Account)
    allow(Account).to receive(:current).and_return(account_stub)
  end

  let(:approvable) { double('Helpdesk::Ticket', requested_catalog_items: requested_catalog_items) }
  let(:requested_catalog_items) { [catalog_item] }
  let(:catalog_item) do
    double('Catalog::RequestedItem', loaned?: false, custom_fields_va_hash: custom_fields_va_hash)
  end

  describe '#call' do
    context 'when catalog custom fields include attachment types' do
      let(:custom_fields_va_hash) do
        [
          { label: 'File', type: 'attachment', value: { 'id' => '1' }, level: nil },
          { label: 'Also file', type: :attachment, value: 'x', level: nil },
          { label: 'Amount', type: 'decimal', value: 1.23, level: nil }
        ]
      end

      it 'omits attachment fields and returns formatted non-attachment fields' do
        result = approvable_custom_fields.call

        expect(result.length).to eq(1)
        expect(result.first).to include(label: 'Amount', type: 'decimal', value: '1.23')
      end
    end
  end
end
