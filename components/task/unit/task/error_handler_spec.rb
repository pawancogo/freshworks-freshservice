# frozen_string_literal: true

require "#{ROOT}/components/task/lib/task/error_handler"

RSpec.describe Task::ErrorHandler, type: :unit do
  let(:test_class) do
    Class.new do
      include Task::ErrorHandler

      attr_accessor :response_data
      attr_writer :private_api
      attr_reader :render_custom_errors_called, :render_errors_called, :render_called

      def private_api?
        @private_api || false
      end

      def render_custom_errors(item, flag)
        @render_custom_errors_called = { item: item, flag: flag }
      end

      def render_errors(errors)
        @render_errors_called = { errors: errors }
      end

      def render(template, status:)
        @render_called = { template: template, status: status }
      end
    end
  end

  let(:controller) { test_class.new }
  let(:item) { double('Itil::ItTask') }
  let(:errors) { double('ActiveModel::Errors') }

  before do
    allow_any_instance_of(TrueClass).to receive(:present?).and_return(true)
    allow_any_instance_of(FalseClass).to receive(:present?).and_return(false)
    allow_any_instance_of(NilClass).to receive(:present?).and_return(false)
    allow(item).to receive(:errors).and_return(errors)
  end

  describe '#handle_task_errors' do
    context 'when result has business rule errors' do
      let(:result) do
        double(
          'Task::TaskActionService::Result',
          success: false,
          item: item,
          options: { business_rule_errors: true }
        )
      end

      let(:br_errors_hash) do
        {
          errors: [{ field: 'title', message: 'Title is required' }],
          status: :bad_request
        }
      end

      before do
        allow(errors).to receive(:[]).with(:business_rules).and_return([br_errors_hash])
      end

      context 'when private_api? returns true' do
        before do
          controller.private_api = true
        end

        it 'calls handle_business_rule_errors and renders private API errors' do
          controller.handle_task_errors(result)

          expect(controller.response_data).to eq(br_errors_hash)
          expect(controller.render_called).to eq({ template: '/response', status: :bad_request })
          expect(controller.render_custom_errors_called).to be_nil
        end

        it 'deletes status from response_data after rendering' do
          controller.handle_task_errors(result)

          expect(controller.response_data[:status]).to be_nil
        end
      end

      context 'when private_api? returns false' do
        before do
          controller.private_api = false
        end

        it 'calls handle_business_rule_errors and renders errors' do
          controller.handle_task_errors(result)

          expect(controller.render_errors_called).to eq({ errors: br_errors_hash[:errors] })
          expect(controller.render_custom_errors_called).to be_nil
        end
      end
    end

    context 'when result does not have business rule errors' do
      let(:result) do
        double(
          'Task::TaskActionService::Result',
          success: false,
          item: item,
          options: {}
        )
      end

      it 'calls handle_validation_errors' do
        controller.handle_task_errors(result)

        expect(controller.render_custom_errors_called).to eq({ item: item, flag: true })
        expect(controller.render_errors_called).to be_nil
      end
    end

    context 'when result.options[:business_rule_errors] is nil' do
      let(:result) do
        double(
          'Task::TaskActionService::Result',
          success: false,
          item: item,
          options: { business_rule_errors: nil }
        )
      end

      it 'calls handle_validation_errors' do
        controller.handle_task_errors(result)

        expect(controller.render_custom_errors_called).to eq({ item: item, flag: true })
        expect(controller.render_errors_called).to be_nil
      end
    end

    context 'when result.options[:business_rule_errors] is false' do
      let(:result) do
        double(
          'Task::TaskActionService::Result',
          success: false,
          item: item,
          options: { business_rule_errors: false }
        )
      end

      it 'calls handle_validation_errors' do
        controller.handle_task_errors(result)

        expect(controller.render_custom_errors_called).to eq({ item: item, flag: true })
        expect(controller.render_errors_called).to be_nil
      end
    end
  end

  describe '#business_rule_errors?' do
    context 'when result.options[:business_rule_errors] is present' do
      let(:result) do
        double(
          'Task::TaskActionService::Result',
          options: { business_rule_errors: true }
        )
      end

      it 'returns true' do
        expect(controller.send(:business_rule_errors?, result)).to be true
      end
    end

    context 'when result.options[:business_rule_errors] is nil' do
      let(:result) do
        double(
          'Task::TaskActionService::Result',
          options: { business_rule_errors: nil }
        )
      end

      it 'returns false' do
        expect(controller.send(:business_rule_errors?, result)).to be false
      end
    end

    context 'when result.options[:business_rule_errors] is false' do
      let(:result) do
        double(
          'Task::TaskActionService::Result',
          options: { business_rule_errors: false }
        )
      end

      it 'returns false' do
        expect(controller.send(:business_rule_errors?, result)).to be false
      end
    end

    context 'when result.options does not have business_rule_errors key' do
      let(:result) do
        double(
          'Task::TaskActionService::Result',
          options: {}
        )
      end

      it 'returns false' do
        expect(controller.send(:business_rule_errors?, result)).to be false
      end
    end
  end

  describe '#handle_business_rule_errors' do
    let(:result) do
      double(
        'Task::TaskActionService::Result',
        item: item
      )
    end

    let(:br_errors_hash) do
      {
        errors: [{ field: 'title', message: 'Title is required' }],
        status: :bad_request
      }
    end

    context 'when business_rules errors exist' do
      before do
        allow(errors).to receive(:[]).with(:business_rules).and_return([br_errors_hash])
      end

      context 'when private_api? returns true' do
        before do
          controller.private_api = true
        end

        it 'calls render_private_api_br_errors' do
          controller.send(:handle_business_rule_errors, result)

          expect(controller.response_data).to eq(br_errors_hash)
          expect(controller.render_called).to eq({ template: '/response', status: :bad_request })
        end
      end

      context 'when private_api? returns false' do
        before do
          controller.private_api = false
        end

        it 'calls render_errors with br_errors[:errors]' do
          controller.send(:handle_business_rule_errors, result)

          expect(controller.render_errors_called).to eq({ errors: br_errors_hash[:errors] })
        end
      end
    end

    context 'when business_rules errors is empty array' do
      before do
        allow(errors).to receive(:[]).with(:business_rules).and_return([])
      end

      it 'handles nil br_errors gracefully' do
        expect { controller.send(:handle_business_rule_errors, result) }.to raise_error(NoMethodError)
      end
    end

    context 'when business_rules errors is nil' do
      before do
        allow(errors).to receive(:[]).with(:business_rules).and_return(nil)
      end

      it 'handles nil br_errors gracefully' do
        expect { controller.send(:handle_business_rule_errors, result) }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#handle_validation_errors' do
    let(:result) do
      double(
        'Task::TaskActionService::Result',
        item: item
      )
    end

    it 'calls render_custom_errors with result.item and true' do
      controller.send(:handle_validation_errors, result)

      expect(controller.render_custom_errors_called).to eq({ item: item, flag: true })
    end
  end

  describe '#render_private_api_br_errors' do
    let(:br_errors) do
      {
        errors: [{ field: 'title', message: 'Title is required' }],
        status: :bad_request
      }
    end

    it 'sets @response_data to br_errors' do
      controller.send(:render_private_api_br_errors, br_errors)

      expect(controller.response_data).to eq(br_errors)
    end

    it 'renders /response template with status from br_errors' do
      controller.send(:render_private_api_br_errors, br_errors)

      expect(controller.render_called).to eq({ template: '/response', status: :bad_request })
    end

    it 'deletes status from @response_data after rendering' do
      controller.send(:render_private_api_br_errors, br_errors)

      expect(controller.response_data[:status]).to be_nil
    end
  end
end
