# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FormService::FormAccess::FormAccessService, type: :feature do
  let(:form_context) do
    double('FormContext',
           form_name: 'problem_form',
           form_module_key: :global_problem_form,
           module_id: 16,
           workspace_id: 2,
           global_form_name: 'global_problem_form')
  end

  subject(:service) { described_class.new(form_context) }

  describe '#initialize' do
    it 'stores the form_context' do
      expect(service.form_context).to eq(form_context)
    end
  end

  describe '#form_context' do
    it 'is accessible via attr_reader' do
      expect(service).to respond_to(:form_context)
    end
  end

  describe '#create_form' do
    let(:account) { double('Account') }

    context 'when form already exists' do
      let(:existing_form) { double('Form') }

      before do
        allow(form_context).to receive(:get_form).with(account).and_return(existing_form)
      end

      it 'returns the existing form without creating a new one' do
        expect(form_context).not_to receive(:build_form)
        expect(service.create_form(account)).to eq(existing_form)
      end
    end

    context 'when form does not exist' do
      let(:new_form) { double('Form') }

      before do
        allow(form_context).to receive(:get_form).with(account).and_return(nil)
        allow(form_context).to receive(:build_form).and_return(new_form)
        allow(new_form).to receive(:fields=)
        allow(new_form).to receive(:save!)
      end

      it 'builds a new form with the correct attributes' do
        expected_attrs = {
          name: 'problem_form',
          module_id: ::FormService::Constants::FORM_MODULES[:global_problem_form],
          workspace_id: 2,
          active: true
        }
        expect(form_context).to receive(:build_form).with(expected_attrs, account).and_return(new_form)
        service.create_form(account)
      end

      it 'sets the fields on the new form' do
        fields = [double('Field1'), double('Field2')]
        expect(new_form).to receive(:fields=).with(fields)
        service.create_form(account, fields)
      end

      it 'saves the form' do
        expect(new_form).to receive(:save!)
        service.create_form(account)
      end

      it 'returns the newly created form' do
        expect(service.create_form(account)).to eq(new_form)
      end

      context 'when no fields are provided' do
        it 'sets an empty fields array' do
          expect(new_form).to receive(:fields=).with([])
          service.create_form(account)
        end
      end
    end
  end

  describe '#build_form_attributes' do
    it 'returns a hash with name, module_id, workspace_id, and active' do
      result = service.build_form_attributes
      expect(result).to eq(
        name: 'problem_form',
        module_id: ::FormService::Constants::FORM_MODULES[:global_problem_form],
        workspace_id: 2,
        active: true
      )
    end
  end

  describe '#build_global_form_attributes' do
    it 'returns a hash with global form name and global workspace display id' do
      result = service.build_global_form_attributes
      expect(result).to eq(
        name: 'global_problem_form',
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        module_id: 16,
        active: true
      )
    end
  end
end
