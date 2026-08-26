# frozen_string_literal: true

# Add ActiveSupport-style methods for unit tests
String.class_eval { def present?; !strip.empty?; end } unless String.method_defined?(:present?)
NilClass.class_eval { def present?; false; end } unless NilClass.method_defined?(:present?)
NilClass.class_eval { def any?; false; end } unless NilClass.method_defined?(:any?)

require "#{ROOT}/lib/itil_business_rule_core/business_rule_execution_processor"

RSpec.describe ItilBusinessRuleCore::BusinessRuleExecutionProcessor, type: :unit do
  let(:br_validator) { instance_double('ItilBusinessRuleCore::Validator') }
  let(:params_validator) { instance_double('ActiveModel::Validations') }
  let(:br_result) { instance_double('ItilBusinessRuleCore::ValidationResult') }
  let(:options) { {} }

  let(:processor) do
    described_class.new(
      br_validator: br_validator,
      params_validator: params_validator,
      options: options
    )
  end

  before do
    stub_const('ItilBusinessRuleCore::ControllerUtil', class_double('ItilBusinessRuleCore::ControllerUtil'))
    stub_const('ItilBusinessRuleCore::ExclusionFieldExtractor', class_double('ItilBusinessRuleCore::ExclusionFieldExtractor'))
    allow(br_validator).to receive(:validate).and_return(br_result)
  end

  describe '#initialize' do
    it 'initializes with br_validator' do
      expect(processor.br_validator).to eq(br_validator)
    end

    it 'initializes with params_validator' do
      expect(processor.params_validator).to eq(params_validator)
    end

    it 'initializes with options' do
      expect(processor.options).to eq(options)
    end

    it 'allows nil params_validator' do
      processor_without_validator = described_class.new(
        br_validator: br_validator,
        params_validator: nil,
        options: {}
      )
      expect(processor_without_validator.params_validator).to be_nil
    end
  end

  describe '#execute' do
    context 'when exclude_unmandated_fields? is false' do
      before do
        allow(processor).to receive(:exclude_unmandated_fields?).and_return(false)
      end

      it 'returns br_result without processing unmandated fields' do
        result = processor.execute

        expect(br_validator).to have_received(:validate)
        expect(result).to eq(br_result)
        expect(processor).not_to receive(:remove_unmandated_field_errors)
      end
    end

    context 'when exclude_unmandated_fields? is true' do
      before do
        allow(processor).to receive(:exclude_unmandated_fields?).and_return(true)
        allow(processor).to receive(:remove_unmandated_field_errors)
      end

      context 'when params_validator has no errors after exclusion' do
        before do
          allow(params_validator).to receive(:errors).and_return(double(any?: false))
        end

        it 'returns br_result' do
          result = processor.execute

          expect(processor).to have_received(:remove_unmandated_field_errors).with(br_result)
          expect(result).to eq(br_result)
        end
      end

      context 'when params_validator has errors after exclusion' do
        before do
          allow(params_validator).to receive(:errors).and_return(double(any?: true))
        end

        it 'returns params_validator' do
          result = processor.execute

          expect(processor).to have_received(:remove_unmandated_field_errors).with(br_result)
          expect(result).to eq(params_validator)
        end
      end
    end

    context 'when params_validator is nil' do
      let(:processor_without_validator) do
        described_class.new(
          br_validator: br_validator,
          params_validator: nil,
          options: {}
        )
      end

      before do
        allow(processor_without_validator).to receive(:exclude_unmandated_fields?).and_return(false)
      end

      it 'returns br_result without errors' do
        result = processor_without_validator.execute

        expect(result).to eq(br_result)
      end
    end
  end

  describe 'private methods' do
    describe '#remove_unmandated_field_errors' do
      let(:br_result_response) { { field_states: {} } }
      let(:errors) { instance_double('ActiveModel::Errors') }
      let(:error1) { instance_double('ActiveModel::Error', attribute: :description, options: { code: :missing_field }) }
      let(:error2) { instance_double('ActiveModel::Error', attribute: :title, options: { code: :missing_field }) }
      let(:error3) { instance_double('ActiveModel::Error', attribute: :status, options: { code: :datatype_mismatch, expected_data_type: 'Integer' }) }

      before do
        allow(br_result).to receive(:response).and_return(br_result_response)
        allow(params_validator).to receive(:errors).and_return(errors)
        allow(errors).to receive(:each_with_object).and_yield(error1, []).and_yield(error2, []).and_yield(error3, []).and_return([:description])
        allow(errors).to receive(:delete)
        allow(ItilBusinessRuleCore::ControllerUtil).to receive(:unmandated_fields).and_return(['description'])
        allow(ItilBusinessRuleCore::ExclusionFieldExtractor).to receive(:extract).and_return([])
        allow(processor).to receive(:mapped_field).and_return('description', 'title', 'status')
      end

      context 'when br_excluded_fields is empty' do
        before do
          allow(processor).to receive(:fields_to_exclude_from_validator).and_return([])
        end

        it 'does not remove any errors' do
          processor.send(:remove_unmandated_field_errors, br_result)

          expect(errors).not_to have_received(:delete)
        end
      end

      context 'when br_excluded_fields contains matching fields' do
        before do
          allow(processor).to receive(:fields_to_exclude_from_validator).and_return(['description'])
          allow(processor).to receive(:error_options_present?).with(error1, ['description']).and_return(true)
          allow(processor).to receive(:error_options_present?).with(error2, ['description']).and_return(false)
          allow(processor).to receive(:error_options_present?).with(error3, ['description']).and_return(false)
        end

        it 'removes errors for excluded fields' do
          processor.send(:remove_unmandated_field_errors, br_result)

          expect(errors).to have_received(:delete).with(:description)
          expect(errors).not_to have_received(:delete).with(:title)
          expect(errors).not_to have_received(:delete).with(:status)
        end
      end

      context 'when error has expected_data_type option' do
        before do
          allow(processor).to receive(:fields_to_exclude_from_validator).and_return(['status'])
          allow(processor).to receive(:error_options_present?).with(error1, ['status']).and_return(false)
          allow(processor).to receive(:error_options_present?).with(error2, ['status']).and_return(false)
          allow(processor).to receive(:error_options_present?).with(error3, ['status']).and_return(true)
          allow(errors).to receive(:each_with_object).and_yield(error1, []).and_yield(error2, []).and_yield(error3, []).and_return([:status])
        end

        it 'removes errors with expected_data_type when field matches' do
          processor.send(:remove_unmandated_field_errors, br_result)

          expect(errors).to have_received(:delete).with(:status)
        end
      end
    end

    describe '#fields_to_exclude_from_validator' do
      before do
        allow(processor).to receive(:br_unmandated_fields).and_return(%w[description title])
        allow(processor).to receive(:br_exclusion_fields).and_return(['status'])
      end

      it 'combines and uniques br_unmandated_fields and br_exclusion_fields' do
        excluded_fields = processor.send(:fields_to_exclude_from_validator, br_result)

        expect(excluded_fields).to match_array(%w[description title status])
      end

      it 'removes duplicates' do
        allow(processor).to receive(:br_unmandated_fields).and_return(['description'])
        allow(processor).to receive(:br_exclusion_fields).and_return(['description'])

        excluded_fields = processor.send(:fields_to_exclude_from_validator, br_result)

        expect(excluded_fields).to eq(['description'])
      end
    end

    describe '#br_unmandated_fields' do
      context 'when br_result.response has field_states' do
        let(:field_states) do
          {
            description: { mandatory: false },
            title: { mandatory: true }
          }
        end
        let(:br_result_response) { { field_states: field_states } }

        before do
          allow(br_result).to receive(:response).and_return(br_result_response)
          allow(ItilBusinessRuleCore::ControllerUtil).to receive(:unmandated_fields).and_return(['description'])
        end

        it 'calls ControllerUtil.unmandated_fields with correct parameters' do
          processor.send(:br_unmandated_fields, br_result)

          expect(ItilBusinessRuleCore::ControllerUtil).to have_received(:unmandated_fields).with(
            field_states: field_states,
            field_mappings: {}
          )
        end

        it 'returns unmandated fields' do
          result = processor.send(:br_unmandated_fields, br_result)

          expect(result).to eq(['description'])
        end

        context 'with field_mappings' do
          let(:options) { { br_field_mappings: { description: 'description_html' } } }

          it 'passes field_mappings to ControllerUtil' do
            processor.send(:br_unmandated_fields, br_result)

            expect(ItilBusinessRuleCore::ControllerUtil).to have_received(:unmandated_fields).with(
              field_states: field_states,
              field_mappings: { description: 'description_html' }
            )
          end
        end
      end

      context 'when br_result.response has no field_states' do
        let(:br_result_response) { {} }

        before do
          allow(br_result).to receive(:response).and_return(br_result_response)
        end

        it 'returns empty array' do
          result = processor.send(:br_unmandated_fields, br_result)

          expect(result).to eq([])
        end
      end
    end

    describe '#br_exclusion_fields' do
      context 'when br_validation_excludes is not present' do
        it 'returns empty array' do
          result = processor.send(:br_exclusion_fields)

          expect(result).to eq([])
        end
      end

      context 'when br_validation_excludes is present' do
        let(:options) { { br_validation_excludes: 'jwt_token' } }
        let(:excluded_fields) { %w[description title] }

        before do
          allow(ItilBusinessRuleCore::ExclusionFieldExtractor).to receive(:extract).with('jwt_token').and_return(excluded_fields)
        end

        it 'extracts excluded fields from JWT token' do
          result = processor.send(:br_exclusion_fields)

          expect(ItilBusinessRuleCore::ExclusionFieldExtractor).to have_received(:extract).with('jwt_token')
          # description_html is automatically added when description is present
          expect(result).to match_array(%w[description title description_html])
        end

        context 'when description is in excluded fields' do
          let(:excluded_fields) { %w[description status] }

          it 'adds description_html to excluded fields' do
            result = processor.send(:br_exclusion_fields)

            expect(result).to match_array(%w[description status description_html])
          end
        end

        context 'when description is not in excluded fields' do
          let(:excluded_fields) { %w[title status] }

          it 'does not add description_html' do
            result = processor.send(:br_exclusion_fields)

            expect(result).to eq(%w[title status])
          end
        end
      end
    end

    describe '#error_options_present?' do
      let(:excluded_fields) { ['description'] }

      context 'when error has no options' do
        let(:error) { instance_double('ActiveModel::Error', attribute: :description, options: nil) }

        it 'returns false' do
          result = processor.send(:error_options_present?, error, excluded_fields)

          expect(result).to be false
        end
      end

      context 'when error has code :missing_field and field matches' do
        let(:error) { instance_double('ActiveModel::Error', attribute: :description, options: { code: :missing_field }) }

        before do
          allow(processor).to receive(:mapped_field).with(error).and_return('description')
        end

        it 'returns true' do
          result = processor.send(:error_options_present?, error, excluded_fields)

          expect(result).to be true
        end
      end

      context 'when error has code :missing_field but field does not match' do
        let(:error) { instance_double('ActiveModel::Error', attribute: :title, options: { code: :missing_field }) }

        before do
          allow(processor).to receive(:mapped_field).with(error).and_return('title')
        end

        it 'returns false' do
          result = processor.send(:error_options_present?, error, excluded_fields)

          expect(result).to be false
        end
      end

      context 'when error has expected_data_type and field matches' do
        let(:error) { instance_double('ActiveModel::Error', attribute: :status, options: { code: :datatype_mismatch, expected_data_type: 'Integer' }) }

        before do
          allow(processor).to receive(:mapped_field).with(error).and_return('status')
        end

        it 'returns true' do
          excluded_fields = ['status']
          result = processor.send(:error_options_present?, error, excluded_fields)

          expect(result).to be true
        end
      end

      context 'when error has expected_data_type but field does not match' do
        let(:error) { instance_double('ActiveModel::Error', attribute: :status, options: { code: :datatype_mismatch, expected_data_type: 'Integer' }) }

        before do
          allow(processor).to receive(:mapped_field).with(error).and_return('status')
        end

        it 'returns false' do
          excluded_fields = ['title']
          result = processor.send(:error_options_present?, error, excluded_fields)

          expect(result).to be false
        end
      end

      context 'when error has code other than :missing_field and no expected_data_type' do
        let(:error) { instance_double('ActiveModel::Error', attribute: :description, options: { code: :invalid_value }) }

        before do
          allow(processor).to receive(:mapped_field).with(error).and_return('description')
        end

        it 'returns false' do
          result = processor.send(:error_options_present?, error, excluded_fields)

          expect(result).to be false
        end
      end
    end

    describe '#exclude_unmandated_fields?' do
      context 'when exclude_unmandated_fields option is false' do
        let(:options) { { exclude_unmandated_fields: false } }

        it 'returns false' do
          result = processor.send(:exclude_unmandated_fields?)

          expect(result).to be false
        end
      end

      context 'when exclude_unmandated_fields option is true but params_validator has no errors' do
        let(:options) { { exclude_unmandated_fields: true } }

        before do
          allow(params_validator).to receive(:errors).and_return(double(any?: false))
        end

        it 'returns false' do
          result = processor.send(:exclude_unmandated_fields?)

          expect(result).to be false
        end
      end

      context 'when exclude_unmandated_fields option is true and params_validator has errors' do
        let(:options) { { exclude_unmandated_fields: true } }

        before do
          allow(params_validator).to receive(:errors).and_return(double(any?: true))
        end

        it 'returns true' do
          result = processor.send(:exclude_unmandated_fields?)

          expect(result).to be true
        end
      end

      context 'when exclude_unmandated_fields option is true and params_validator is nil' do
        let(:options) { { exclude_unmandated_fields: true } }
        let(:processor_with_nil_validator) do
          described_class.new(
            br_validator: br_validator,
            params_validator: nil,
            options: options
          )
        end

        it 'returns false when params_validator is nil' do
          result = processor_with_nil_validator.send(:exclude_unmandated_fields?)

          expect(result).to be false
        end
      end
    end

    describe '#mapped_field' do
      let(:error) { instance_double('ActiveModel::Error', attribute: :description) }

      context 'when field_mappings contains the attribute' do
        let(:options) { { br_field_mappings: { description: 'description_html' } } }

        it 'returns mapped field name' do
          result = processor.send(:mapped_field, error)

          expect(result).to eq('description_html')
        end
      end

      context 'when field_mappings does not contain the attribute' do
        it 'returns attribute as string' do
          result = processor.send(:mapped_field, error)

          expect(result).to eq('description')
        end
      end
    end

    describe '#field_mappings' do
      context 'when br_field_mappings is in options' do
        let(:options) { { br_field_mappings: { description: 'description_html' } } }

        it 'returns field mappings from options' do
          result = processor.send(:field_mappings)

          expect(result).to eq({ description: 'description_html' })
        end

        it 'memoizes the result' do
          first_call = processor.send(:field_mappings)
          second_call = processor.send(:field_mappings)

          expect(first_call).to be(second_call)
        end
      end

      context 'when br_field_mappings is not in options' do
        it 'returns empty hash' do
          result = processor.send(:field_mappings)

          expect(result).to eq({})
        end
      end
    end
  end
end
