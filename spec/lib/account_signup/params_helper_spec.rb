# frozen_string_literal: true
RSpec.describe AccountSignup::ParamsHelper do
  include AccountSignup::ParamsHelper

  describe "#process_cloud_type_params" do
    it 'should return default itsm params if signup mode is generic' do
      expect(process_cloud_type_params({}, 'generic')).to eq(described_class::DEFAULT_CLOUD_TYPE_PARAMS)
    end

    it 'should process cloud type params if signup mode is not generic' do
      expect(process_cloud_type_params({ name: 'ITSM' }, '')).to eq(described_class::DEFAULT_CLOUD_TYPE_PARAMS)
    end

    it 'should process cloud type params of esm essentials signup as expected' do
      params = process_cloud_type_params({ name: 'ESM', template_type: 'HR', msp: false }, nil)
      expect(params).to eql({ name: 'ESM', template_type_id: Workspace::TEMPLATE_TYPE[:hr] })
    end
  end

  describe "#construct_ct_params" do
    it 'should whitelist and format params' do
      expect(self).to receive(:whitelist_and_format_params).with({ name: 'ITSM' })
      construct_ct_params({ name: 'ITSM' })
    end

    it 'should validate the params' do
      expect(AccountSignup::CloudTypeValidation).to receive(:new).with({ name: 'ITSM', template_type: 'it' }).and_return(double(valid?: true))
      construct_ct_params({ name: 'ITSM', template_type: 'it' })
    end

    it 'should return valid false if msp is send for esm cloud type' do
      expect(AccountSignup::CloudTypeValidation.new({ name: 'ESM', template_type: 'hr', msp: true }).valid?).to eq(false)
    end

    it 'should return replace_template_type if params are valid' do
      expect(AccountSignup::CloudTypeValidation).to receive(:new).with({ name: 'ITSM', template_type: 'it' }).and_return(double(valid?: true))
      expect(self).to receive(:replace_template_type).with({ name: 'ITSM', template_type: 'it' })
      construct_ct_params({ name: 'ITSM', template_type: 'it' })
    end

    it 'should return fallback_params if params are invalid' do
      params = { name: 'BSM', template_type: 'it' }
      validator = double(valid?: false, errors: { name: 'invalid' })
      expect(AccountSignup::CloudTypeValidation).to receive(:new).with(params).and_return(validator)
      expect(self).to receive(:log_cloud_type_error).with(validator)
      expect(self).to receive(:default_itsm_params).with(params)
      construct_ct_params(params)
    end
  end

  describe "#whitelist_and_format_params" do
    it 'should slice whitelisted params' do
      expect(whitelist_and_format_params({ name: 'ITSM', template_type: 'it', msp: true, extra_param: Faker::Lorem.word })).to eq({ name: 'ITSM', template_type: 'it', msp: true })
    end

    it 'should format params' do
      expect(self).to receive(:format_params).with({ name: 'ITSM', template_type: 'it', msp: true })
      whitelist_and_format_params({ name: 'ITSM', template_type: 'it', msp: true })
    end
  end

  describe "#format_params" do
    it 'should format params' do
      expect(format_params({ name: 'itsm', template_type: 'IT', msp: true })).to eq({ name: 'ITSM', template_type: 'it', msp: true })
      expect(format_params({ name: 'itsm', template_type: 'IT', msp: false })).to eq({ name: 'ITSM', template_type: 'it' })
      expect(format_params({ name: 'itsm', template_type: 'IT' })).to eq({ name: 'ITSM', template_type: 'it' })
      expect(format_params({ name: 'itsm', template_type: 'IT', additional_param: nil })).to eq({ name: 'ITSM', template_type: 'it', additional_param: nil })
    end
  end

  describe '#log_cloud_type_error' do
    it 'should log if cloud type param is invalid' do
      allow(Rails.logger).to receive(:info).and_call_original
      validator = AccountSignup::CloudTypeValidation.new({ name: Faker::Lorem.characters(number: 4) })
      validator.valid?
      expect(Rails.logger).to receive(:error).with("Invalid Cloud Type Params: #{validator.errors.full_messages.to_sentence}")
      log_cloud_type_error(validator)
    end
  end

  describe '#replace_template_type' do
    it 'should return ct_params if template_type is nil' do
      expect(replace_template_type({ name: 'ESM' })).to eq({ name: 'ESM' })
    end

    it 'should return ct_params if template_type is not nil' do
      expect(replace_template_type({ name: 'ITSM', template_type: 'it' })).to eq({ name: 'ITSM', template_type_id: 1 })
    end

    it 'should replace marketing with all_purpose' do
      expect(replace_template_type({ name: 'ESM', template_type: 'marketing' })).to eq({ name: 'ESM', template_type_id: Workspace::TEMPLATE_TYPE[:all_purpose] })
    end
  end

  describe '#default_itsm_params' do
    it 'should return default itsm params' do
      expect(default_itsm_params({})).to eq({ name: 'ITSM', template_type_id: Workspace::TEMPLATE_TYPE[:it] })
    end

    it 'should add msp if msp is true' do
      expect(default_itsm_params({ msp: true })).to eq({ name: 'ITSM', template_type_id: Workspace::TEMPLATE_TYPE[:it], msp: true })
    end

    it 'should duplicate params' do
      params = { name: 'ITSM', template_type_id: Workspace::TEMPLATE_TYPE[:it] }
      expect(default_itsm_params(params)).to_not equal(params)
    end
  end
end
