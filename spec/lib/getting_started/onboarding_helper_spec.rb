# frozen_string_literal: true
require 'spec_helper'

module GettingStarted
  RSpec.describe OnboardingHelper do
    let(:helper) { Object.new.extend(described_class) }

    describe '#personalization_data' do
      it 'returns personalization data from progress_config' do
        allow(Config).to receive(:nuo_progress_config).and_return({ personalization: { q2: ['option1'], q3: ['option2'] } })
        expect(helper.send(:personalization_data)).to eq({ q2: ['option1'], q3: ['option2'] }.with_indifferent_access)
      end

      it 'returns an empty hash if personalization data is not present in progress_config' do
        allow(Config).to receive(:nuo_progress_config).and_return(nil)
        expect(helper.send(:personalization_data)).to eq({})
      end
    end

    context '#segment' do
      it 'returns the segment based on personalization data' do
        allow(helper).to receive(:personalization_data).and_return({ q2: ['option2'] })
        expect(helper.send(:segment)).to eq('smb')
      end

      it 'returns the default segment if personalization data is empty' do
        allow(helper).to receive(:personalization_data).and_return({})
        expect(helper.send(:segment)).to eq(OnboardingConstants::DEFAULT_SEGMENT)
      end
    end

    context '#industry' do
      it 'returns the industry based on personalization data' do
        allow(helper).to receive(:personalization_data).and_return({ q3: ['option2'] })
        expect(helper.send(:industry)).to eq('education')
      end

      it 'returns the default industry if personalization data is empty' do
        allow(helper).to receive(:personalization_data).and_return({})
        expect(helper.send(:industry)).to eq(OnboardingConstants::DEFAULT_INDUSTRY)
      end
    end

    context '#progress_config' do
      it 'returns the account onboarding progress config from cache' do
        config_data = { personalization: { q2: ['option1'], q3: ['option2'] } }
        allow(Config).to receive(:nuo_progress_config).and_return(config_data)
        expect(helper.send(:progress_config)).to eq(config_data)
      end

      it 'returns an empty hash if account onboarding data is not there in cache' do
        allow(Config).to receive(:nuo_progress_config).and_return(nil)
        expect(helper.send(:progress_config)).to eq({})
      end
    end
  end
end
