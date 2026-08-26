# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Itil::SharedPicklistValue do
  describe '#translated_value' do
    context 'when pcr_custom_field_translation? flag is disabled and unescape_html flag is false' do
      let(:shared_picklist_field) { Itil::SharedPicklistValue.new(value: '&amp; Custom Field') }
      it 'nested_default_field returns escaped label' do
        expect(shared_picklist_field.translated_value).to eq('&amp; Custom Field')
      end
    end

    context 'when pcr_custom_field_translation? flag is disabled and unescape_html flag is true' do
      let(:shared_picklist_field) { Itil::SharedPicklistValue.new(value: '&amp; Custom Field') }
      it 'nested_default_field returns unescaped label' do
        expect(shared_picklist_field.translated_value(true)).to eq('& Custom Field')
      end
    end

    context 'when pcr_custom_field_translation? flag is enabled and unescape_html flag is false' do
      let(:shared_picklist_field) { Itil::SharedPicklistValue.new(value: '&amp; Custom Field') }
      it 'nested_default_field returns escaped label' do
        expect(shared_picklist_field.translated_value).to eq('&amp; Custom Field')
      end
    end

    context 'when pcr_custom_field_translation? flag is enabled and unescape_html flag is true' do
      let(:shared_picklist_field) { Itil::SharedPicklistValue.new(value: '&amp; Custom Field') }
      it 'nested_default_field returns unescaped label' do
        expect(shared_picklist_field.translated_value(true)).to eq('& Custom Field')
      end
    end

    context 'api name case - without shareable' do
      let(:shared_picklist_field) { Itil::SharedPicklistValue.new(value: '&amp; Custom Field') }
      it 'should return the format of api name for shared picklist choice' do
        expect(shared_picklist_field.safe_send(:format_api_name)).to eq('amp_custom_field')
      end
    end

    context 'api name case - with shareable as Account/SharedPicklistValue' do
      it 'should return the format of api name for shared picklist choice' do
        Current.workspace_creation_seeding = {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}
        SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_PATHS, ["10945w_itil_shared_picklist_values.rb"])
        acc_shared_picklist = Itil::SharedPicklistValue.find_by(shareable_id: Account.current.id)
        expect(acc_shared_picklist.safe_send(:format_api_name)).to_not(be_nil)
        shared_picklist = Itil::SharedPicklistValue.find_by(shareable_id: acc_shared_picklist.id)
        allow_any_instance_of(Itil::SharedPicklistValue).to(receive(:shareable).and_return(acc_shared_picklist))
        expect(acc_shared_picklist.safe_send(:format_api_name)).to_not(be_nil)
        shared_picklist = Itil::SharedPicklistValue.find_by(shareable_id: acc_shared_picklist.id)
        allow_any_instance_of(Itil::SharedPicklistValue).to(receive(:shareable).and_return(nil))
        expect(acc_shared_picklist.safe_send(:format_api_name)).to_not(be_nil)
      end
    end
  end
end
