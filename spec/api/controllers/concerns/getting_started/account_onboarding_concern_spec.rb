# frozen_string_literal: true
require 'spec_helper'

module GettingStarted
  RSpec.describe AccountOnboardingConcern do
    let(:controller_class) { Class.new { include AccountOnboardingConcern } }
    let(:controller_instance) { controller_class.new }

    before(:each) do
      allow(controller_instance).to receive(:params).and_return({ 'controller' => 'admin/email_configs', 'action' => 'update' })
      allow_any_instance_of(Account).to receive(:personalized_onboarding?).and_return(true)
    end

    describe '#can_save_progress?' do
      it 'returns true if step is incomplete' do
        allow(controller_instance).to receive(:incomplete_steps).and_return(['setup_email'])
        allow(controller_instance).to receive(:get_step_mapping).and_return({ step_name: 'setup_email' })
        expect(controller_instance.send(:can_save_progress?)).to be_truthy
      end

      it 'returns false if step is complete' do
        allow(controller_instance).to receive(:incomplete_steps).and_return([])
        expect(controller_instance.send(:can_save_progress?)).to be_falsey
      end

      context 'trial subscription' do
        it 'returns false if not in trial' do
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
          expect(controller_instance.send(:can_save_progress?)).to be_falsey
        end

        it 'returns true if in trial' do
          allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
          expect(controller_instance.send(:can_save_progress?)).to be_truthy
        end

        it 'returns nil if subscription cache is empty' do
          allow_any_instance_of(Account).to receive(:subscription_from_cache).and_return(nil)
          expect(controller_instance.send(:can_save_progress?)).to be_nil
        end
      end

      context 'check personalized_onboarding flag' do
        it 'returns false if personalized_onboarding? is false' do
          allow(account).to receive(:personalized_onboarding?).and_return(false)
          expect(controller_instance.send(:can_save_progress?)).to be_falsey
        end

        it 'returns true if personalized_onboarding? is true' do
          allow(account).to receive(:personalized_onboarding?).and_return(true)
          expect(controller_instance.send(:can_save_progress?)).to be_truthy
        end
      end
    end

    describe '#save_onboarding_progress' do
      it 'saves progress correctly' do
        allow(controller_instance).to receive(:progress_config).and_return({})
        allow(controller_instance).to receive(:construct_progress_data).and_return({ 'onboarding' => { 'setup_email' => true } })
        expect(Config).to receive(:nuo_progress=).with({ 'onboarding' => { 'setup_email' => true } })
        controller_instance.send(:save_onboarding_progress)
      end
    end

    describe '#get_step_mapping' do
      context 'when secondary_workspace? is false' do
        it 'returns step mapping based on controller and action' do
          step_mapping = controller_instance.send(:get_step_mapping)
          expect(step_mapping[:step_name]).to eq('setup_email')
          expect(step_mapping[:category]).to eq('onboarding')
        end

        it 'returns an empty hash if no default mapping is found' do
          allow(controller_instance).to receive(:controller_mapping).and_return([])
          step_mapping = controller_instance.send(:get_step_mapping)
          expect(step_mapping).to eq({})
        end
      end

      context 'when secondary_workspace? is true' do
        before(:each) do
          allow(controller_instance).to receive(:secondary_workspace?).and_return(true)
        end

        it 'returns secondary workspace step mapping' do
          step_mapping = controller_instance.send(:get_step_mapping)
          expect(step_mapping[:step_name]).to eq('setup_email_channel')
        end

        it 'returns an empty hash if no default mapping is found' do
          allow(controller_instance).to receive(:controller_mapping).and_return([])
          step_mapping = controller_instance.send(:get_step_mapping)
          expect(step_mapping).to eq({})
        end
      end
    end

    describe '#incomplete_steps' do
      it 'returns incomplete steps' do
        allow(controller_instance).to receive(:group_steps_by_completion_status).and_return({ completed_steps: [], incomplete_steps: %w[setup_email resolve_ticket] })
        expect(controller_instance.send(:incomplete_steps)).to eq(%w[setup_email resolve_ticket])
      end
    end

    describe '#controller_mapping' do
      it 'returns correct mapping key' do
        expect(controller_instance.send(:controller_mapping)).to eq([{'category' => 'onboarding', 'step_name' => 'setup_email'}, {'category' => 'recommended_features', 'secondary_workspace' => true, 'step_name' => 'setup_email_channel', 'sub_category' => 'esm'}])
      end
    end

    describe '#construct_progress_data' do
      it 'constructs progress data for onboarding step' do
        allow(controller_instance).to receive(:get_step_mapping).and_return({ step_name: 'setup_email', category: 'onboarding' })
        progress_data = controller_instance.send(:construct_progress_data)
        expect(progress_data).to eq({ 'onboarding' => { 'setup_email' => true } })
      end

      it 'constructs progress data for recommended_features step' do
        step_mapping = {step_name: 'create_ticket', category: 'recommended_features', sub_category: 'ticketing'}
        allow(controller_instance).to receive(:get_step_mapping).and_return(step_mapping)
        progress_data = controller_instance.send(:construct_progress_data)
        expect(progress_data).to eq({'recommended_features' => {'ticketing' => {'create_ticket' => true}}})
      end
    end
  end
end
