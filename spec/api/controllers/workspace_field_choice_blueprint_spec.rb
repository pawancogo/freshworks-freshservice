# frozen_string_literal: true

require 'spec_helper'

RSpec.describe WorkspaceFieldChoiceBlueprint, type: :blueprint do
  describe 'view :associated_skeleton' do
    let(:field_id_to_column_name) { { 1 => 'column_1', 2 => 'column_2' } }
    let(:workspace_form) { double(:workspace_form, field_id_to_column_name: field_id_to_column_name) }
    let(:account) { double(:account, workspace_form_from_cache: workspace_form) }
    let(:workspace_field_choice) { double(:workspace_field_choice, id: 1, value: 'Choice 1', position: 1, dependent_ids: [], field_id: 1) }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    it 'renders the correct field_column_name based on the field_id' do
      rendered = described_class.render_as_hash(workspace_field_choice, view: :associated_skeleton)
      expect(rendered).to include(
                            id: 1,
                            value: 'Choice 1',
                            position: 1,
                            dependent_ids: [],
                            field_id: 1,
                            field_column_name: 'column_1'
                          )
    end

    it 'handles a field_id with no matching column name' do
      allow(workspace_form).to receive(:field_id_to_column_name).and_return({})
      rendered = described_class.render_as_hash(workspace_field_choice, view: :associated_skeleton)
      expect(rendered[:field_column_name]).to be_nil
    end
  end
end
