# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Problem::FormService::GlobalProblemDefaultFieldsProvider, type: :feature do
  subject(:provider) { described_class.new }

  let(:config) { double('FormservModuleConfiguration') }
  let(:account) { double('Account', features_included?: false, id: 1) }

  before do
    allow(account).to receive(:formserv_module_configuration_from_cache).and_return(config)
    allow(Account).to receive(:current).and_return(account)
    allow(config).to receive(:write_mode_formserv_only?).and_return(true)
  end

  describe '#get_fields' do
    context 'with explicit overrides' do
      it 'builds field templates using the given overrides' do
        template = double('FieldTemplate', position: 1)
        builder = double('DefaultFieldsTemplateBuilder', build: [template])
        allow(Problem::FormService::DefaultFieldsTemplateBuilder).to receive(:new)
          .with(overriden_fields: {})
          .and_return(builder)

        payload = double('Payload')
        allow(::FormService::Field::PayloadBuilder).to receive(:new)
          .with(template: template)
          .and_return(double(build: payload))

        result = provider.get_fields({})
        expect(result).to eq([payload])
      end
    end

    context 'with default overrides (load_overrides)' do
      let(:record) { double('ProblemField', name: 'priority') }
      let(:relation) { double('ActiveRecordRelation') }
      let(:unscoped_relation) { double('UnscopedRelation') }

      before do
        allow(Itil::ProblemField).to receive(:unscope).with(where: :active).and_return(unscoped_relation)
        allow(unscoped_relation).to receive(:where).with(account_id: 1).and_return(relation)
        allow(relation).to receive(:index_by).and_return({ 'priority' => record })
      end

      it 'loads overrides from ProblemField records' do
        template = double('FieldTemplate', position: 1)
        builder = double('DefaultFieldsTemplateBuilder', build: [template])
        allow(Problem::FormService::DefaultFieldsTemplateBuilder).to receive(:new).and_return(builder)

        payload = double('Payload')
        allow(::FormService::Field::PayloadBuilder).to receive(:new)
          .with(template: template)
          .and_return(double(build: payload))

        result = provider.get_fields
        expect(result).to eq([payload])
      end

      it 'wraps records in Problem::Field::Override' do
        expect(Problem::Field::Override).to receive(:new).with(record: record).and_call_original

        template = double('FieldTemplate', position: 1)
        builder = double('DefaultFieldsTemplateBuilder', build: [template])
        allow(Problem::FormService::DefaultFieldsTemplateBuilder).to receive(:new).and_return(builder)
        allow(::FormService::Field::PayloadBuilder).to receive(:new)
          .and_return(double(build: {}))

        provider.get_fields
      end
    end

    it 'sorts field templates by position' do
      template_a = double('FieldTemplate', position: 3)
      template_b = double('FieldTemplate', position: 1)
      template_c = double('FieldTemplate', position: 2)
      builder = double('DefaultFieldsTemplateBuilder', build: [template_a, template_b, template_c])
      allow(Problem::FormService::DefaultFieldsTemplateBuilder).to receive(:new).and_return(builder)

      payloads = []
      [template_b, template_c, template_a].each do |t|
        payload = double("Payload_#{t.position}")
        allow(::FormService::Field::PayloadBuilder).to receive(:new)
          .with(template: t)
          .and_return(double(build: payload))
        payloads << payload
      end

      result = provider.get_fields({})
      expect(result).to eq(payloads)
    end
  end
end
