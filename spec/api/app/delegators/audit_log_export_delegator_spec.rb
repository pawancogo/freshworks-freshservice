# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AuditLogExportDelegator, type: :validation do
  let(:account) { instance_double(Account) }
  let(:group_id) { 100 }
  let(:filters_with_group) { { type: ['group'], group_id: group_id } }
  let(:params_with_group) { { filters: filters_with_group } }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#group_id_validation' do
    context 'when filters has no group_id' do
      it 'does not add group error' do
        params = { filters: { type: ['group'] } }
        delegator = described_class.new(params)
        delegator.valid?
        expect(delegator.errors[:group]).to be_empty
      end
    end

    context 'when filters has group_id but type does not include group' do
      it 'removes group_id from filters and does not add group error' do
        params = { filters: { type: ['agent'], group_id: group_id } }
        delegator = described_class.new(params)
        delegator.valid?
        expect(delegator.instance_variable_get(:@filters)[:group_id]).to be_nil
        expect(delegator.errors[:group]).to be_empty
      end
    end

    context 'when filters has group_id and type includes group' do
      context 'when group exists in groups_from_cache' do
        let(:group) { double('Group', id: group_id) }

        before do
          allow(account).to receive(:groups_from_cache).and_return([group])
        end

        it 'does not add group error' do
          delegator = described_class.new(params_with_group)
          delegator.valid?
          expect(delegator.errors[:group]).to be_empty
        end

        it 'is valid' do
          delegator = described_class.new(params_with_group)
          expect(delegator).to be_valid
        end
      end

      context 'when group does not exist in groups_from_cache' do
        before do
          allow(account).to receive(:groups_from_cache).and_return([])
        end

        it 'adds group_invalid error' do
          delegator = described_class.new(params_with_group)
          delegator.valid?
          expect(delegator.errors[:group]).to include(delegator.errors.generate_message(:group, :group_invalid))
        end

        it 'is not valid' do
          delegator = described_class.new(params_with_group)
          expect(delegator).not_to be_valid
        end
      end
    end
  end
end
