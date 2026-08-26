# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WorkspaceStrategyBlueprint, type: :blueprint, account_mode: :msp do
  describe 'view :client_details_central_skeleton (primary_location)' do
    context 'when strategy.meta_data is blank' do
      let(:strategy) do
        instance_double(
          WorkspaceStrategy,
          workspace: Workspace.primary_workspace,
          meta_data: nil
        )
      end

      it 'does not evaluate primary_location association' do
        expect(strategy).not_to receive(:primary_location)
        result = described_class.render_as_hash(strategy, view: :client_details_central_skeleton)
        expect(result).not_to have_key(:primary_location)
      end
    end

    context 'when strategy.meta_data is present' do
      let(:strategy) do
        instance_double(
          WorkspaceStrategy,
          workspace: Workspace.primary_workspace,
          meta_data: { 'primary_contact' => {} }
        )
      end

      it 'evaluates primary_location association' do
        expect(strategy).to receive(:primary_location).at_least(:once).and_return(nil)
        described_class.render_as_hash(strategy, view: :client_details_central_skeleton)
      end
    end
  end

  describe 'view :misc_msp_fields (custom_fields)' do
    context 'when strategy.workspace is not a Client (IT workspace)' do
      let(:workspace) { Workspace.primary_workspace }
      let(:strategy) { instance_double(WorkspaceStrategy, workspace: workspace) }

      it 'serializes custom_fields as an empty hash without raising' do
        result = described_class.render_as_hash(strategy, view: :misc_msp_fields)
        expect(result[:custom_fields]).to eq({})
      end
    end
  end

  describe 'view :central_misc_msp_fields (custom_dropdown_fields)' do
    context 'when strategy.workspace is not a Client (IT workspace)' do
      let(:workspace) { Workspace.primary_workspace }
      let(:strategy) { instance_double(WorkspaceStrategy, workspace: workspace) }

      it 'serializes custom_dropdown_fields as an empty array without raising' do
        result = described_class.render_as_hash(strategy, view: :central_misc_msp_fields)
        expect(result[:custom_dropdown_fields]).to eq([])
      end
    end

    context 'when strategy.workspace is a Client' do
      let(:client) do
        Client.allocate.tap do |c|
          allow(c).to receive(:custom_dropdown_fields).and_return(
            [{ column: 'cf_str01', value: %w[Option1 Option2] }]
          )
        end
      end
      let(:strategy) { instance_double(WorkspaceStrategy, workspace: client) }

      it 'serializes values from custom_dropdown_fields' do
        result = described_class.render_as_hash(strategy, view: :central_misc_msp_fields)
        expect(result[:custom_dropdown_fields]).to eq(
          [{ column: 'cf_str01', value: %w[Option1 Option2] }]
        )
      end
    end
  end
end
