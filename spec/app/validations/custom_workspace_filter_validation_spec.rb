# frozen_string_literal: true
require 'rails_helper'

RSpec.describe CustomWorkspaceFilterValidation, type: :model do
  describe '#group_presence' do
    let(:group) { double('Group', id: 1) }
    let(:account) { instance_double(Account, groups_from_cache: [group]) }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    context 'when group_id exists in account groups' do
      it 'does not add an error' do
        contract = described_class.new(group_id: 1)
        contract.validate
        expect(contract.errors[:group_id]).to be_empty
      end
    end

    context 'when group_id does not exist in account groups' do
      it 'adds an invalid_group_id error' do
        contract = described_class.new(group_id: 2)
        contract.validate
        expect(contract.errors[:group_id]).to include(I18n.t('cmdb.contract.invalid_group_id'))
      end
    end
  end

  describe '#validate_query_hash' do
    let(:query1) { { field: 'priority', operator: 'is', value: 'High' } }
    let(:query2) { { field: 'assignee', operator: 'is_empty' } }
    let(:query_hash) { [query1, query2] }

    let(:request_params) { {} } # Provide any required request params here
    let(:item) { nil }          # Optional: use a mock or real item if needed
    let(:allow_string_param) { false }

    subject { described_class.new(request_params, item, allow_string_param) }

    before do
      # Stub supported_custom_field_names
      allow(subject).to receive(:supported_custom_field_names).and_return(%w[priority assignee])
    end

    context 'when all queries are valid' do
      before do
        query_hash.each do |query|
          validator = instance_double(WorkspaceFilterQueryHashValidation, valid?: true)
          allow(WorkspaceFilterQueryHashValidation).to receive(:new)
                                                         .with(query, subject.send(:supported_custom_field_names))
                                                         .and_return(validator)
          allow(subject).to receive(:supported_custom_field_names).and_return(%w[priority assignee])
        end
      end

      it 'does not call add_error_messages' do
        expect(subject).not_to receive(:add_error_messages)
        subject.send(:validate_query_hash, query_hash, :some_error_key)
      end
    end

    context 'when some queries are invalid' do
      let(:invalid_validator) { instance_double(WorkspaceFilterQueryHashValidation, valid?: false) }

      before do
        allow(WorkspaceFilterQueryHashValidation).to receive(:new)
                                                       .with(query1, subject.send(:supported_custom_field_names))
                                                       .and_return(instance_double(WorkspaceFilterQueryHashValidation, valid?: true))

        allow(WorkspaceFilterQueryHashValidation).to receive(:new)
                                                       .with(query2, subject.send(:supported_custom_field_names))
                                                       .and_return(invalid_validator)
        allow(subject).to receive(:supported_custom_field_names).and_return(%w[priority assignee])
      end

      it 'calls add_error_messages once for the invalid query' do
        expect(subject).to receive(:add_error_messages).with(invalid_validator, :some_error_key, 1)
        subject.send(:validate_query_hash, query_hash, :some_error_key)
      end
    end
  end
end
