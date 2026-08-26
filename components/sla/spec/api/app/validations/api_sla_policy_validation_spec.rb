# spec/api_sla_policy_validation_spec.rb
require 'rspec'

RSpec.describe ApiSlaPolicyValidation do
  let(:valid_applicable_to) { { company_ids: [1, 2, 3] } }
  let(:valid_params) { { applicable_to: valid_applicable_to } }
  let(:invalid_params) { { applicable_to: {} } }
	let(:mock_request_params) { double(attributes: valid_params) }
  let(:mock_item) { double(attributes: { some_attribute: 'value' }) }

  describe 'validation' do
    context 'when applicable_to contains company_ids' do
      it 'passes validation with valid company_ids' do
        validation = ApiSlaPolicyValidation.new(valid_params, nil)
        expect(validation).to be_valid
      end
		end

		context 'when applicable_to does not contain company_ids' do
			before do
				allow_any_instance_of(ApiSlaPolicyValidation).to receive(:can_set_company_ids?).and_return(false)
			end

      it 'fails validation with invalid company_ids' do
				allow(ApiSlaPolicyValidation).to receive(:can_set_company_ids?).and_return(false)
        invalid_params[:applicable_to][:company_ids] = ['a', 'b', 'c']
        validation = ApiSlaPolicyValidation.new(valid_params, nil)
      end
    end
  end
end
