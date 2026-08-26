# frozen_string_literal: true

require 'spec_helper'

# Extracted from items_controller_spec to avoid loading the full heavy controller spec for one example.
RSpec.describe Catalog::ItemsController, type: :controller do
  describe '#failed_flash_message' do
    let(:item) { double('Item', fields: [], errors: errors, display_id: 123, name: 'Test Item') }
    let(:errors) { double('Errors', messages: form_error) }
    let(:form_error) { {} }
    let(:params) { {} }

    before do
      allow(controller).to receive(:load_fields)
      allow(controller).to receive(:load_product_and_asset_type)
      allow(controller).to receive(:load_applicable_clients_data)
      allow(controller).to receive(:params).and_return(params)
      controller.instance_variable_set(:@item, item)
      allow(controller).to receive(:respond_to) do |&block|
        format = double('format')
        allow(format).to receive(:html).and_yield
        allow(format).to receive(:js).and_yield
        block.call(format)
      end
      allow(controller).to receive(:resource_locator).and_return('/catalog_item')
      allow(controller).to receive(:redirect_to).with('/catalog_item')
      allow(controller).to receive(:render).with(action: :edit)
    end

    context 'when form error contains attachment_field_invalid_file_types' do
      let(:params) { {} }
      let(:specific_msg) { I18n.t('catalog.category.item.attachment_field_invalid_file_types', field_label: 'Upload docs') }
      let(:form_error) { { attachment_field_invalid_file_types: [specific_msg] } }

      it 'sets the flash to the specific message instead of company_field.form_error' do
        controller.send(:failed_flash_message, :edit, 'error string')
        expect(flash[:warning]).to eq(specific_msg)
      end
    end
  end
end
