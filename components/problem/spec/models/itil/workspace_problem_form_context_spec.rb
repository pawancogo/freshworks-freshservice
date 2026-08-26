# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::WorkspaceProblemFormContext, type: :model do
  subject(:context) { described_class.new }

  describe 'class hierarchy' do
    it 'inherits from FormService::FormAccess::BaseFormContext' do
      expect(described_class.superclass).to eq(FormService::FormAccess::BaseFormContext)
    end
  end

  describe 'constants' do
    it 'sets FORM_NAME to workspace_problem_form' do
      expect(described_class::FORM_NAME).to eq('workspace_problem_form')
    end

    it 'sets MODULE_ID to workspace_problem' do
      expect(described_class::MODULE_ID).to eq('workspace_problem')
    end
  end

  describe '#form_name (inherited from BaseFormContext)' do
    it 'returns the FORM_NAME constant' do
      expect(context.form_name).to eq('workspace_problem_form')
    end
  end

  describe '#module_id (inherited from BaseFormContext)' do
    it 'returns the MODULE_ID constant' do
      expect(context.module_id).to eq('workspace_problem')
    end
  end

  describe '#form_class' do
    it 'returns Itil::WorkspaceProblemForm' do
      expect(context.form_class).to eq(Itil::WorkspaceProblemForm)
    end
  end

  describe '#get_form' do
    it 'returns the workspace_problem_form from the workspace' do
      form = double('WorkspaceProblemForm')
      workspace = double('Workspace', workspace_problem_form: form)
      expect(context.get_form(workspace)).to eq(form)
    end
  end

  describe '#build_form' do
    it 'builds a workspace_problem_form on the workspace' do
      form = double('WorkspaceProblemForm')
      workspace = double('Workspace')
      allow(workspace).to receive(:build_workspace_problem_form).with({ name: 'test' }).and_return(form)

      expect(context.build_form({ name: 'test' }, workspace)).to eq(form)
    end
  end

  describe '#form_module_key' do
    it 'returns :local_workspace_problem_form' do
      expect(context.form_module_key).to eq(:local_workspace_problem_form)
    end
  end

  describe '#workspace_id' do
    it 'returns display_id from the current workspace' do
      workspace = double('Workspace', display_id: 42)
      allow(Workspace).to receive(:current).and_return(workspace)
      expect(context.workspace_id).to eq(42)
    end

    it 'returns nil when Workspace.current is nil' do
      allow(Workspace).to receive(:current).and_return(nil)
      expect(context.workspace_id).to be_nil
    end
  end

  describe '#override_create_global? (inherited from BaseFormContext)' do
    it 'returns false' do
      expect(context.override_create_global?).to be false
    end
  end
end
