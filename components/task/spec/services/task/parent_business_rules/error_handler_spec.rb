# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Task::ParentBusinessRules::ErrorHandler, type: :unit do
  let(:controller) { double('controller') }
  let(:parent) { double('parent') }
  let(:error_handler) { described_class.new(controller: controller, parent: parent) }

  describe '#handle_exec_business_rules_errors' do
    let(:business_rules_errors) { ['Task cannot be added'] }
    let(:errors) { double('errors') }

    before do
      allow(parent).to receive(:errors).and_return(errors)
      allow(errors).to receive(:[]).with(:business_rules).and_return(business_rules_errors)
    end

    context 'when no business rules errors' do
      before do
        allow(business_rules_errors).to receive(:any?).and_return(false)
      end

      it 'returns without rendering' do
        expect(controller).not_to receive(:send)

        error_handler.handle_exec_business_rules_errors
      end
    end

    context 'when ember_source? is false (public API)' do
      before do
        allow(controller).to receive(:send) do |method, *_args|
          case method
          when :ember_source?
            false
          when :render_errors
            # This will be checked by the expectation
          end
        end
      end

      it 'renders parent errors via render_errors' do
        expect(controller).to receive(:send).with(:render_errors, errors)

        error_handler.handle_exec_business_rules_errors
      end
    end

    context 'when ember_source? is true (private API)' do
      let(:br_errors) { [{ error_type: :validation, field_display_name: 'Task cannot be added' }] }
      let(:response_data) { { errors: [{ code: 'violated_business_rules' }], status: :bad_request } }

      before do
        allow(controller).to receive(:send) do |method, *_args|
          case method
          when :ember_source?
            true
          when :render
            # This will be checked by the expectation
          end
        end
        allow(ItilBusinessRuleCore::ControllerUtil).to receive(:populate_br_errors)
          .with(br_errors, true)
          .and_return(response_data)
        allow(controller).to receive(:instance_variable_set)
      end

      it 'sets response_data and renders via /response' do
        expect(controller).to receive(:instance_variable_set).with(:@response_data, response_data)
        expect(controller).to receive(:send).with(:render, '/response', status: :bad_request)

        error_handler.handle_exec_business_rules_errors
      end
    end
  end

  describe '#handle_itil_business_rules_errors' do
    context 'when execution_result is blank' do
      it 'returns without rendering' do
        expect(controller).not_to receive(:send)

        error_handler.handle_itil_business_rules_errors(nil)
      end
    end

    context 'when execution_result has errors' do
      let(:br_errors) { [{ error_type: :mandatory, field_label: 'Problem Group' }] }
      let(:execution_result) { double('execution_result', errors: br_errors) }
      let(:populated_errors) { { errors: [{ field: 'business_rules', message: 'Error' }], status: :bad_request } }

      before do
        allow(ItilBusinessRuleCore::ControllerUtil).to receive(:populate_br_errors)
          .with(br_errors, anything)
          .and_return(populated_errors)
      end

      context 'when ember_source? is false (public API)' do
        before do
          allow(controller).to receive(:send) do |method, *_args|
            case method
            when :ember_source?
              false
            when :render_errors
              # This will be checked by the expectation
            end
          end
        end

        it 'renders errors via render_errors' do
          expect(controller).to receive(:send).with(:render_errors, populated_errors[:errors])

          error_handler.handle_itil_business_rules_errors(execution_result)
        end
      end

      context 'when ember_source? is true (private API)' do
        let(:populated_errors) { { errors: [{ code: 'violated_business_rules' }], status: :bad_request } }

        before do
          allow(controller).to receive(:send) do |method, *_args|
            case method
            when :ember_source?
              true
            when :render
              # This will be checked by the expectation
            end
          end
          allow(controller).to receive(:instance_variable_set)
        end

        it 'sets response_data and renders via /response' do
          expect(controller).to receive(:instance_variable_set).with(:@response_data, populated_errors)
          expect(controller).to receive(:send).with(:render, '/response', status: :bad_request)

          error_handler.handle_itil_business_rules_errors(execution_result)
        end
      end
    end
  end
end
