# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::ProblemField do
  include Itil::AdminHelper

  it 'returns false when custom BO lookup is not supported' do
    problem_field = Itil::ProblemField.new
    expect(problem_field.custom_bo_lookup_supported?).to be_falsey
  end

  it 'should split the label of the field' do
    problemfield = described_class.new(label: '    label   test   ', name: 'label test', field_type: 'custom_text')
    problemfield.validate!
    expect(problemfield.label).to eq('label   test')
  end

  describe 'AR Persistence Logger' do
    context 'Create field log' do
      it 'logs create via Rails.logger in non-prod' do
        allow(Rails.logger).to receive(:info).and_call_original
        create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        expect(Rails.logger).to have_received(:info).with(/model_class=Itil::ProblemField,ar_type=create/)
      end

      it 'does not log create in production' do
        allow(Rails.env).to receive(:production?).and_return(true)
        allow(Rails.logger).to receive(:info).and_call_original
        expect(Rails.logger).not_to receive(:info).with(/model_class=Itil::ProblemField,ar_type=create/)
        create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      end
    end

    context 'Update field log' do
      it 'logs update via Rails.logger in non-prod' do
        allow(Rails.logger).to receive(:info).and_call_original
        prob_field = create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        prob_field.update(label: 'updated_label')
        expect(Rails.logger).to have_received(:info).with(/model_class=Itil::ProblemField,ar_type=update/)
      end

      it 'does not log update in production' do
        allow(Rails.env).to receive(:production?).and_return(true)
        prob_field = create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        allow(Rails.logger).to receive(:info).and_call_original
        expect(Rails.logger).not_to receive(:info).with(/model_class=Itil::ProblemField,ar_type=update/)
        prob_field.update(label: 'updated_label')
      end
    end

    context 'Delete field log' do
      it 'logs destroy via Rails.logger in non-prod' do
        allow(Rails.logger).to receive(:info).and_call_original
        prob_field = create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        prob_field.destroy
        expect(Rails.logger).to have_received(:info).with(/model_class=Itil::ProblemField,ar_type=delete/)
      end

      it 'does not log destroy in production' do
        allow(Rails.env).to receive(:production?).and_return(true)
        prob_field = create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        allow(Rails.logger).to receive(:info).and_call_original
        expect(Rails.logger).not_to receive(:info).with(/model_class=Itil::ProblemField,ar_type=delete/)
        prob_field.destroy
      end
    end

    context 'Destroy! field log' do
      it 'logs destroy! via Rails.logger in non-prod' do
        allow(Rails.logger).to receive(:info).and_call_original
        prob_field = create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        prob_field.destroy!
        expect(Rails.logger).to have_received(:info).with(/model_class=Itil::ProblemField,ar_type=delete/).at_least(:once)
      end

      it 'does not log destroy! in production' do
        allow(Rails.env).to receive(:production?).and_return(true)
        prob_field = create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        allow(Rails.logger).to receive(:info).and_call_original
        expect(Rails.logger).not_to receive(:info).with(/model_class=Itil::ProblemField,ar_type=delete/)
        prob_field.destroy!
      end
    end

    context 'update_all log' do
      it 'logs update_all via Rails.logger in non-prod' do
        allow(Rails.logger).to receive(:info).and_call_original
        prob_field = create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        described_class.where(id: prob_field.id).update_all(label: 'updated_via_update_all')
        expect(Rails.logger).to have_received(:info).with(/model_class=Itil::ProblemField,ar_type=update/)
      end

      it 'does not log update_all in production' do
        allow(Rails.env).to receive(:production?).and_return(true)
        allow(Rails.logger).to receive(:info).and_call_original
        prob_field = create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        expect(Rails.logger).not_to receive(:info).with(/model_class=Itil::ProblemField,ar_type=update/)
        described_class.where(id: prob_field.id).update_all(label: 'updated_via_update_all')
      end
    end

    context 'delete_all log' do
      it 'logs delete_all via Rails.logger in non-prod' do
        allow(Rails.logger).to receive(:info).and_call_original
        prob_field = create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        described_class.where(id: prob_field.id).delete_all
        expect(Rails.logger).to have_received(:info).with(/model_class=Itil::ProblemField,ar_type=delete/)
      end

      it 'does not log delete_all in production' do
        allow(Rails.env).to receive(:production?).and_return(true)
        allow(Rails.logger).to receive(:info).and_call_original
        prob_field = create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        expect(Rails.logger).not_to receive(:info).with(/model_class=Itil::ProblemField,ar_type=delete/)
        described_class.where(id: prob_field.id).delete_all
      end
    end

    context 'when caller_location is blank (AR persistence logger)' do
      it 'returns early and does not log' do
        prob_field = create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        # Stub caller_locations so that after select we have only 1 element => locations[1] is nil
        single_location = double('location', path: Rails.root.join('/some_file.rb').to_s, label: 'block', lineno: 1)
        allow(prob_field).to receive(:caller_locations).and_return([single_location])

        allow(Rails.logger).to receive(:info).and_call_original
        prob_field.update(label: 'updated_label')

        expect(Rails.logger).not_to have_received(:info).with(/model_class=Itil::ProblemField,ar_type=update/)
      end
    end

    context 'Fields cache log' do
      it 'logs via Rails.logger in non-prod when calling field cache' do
        allow(Rails.logger).to receive(:info).and_call_original
        create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        @account.problem_fields_from_cache
        expect(Rails.logger).to have_received(:info).with(/model_class=problem_fields_cache,ar_type=read/)
      end

      it 'does not log create in production when calling field cache' do
        allow(Rails.env).to receive(:production?).and_return(true)
        allow(Rails.logger).to receive(:info).and_call_original
        expect(Rails.logger).not_to receive(:info).with(/model_class=problem_fields_cache,ar_type=read/)
        create_custom_field('problem', { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
        @account.problem_fields_from_cache
      end
    end
  end
end
