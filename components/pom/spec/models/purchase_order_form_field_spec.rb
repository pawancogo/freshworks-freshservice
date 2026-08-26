# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Pom::PurchaseOrderFormField do
  include Pom::PurchaseOrderHelper

  before do
    label = Faker::Lorem.word
    choices = [{ 'value' => 'choice1', 'id' => '1', 'dependent_ids' => {}, 'position' => 1 }, { 'value' => 'choice2', 'id' => '2', 'dependent_ids' => {}, 'position' => 2 }]
    fields = custom_fields(label, ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], 'dropdown', choices)
    purchase_order_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
    @account.purchase_order_form.update({ fields: fields })
    purchase_order_form.save!
    @purchase_order_form_field = purchase_order_form.fields.first # Get the field
  end

  let(:purchase_order_form_field) { @purchase_order_form_field }

  describe '#collect_properties_v2' do
    it 'includes workspace_filter in central_properties with expected value' do
      properties = purchase_order_form_field.collect_properties_v2
      expect(properties[:central_properties][:workspace_filter]).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
  end
end
