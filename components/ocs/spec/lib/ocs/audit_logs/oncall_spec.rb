# frozen_string_literal: true
require 'rails_helper'

RSpec.describe AuditLog::Transformers::Oncall do
  let(:entry) do
    {
      content: {
        properties: {
          model: 'OCS::Schedule',
          name: 'Test Schedule',
          id: '123',
          workspace_display_name: 'Test Workspace'
        },
        changes: {}
      },
      action: 'create',
      actor: { id: '456', name: 'Test Actor' }
    }
  end

  let(:non_existent_entry) do
    {
      content: {
        properties: {
          model: 'NonExistentModel'
        }
      }
    }
  end

  subject { described_class.new(entry) }

  describe '#initialize' do
    context 'when TRANSFORMERS_HASH has a key that matches entry[:content][:properties][:model]' do
      it 'initializes transformer' do
        expect(subject.instance_variable_get(:@transformer)).to be_instance_of(AuditLog::Transformers::ScheduleTransformer)
      end
    end

    context 'when TRANSFORMERS_HASH does not have a key that matches entry[:content][:properties][:model]' do
      let(:model) { described_class.new(non_existent_entry) }

      it 'does not initialize transformer' do
        expect(model.instance_variable_get(:@transformer)).to be_nil
      end
    end
  end

  describe '#transform_description' do
    it 'returns the correct transformation description' do
      expect(subject.transform_description).to eq(AuditLog::Transformers::ScheduleTransformer.new(entry).transform_description)
    end
  end

  describe '#object_name' do
    it 'returns the correct object name' do
      expect(subject.object_name(entry[:content][:properties])).to eq('Test Schedule')
    end
  end

  describe '#audit_object_id' do
    it 'returns the correct object id' do
      expect(subject.audit_object_id).to eq('123')
    end
  end

  describe '#object_current_id' do
    it 'returns the correct object current id' do
      expect(subject.object_current_id).to eq('456')
    end
  end

  describe '#workspace_name' do
    it 'returns the correct workspace name' do
      expect(subject.workspace_name(entry[:content][:properties])).to eq('Test Workspace')
    end
  end

  describe '#get_user_id' do
    it 'returns the correct user id' do
      expect(subject.get_user_id).to eq('456')
    end
  end

  describe '#action' do
    it 'returns the correct action' do
      expect(subject.action).to eq('create')
    end
  end

  describe '#action' do
    context 'when transformer responds to get_action' do
      before do
        allow(subject.send('transformer')).to receive(:respond_to?).with(:get_action).and_return(true)
        allow(subject.send('transformer')).to receive(:get_action).and_return('update')
      end

      it 'returns the action from the transformer' do
        expect(subject.action).to eq('update')
      end
    end

    context 'when transformer does not respond to get_action' do
      before do
        allow(subject.send('transformer')).to receive(:respond_to?).with(:get_action).and_return(false)
      end

      it 'returns the action from the entry' do
        expect(subject.action).to eq('create')
      end
    end

    context 'when transformer is nil' do
      before do
        allow(AuditLog::Transformers::Oncall::TRANSFORMERS_HASH).to receive(:[]).and_return(nil)
      end

      it 'returns early' do
        oncall = described_class.new(entry)
        expect(oncall.transform_description).to be_nil
      end
    end
  end
end
