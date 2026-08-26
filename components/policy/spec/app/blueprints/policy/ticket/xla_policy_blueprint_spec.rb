# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Policy::Ticket::XlaPolicyBlueprint, type: :blueprint do
  let(:policy) do
    double(
      'XlaPolicy',
      id: 1,
      name: 'Test XLA',
      description: 'A test policy',
      module_type: 'ticket',
      policy_type: 'xla_policy',
      workspace_id: 2,
      created_by: 10,
      updated_by: 10,
      created_at: Time.current,
      updated_at: Time.current,
      position: 5,
      active: true,
      is_default: 0,
      status: 'published',
      api_name: 'test_xla_1',
      condition_data: { 'all' => [{ 'name' => 'status' }] },
      action_data: { conditions: { reliability: { due_by: { any: [] } } } }.with_indifferent_access,
      escalations: { '1' => { 'score' => 80 } }
    )
  end

  describe 'view :list_compact' do
    subject(:result) { described_class.render_as_hash(policy, view: :list_compact) }

    it 'includes id, name, description, position, and active' do
      expect(result.keys).to match_array(%i[id name description position active])
    end

    it 'returns the correct active value' do
      expect(result[:active]).to be(true)
    end

    it 'does not include full response fields' do
      %i[condition_data action_data escalations module_type policy_type
         workspace_id created_by updated_by created_at updated_at
         is_default status api_name].each do |field|
        expect(result).not_to have_key(field)
      end
    end
  end

  describe 'view :xla_common' do
    subject(:result) { described_class.render_as_hash(policy, view: :xla_common) }

    it 'includes all common fields plus condition_data, action_data, and escalations' do
      expected_keys = %i[id name description module_type policy_type workspace_id
                         created_by updated_by created_at updated_at position active
                         is_default status api_name condition_data action_data escalations]
      expect(result.keys).to match_array(expected_keys)
    end

    context 'when action_data has canonical theme-keyed format (DB format)' do
      let(:policy) do
        double(
          'XlaPolicy',
          id: 1, name: 'Test XLA', description: 'A test policy',
          module_type: 'ticket', policy_type: 'xla_policy',
          workspace_id: 2, created_by: 10, updated_by: 10,
          created_at: Time.current, updated_at: Time.current,
          position: 5, active: true, is_default: 0,
          status: 'published', api_name: 'test_xla_1',
          condition_data: { 'all' => [] },
          action_data: {
            conditions: {
              reliability: {
                due_by: {
                  any: [
                    { score: -50, operator: 'd1' },
                    { score: 10, operator: 'r1' }
                  ]
                }
              }
            }
          }.with_indifferent_access,
          escalations: {}
        )
      end

      it 'expands canonical any into rewards/deductions in the response' do
        rule = result[:action_data].dig(:conditions, :all, 0, :reliability, :due_by)
        expect(rule[:rewards][:any].map { |c| c[:score] }).to eq([10])
        expect(rule[:deductions][:any].map { |c| c[:score] }).to eq([-50])
      end
    end

    context 'when normalize_action_data is false' do
      subject(:result) do
        described_class.render_as_hash(
          policy,
          view: :xla_common,
          options: { normalize_action_data: false }
        )
      end

      it 'returns action_data without normalizer expansion' do
        expect(result[:action_data]).to eq(policy.action_data)
      end
    end
  end
end
