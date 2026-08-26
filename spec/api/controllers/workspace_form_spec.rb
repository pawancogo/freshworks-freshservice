# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceForm, type: :model do
  let(:first_dropdown_field) { double(:dropdown_field, id: 1, column_name: 'column_1') }
  let(:second_dropdown_field) { double(:dropdown_field, id: 2, column_name: 'column_2') }
  let(:workspace_form) { described_class.new }
  let(:account) { double(:account, id: 1) }

  before do
    allow(workspace_form).to receive(:custom_dropdown_fields).and_return([first_dropdown_field, second_dropdown_field])
    allow(workspace_form).to receive(:account).and_return(account)
  end

  describe '#field_id_to_column_name' do
    it 'returns a mapping of field IDs to column names' do
      result = workspace_form.field_id_to_column_name

      expect(result).to eq({
                             1 => 'column_1',
                             2 => 'column_2'
                           })
    end

    it 'memoizes the result' do
      expect(workspace_form).to receive(:custom_dropdown_fields).once.and_return([first_dropdown_field, second_dropdown_field])

      # Call the method twice
      workspace_form.field_id_to_column_name
      workspace_form.field_id_to_column_name
    end

    it 'returns an empty hash when no dropdown fields are present' do
      allow(workspace_form).to receive(:custom_dropdown_fields).and_return([])

      result = workspace_form.field_id_to_column_name

      expect(result).to eq({})
    end
  end

  describe '#field_limit_by_type' do
    let(:custom_text_field) { double(:field, field_type: 'custom_text') }
    let(:custom_url_field) { double(:field, field_type: 'custom_url') }
    let(:custom_number_field) { double(:field, field_type: 'custom_big_number') }
    let(:custom_dropdown_field) { double(:field, field_type: 'custom_dropdown') }

    before do
      stub_const('WorkspaceForm::CUSTOM_BLOB_DB_COLUMNS', {
        custom_text: [{ column_limits: 10 }],
        custom_url: [{ column_limits: 10 }],
      })
      stub_const('WorkspaceForm::CUSTOM_DB_COLUMNS', {
        custom_dropdown: { column_limits: 5 },
        custom_number: { column_limits: 8 }
      })
    end

    it 'calculates remaining limits for all field types' do
      allow(workspace_form).to receive(:custom_fields).and_return([
                                                                    custom_text_field,
                                                                    custom_url_field,
                                                                    custom_number_field,
                                                                    custom_dropdown_field
                                                                  ])

      result = workspace_form.field_limit_by_type

      expect(result[:custom_text]).to eq(8)  # 10 - 2 (text + url)
      expect(result[:custom_url]).to eq(8)   # 10 - 2 (text + url)
      expect(result[:custom_number]).to eq(7) # 8 - 1 (big number)
      expect(result[:custom_dropdown]).to eq(4) # 5 - 1
    end

    it 'handles empty custom fields' do
      allow(workspace_form).to receive(:custom_fields).and_return([])

      result = workspace_form.field_limit_by_type

      expect(result[:custom_text]).to eq(10)
      expect(result[:custom_url]).to eq(10)
      expect(result[:custom_number]).to eq(8)
      expect(result[:custom_dropdown]).to eq(5)
    end

    it 'correctly handles text and url fields sharing limits' do
      allow(workspace_form).to receive(:custom_fields).and_return([
                                                                    custom_text_field,
                                                                    custom_text_field,
                                                                    custom_url_field
                                                                  ])

      result = workspace_form.field_limit_by_type

      expect(result[:custom_text]).to eq(7) # 10 - 3 (2 text + 1 url)
      expect(result[:custom_url]).to eq(7)  # 10 - 3 (2 text + 1 url)
    end
  end

  describe '#clear_cache' do
    it 'clears the workspace form cache for the account' do
      expect(Rails.logger).to receive(:info).with('WorkspaceForm:: Clear cache called for account: 1')
      expect(account).to receive(:clear_workspace_form_from_cache)

      workspace_form.clear_cache
    end
  end
end
