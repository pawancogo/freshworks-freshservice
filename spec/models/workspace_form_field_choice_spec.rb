# frozen_string_literal: true

require 'spec_helper'

describe WorkspaceFormFieldChoice, type: :model do
  include ClientHelper

  let(:label) { Faker::Lorem.word }
  let(:choices) { [{ 'value' => 'choice1', 'id' => '1', 'dependent_ids' => {}, 'position' => 1 }, { 'value' => 'choice2', 'id' => '2', 'dependent_ids' => {}, 'position' => 2 }] }
  let(:fields) do
    [
      { default: false, position: 1, deleted: false, required: false, label: label, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], choices: choices, fields: [], field_options: {}, dom_type: 'dropdown', custom: true, column_type_blob: false }
    ]
  end
  let(:field) { @account.workspace_form.find_field_by(:name, "cf_#{label}") }
  let(:client) { create_client(primary: false) }

  context 'when account is in MSP mode', account_mode: :msp do
    context 'when deleting a choice' do
      before do
        @account.workspace_form.update({ fields: fields })
        client.update({ custom_field: { "cf_#{label}": 2 }})
        fields[0][:id] = field.id
        fields[0][:choices][1]['_destroy'] = true
        fields[0][:choices][1]['field_id'] = field.id
      end

      it 'pushes to central' do
        expect(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        @account.workspace_form.update({ fields: fields })
      end

      it 'clears data table' do
        allow(SidekiqWorker).to receive(:enqueue)
        @account.workspace_form.update({ fields: fields })
        expect(SidekiqWorker).to have_received(:enqueue).with(FormservFields::NullifyFormservChoiceValue, { mod: :workspace, column_name: field.column_name, choice_id: 2, klass: 'WorkspaceFormFieldData' })
      end
    end
  end
end
