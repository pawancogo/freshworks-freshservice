# frozen_string_literal: true
require 'rspec'
RSpec.describe ServiceBot do
  describe '#slack_install_version' do
    context 'when redis key is not present' do
      it 'should return stable version' do
        version = ServiceBot.slack_install_version
        expect(version).to eq('3')
      end
    end

    context 'when multi modal support and slack reactions write is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
      end

      it 'should return version 6' do
        version = ServiceBot.slack_install_version
        expect(version).to eq('5')
      end
    end

    context 'when multi modal support is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(false)
      end

      it 'should return version 5' do
        version = ServiceBot.slack_install_version
        expect(version).to eq('5')
      end
    end
  end

  describe '#ms_teams_install_version' do
    it 'should return stable version' do
      version = ServiceBot.ms_teams_install_version
      expect(version).to eq('V6')
    end

    context 'when multi modal support is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      end

      it 'should return version 5' do
        version = ServiceBot.ms_teams_install_version
        expect(version).to eq('V7')
      end
    end
  end

  describe '#sanitize_all' do
    it 'should remove user mentions, channel mentions, and bot mentions' do
      input = "Hello <FC_BOT:U08BFRKDFTJ:Servicebot Staging>, check this out <@bot>"
      sanitized = ServiceBot.sanitize_all(input)
      expect(sanitized).to eq('Hello , check this out')
    end

    it 'should handle nil input' do
      expect(ServiceBot.sanitize_all(nil)).to eq('')
    end

    it 'should remove extra spaces' do
      input = "  Hello   World  "
      sanitized = ServiceBot.sanitize_all(input)
      expect(sanitized).to eq('Hello World')
    end
  end

  describe '#sanitize' do
    it 'should handle nil input' do
      expect(ServiceBot.sanitize(nil)).to eq('')
    end
  end

  describe 'GCHAT_STABLE_VERSION' do
    it 'equals 1' do
      expect(ServiceBot::GCHAT_STABLE_VERSION).to eq('1')
    end
  end

  describe 'GCHAT_ATTACHMENT_VERSION' do
    it 'equals 1' do
      expect(ServiceBot::GCHAT_ATTACHMENT_VERSION).to eq('1')
    end
  end

  describe 'EVENT_SOURCE' do
    it 'includes gchat mapped to freshchannels::gchat' do
      expect(ServiceBot::EVENT_SOURCE[:gchat]).to eq('freshchannels::gchat')
    end
  end

  describe '.gchat_install_version' do
    it 'returns the GCHAT_STABLE_VERSION' do
      expect(ServiceBot.gchat_install_version).to eq(ServiceBot::GCHAT_STABLE_VERSION)
    end
  end
end
