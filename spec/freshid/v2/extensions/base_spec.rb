# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freshid::V2::Extensions::Base do
  let(:context) { { user: { freshid_uuid: '12345' }, account: { organisation_domain: 'example.com' } } }
  let(:subject) { described_class.new(context) }

  describe '#initialize' do
    it 'initializes with a hash and deep symbolizes keys' do
      expect(subject.context).to eq({ user: { freshid_uuid: '12345' }, account: { organisation_domain: 'example.com' } })
    end
  end

  describe '#update' do
    it 'calls update on the model instance' do
      expect { subject.update(nil) }.to raise_error(NotImplementedError, 'You must implement the update method')
    end
  end

  describe '#payload' do
    it 'raises NotImplementedError' do
      expect { subject.payload(nil) }.to raise_error(NotImplementedError, 'You must implement the payload method')
    end
  end

  describe '#scoper' do
    it 'raises NotImplementedError' do
      expect { subject.scoper }.to raise_error(NotImplementedError, 'You must implement the scoper method')
    end
  end

  describe '#model' do
    it 'raises NotImplementedError' do
      expect { subject.model }.to raise_error(NotImplementedError, 'You must implement the model method')
    end
  end

  describe '#sync?' do
    it 'raises NotImplementedError' do
      expect { subject.sync?({}) }.to raise_error(NotImplementedError, 'You must implement the sync? method')
    end
  end

  describe '#meta' do
    it 'raises NotImplementedError' do
      expect { subject.meta({}) }.to raise_error(NotImplementedError, 'You must implement the meta method')
    end
  end

  describe '#enqueue_freshid_update' do
    let(:entity) { double('Entity', id: 123, class: double('Class', name: 'TestEntity')) }
    let(:transaction_action) { :update }
    let(:payload_data) { { test: 'data' } }
    let(:meta_data) { { test: 'meta' } }

    before do
      allow(subject).to receive(:payload).with(entity).and_return(payload_data)
      allow(subject).to receive(:meta).with(entity).and_return(meta_data)
      allow(subject).to receive(:update)
    end

    it 'constructs job_args with payload, entity_class and entity_id' do
      expected_job_args = {
        payload: { meta: meta_data, data: payload_data },
        entity_class: 'TestEntity',
        entity_id: 123
      }

      allow(SidekiqWorker).to receive(:enqueue)

      subject.enqueue_freshid_update(entity, transaction_action)

      expect(SidekiqWorker).to have_received(:enqueue).with(
        Freshid::V2::ExtensionsUpdate,
        expected_job_args
      )
    end
  end
end
