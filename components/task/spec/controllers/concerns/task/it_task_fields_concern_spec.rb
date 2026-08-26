# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Task::ItTaskFieldsConcern, type: :controller do
  let(:test_class) do
    Class.new do
      def self.before_action(*); end
      def self.skip_before_action(*); end

      include Task::ItTaskFieldsConcern

      attr_accessor :params_hash, :rendered_error, :current_account_stub

      def params
        params_hash || {}
      end

      def parent_module
        :ticket
      end

      def cname
        'ticket_task_field'
      end

      def current_account
        current_account_stub
      end

      def action_name
        'update'
      end

      def render_service_errors(error_payload, status)
        @rendered_error = { payload: error_payload, status: status }
      end
    end
  end

  let(:controller) { test_class.new }
  let(:scoper_stub) { double('TaskForm') }

  before do
    controller.current_account_stub = double('Account', ticket_task_form: scoper_stub)
  end

  describe '#validate_params' do
    context 'when params[cname] is blank' do
      it 'does not instantiate validation at all' do
        controller.params_hash = { 'ticket_task_field' => '' }
        expect(Itil::ItTaskFieldsValidation).not_to receive(:new)
        controller.send(:validate_params)
        expect(controller.rendered_error).to be_nil
      end
    end

    context 'when validation passes' do
      let(:validation_instance) { double('ItTaskFieldsValidation', valid?: true) }

      before do
        controller.params_hash = { 'ticket_task_field' => '[]' }
        allow(Itil::ItTaskFieldsValidation).to receive(:new)
          .with(controller.params_hash, scoper_stub, cname: 'ticket_task_field')
          .and_return(validation_instance)
      end

      it 'does not render errors' do
        controller.send(:validate_params)
        expect(controller.rendered_error).to be_nil
      end
    end

    context 'when validation fails' do
      let(:validation_instance) { double('ItTaskFieldsValidation', valid?: false, errors: ['Field type is not enabled']) }

      before do
        controller.params_hash = { 'ticket_task_field' => '[{"type":1028}]' }
        allow(Itil::ItTaskFieldsValidation).to receive(:new)
          .with(controller.params_hash, scoper_stub, cname: 'ticket_task_field')
          .and_return(validation_instance)
      end

      it 'renders errors with status 400' do
        controller.send(:validate_params)
        expect(controller.rendered_error).not_to be_nil
        expect(controller.rendered_error[:status]).to eq(400)
      end

      it 'passes the error messages from validation' do
        controller.send(:validate_params)
        expect(controller.rendered_error[:payload][:error_msg]).to eq(['Field type is not enabled'])
      end
    end
  end

  describe '#sanitize_field_by_type' do
    context 'when field is a formula field with field_options present' do
      it 'deletes expression_details (string and symbol keys) from field_options' do
        field = {
          'label' => 'FormulaField', 'type' => 1001,
          'field_options' => {
            'formula' => 'true', 'expr' => "concat('a','b')",
            'expression_details' => { 'ui_expr' => "concat('a','b')" },
            :expression_details => { 'ui_expr' => "concat('a','b')" }
          },
          'custom' => true
        }
        allow(controller).to receive(:sanitize_help_text)
        controller.send(:sanitize_field_by_type, field)
        expect(field.dig('field_options', 'expression_details')).to be_nil
        expect(field.dig('field_options', :expression_details)).to be_nil
      end
    end

    context 'when field is a formula field without expression_details' do
      it 'completes without error when expression_details keys are absent' do
        field = {
          'label' => 'NoED', 'type' => 1001,
          'field_options' => { 'formula' => 'true', 'expr' => '1+1' },
          'custom' => true
        }
        allow(controller).to receive(:sanitize_help_text)
        expect { controller.send(:sanitize_field_by_type, field) }.not_to raise_error
        expect(field['field_options']).not_to have_key('expression_details')
      end
    end

    context 'when field is an attachment field' do
      it 'sanitizes allowed_file_types' do
        field = {
          'label' => 'AttachField',
          'type' => Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
          'field_options' => { 'allowed_file_types' => [' PDF ', 'doc'].to_json },
          'custom' => true
        }
        controller.send(:sanitize_field_by_type, field)
        parsed = JSON.parse(field.dig('field_options', 'allowed_file_types'))
        expect(parsed).to match_array(%w[.pdf .doc])
      end
    end

    context 'when field is neither formula nor attachment' do
      it 'does nothing' do
        field = { 'label' => 'TextField', 'type' => 1001, 'field_options' => { 'some' => 'data' }, 'custom' => true }
        allow(controller).to receive(:formula_field?).and_return(false)
        allow(controller).to receive(:attachment_field?).and_return(false)
        original = field.deep_dup
        controller.send(:sanitize_field_by_type, field)
        expect(field).to eq(original)
      end
    end
  end

  describe '#render_task_field_errors' do
    context 'when errors is a plain array' do
      it 'renders the array directly' do
        controller.send(:render_task_field_errors, ['RTE not enabled', 'Another error'])
        expect(controller.rendered_error[:payload][:error_msg]).to eq(['RTE not enabled', 'Another error'])
        expect(controller.rendered_error[:status]).to eq(400)
      end
    end

    context 'when errors is a single string wrapped in Array()' do
      it 'wraps the string in an array' do
        controller.send(:render_task_field_errors, 'Single error')
        expect(controller.rendered_error[:payload][:error_msg]).to eq(['Single error'])
        expect(controller.rendered_error[:status]).to eq(400)
      end
    end

    context 'when errors is empty' do
      it 'renders an empty array' do
        controller.send(:render_task_field_errors, [])
        expect(controller.rendered_error[:payload][:error_msg]).to eq([])
        expect(controller.rendered_error[:status]).to eq(400)
      end
    end
  end
end
