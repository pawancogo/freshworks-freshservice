# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Itil::ItTaskFieldsValidation, type: :model do
  let(:account) { double('Account') }
  let(:cname) { 'ticket_task_field' }
  let(:rte_type) { Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text] }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:features_included?).and_return(false)
    allow(account).to receive(:itsm_task_new_field_types?).and_return(false)
  end

  def build_validation(raw)
    params = { cname => raw }
    described_class.new(params, nil, cname: cname)
  end

  describe '#valid?' do
    context 'when fields param is nil' do
      it 'is valid (empty fields)' do
        expect(build_validation(nil).valid?).to be(true)
      end
    end

    context 'when fields param is blank string' do
      it 'is valid (empty fields)' do
        expect(build_validation('').valid?).to be(true)
      end
    end

    context 'when fields param is empty JSON array' do
      it 'is valid' do
        expect(build_validation('[]').valid?).to be(true)
      end
    end

    context 'when fields param is malformed JSON' do
      it 'is valid (rescues to empty array)' do
        expect(build_validation('{invalid json[').valid?).to be(true)
      end
    end

    context 'when fields param is already an Array' do
      it 'accepts array input directly' do
        fields = [{ 'type' => 1004, 'label' => 'Text Field' }]
        expect(build_validation(fields).valid?).to be(true)
      end
    end

    context 'when fields contain only non-RTE types' do
      it 'is valid' do
        fields = [{ 'type' => 1004, 'label' => 'Number Field' }].to_json
        expect(build_validation(fields).valid?).to be(true)
      end
    end

    context 'when field is not a Hash (e.g. string element)' do
      it 'is valid (non-Hash fields are skipped)' do
        expect(build_validation(['not_a_hash'].to_json).valid?).to be(true)
      end
    end

    context 'when RTE field uses string-keyed type' do
      before do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(false)
        allow(account).to receive(:itsm_task_new_field_types?).and_return(false)
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      end

      it 'detects RTE via string key and rejects when unsupported' do
        fields = [{ 'type' => rte_type, 'label' => 'RTE Field' }].to_json
        expect(build_validation(fields).valid?).to be(false)
      end
    end

    context 'when RTE field uses symbol-keyed type' do
      before do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(false)
        allow(account).to receive(:itsm_task_new_field_types?).and_return(false)
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      end

      it 'detects RTE via symbol key and rejects when unsupported' do
        fields = [{ type: rte_type, label: 'RTE Field' }]
        expect(build_validation(fields).valid?).to be(false)
      end
    end

    context 'when RTE field is present and both features are enabled' do
      before do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(true)
        allow(account).to receive(:itsm_task_new_field_types?).and_return(true)
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      end

      it 'is valid' do
        fields = [{ 'type' => rte_type, 'label' => 'RTE Field' }].to_json
        expect(build_validation(fields).valid?).to be(true)
      end
    end

    context 'when RTE field is present and both features are disabled' do
      before do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(false)
        allow(account).to receive(:itsm_task_new_field_types?).and_return(false)
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      end

      it 'is invalid' do
        fields = [{ 'type' => rte_type, 'label' => 'RTE Field' }].to_json
        expect(build_validation(fields).valid?).to be(false)
      end

      it 'adds the expected error message' do
        fields = [{ 'type' => rte_type, 'label' => 'RTE Field' }].to_json
        v = build_validation(fields)
        v.valid?
        expect(v.errors).to include(I18n.t('custom_fields.invalid_field_type'))
      end
    end

    context 'when only :rte_fields feature is enabled (flag disabled)' do
      before do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(true)
        allow(account).to receive(:itsm_task_new_field_types?).and_return(false)
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      end

      it 'is invalid' do
        fields = [{ 'type' => rte_type, 'label' => 'RTE Field' }].to_json
        expect(build_validation(fields).valid?).to be(false)
      end
    end

    context 'when only itsm_task_new_field_types flag is enabled (feature disabled)' do
      before do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(false)
        allow(account).to receive(:itsm_task_new_field_types?).and_return(true)
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      end

      it 'is invalid' do
        fields = [{ 'type' => rte_type, 'label' => 'RTE Field' }].to_json
        expect(build_validation(fields).valid?).to be(false)
      end
    end

    context 'when multiple RTE fields are present and features are disabled' do
      before do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(false)
        allow(account).to receive(:itsm_task_new_field_types?).and_return(false)
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      end

      it 'adds one deduplicated error (validation short-circuits after first invalid field)' do
        fields = [
          { 'type' => rte_type, 'label' => 'RTE 1' },
          { 'type' => rte_type, 'label' => 'RTE 2' },
          { 'type' => rte_type, 'label' => 'RTE 3' }
        ].to_json
        v = build_validation(fields)
        v.valid?
        expect(v.errors.size).to eq(1)
      end
    end

    context 'when mix of RTE and non-RTE fields with features disabled' do
      before do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(false)
        allow(account).to receive(:itsm_task_new_field_types?).and_return(false)
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      end

      it 'is invalid due to the RTE field' do
        fields = [
          { 'type' => 1004, 'label' => 'Number Field' },
          { 'type' => rte_type, 'label' => 'RTE Field' }
        ].to_json
        expect(build_validation(fields).valid?).to be(false)
      end
    end

    context 'when mix of RTE and non-RTE fields with features enabled' do
      before do
        allow(account).to receive(:features_included?).with(:rte_fields).and_return(true)
        allow(account).to receive(:itsm_task_new_field_types?).and_return(true)
        allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      end

      it 'is valid' do
        fields = [
          { 'type' => 1004, 'label' => 'Number Field' },
          { 'type' => rte_type, 'label' => 'RTE Field' }
        ].to_json
        expect(build_validation(fields).valid?).to be(true)
      end
    end
  end
end
