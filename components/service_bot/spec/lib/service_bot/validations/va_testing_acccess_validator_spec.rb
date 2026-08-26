# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Validators::VaTestingAccessValidator do
  let(:params) { {} }
  let(:channel_user) { double('channel_user', id: 1) }
  let(:current_account) { double('current_account', chat_ai_agent_studio_enabled?: false) }
  let(:testing_config_service) { double('testing_config_service') }
  let(:validator) { described_class.new(params) }
  before do
    allow(User).to receive(:current).and_return(channel_user)
    allow(Account).to receive(:current).and_return(current_account)
    allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
  end

  describe '#valid??' do
    context 'when skip validation' do
      it 'returns true' do
        allow(validator).to receive(:skip_validation?).and_return(true)
        expect(validator.valid?).to eq(true)
      end
    end

    context 'when testing access' do
      it 'returns true' do
        allow(validator).to receive(:skip_validation?).and_return(false)
        allow(validator).to receive(:testing_access?).and_return(true)
        expect(validator.valid?).to eq(true)
      end
    end

    context 'when neither skip validation nor testing access' do
      it 'returns false' do
        allow(validator).to receive(:skip_validation?).and_return(false)
        allow(validator).to receive(:testing_access?).and_return(false)
        expect(validator.valid?).to eq(false)
      end
    end
  end

  describe '#skip_validation?' do
    context 'when restricted events, platforms, and testing mode are enabled' do
      it 'returns false' do
        allow(validator).to receive(:restricted_events?).and_return(true)
        allow(validator).to receive(:restricted_platforms?).and_return(true)
        allow(validator).to receive(:testing_mode_enabled?).and_return(true)
        allow(validator).to receive(:chat_ai_agent_deployed_in_account_level?).and_return(true)
        expect(validator.send(:skip_validation?)).to eq(false)
      end
    end

    context 'when any of restricted events, platforms, or testing mode is disabled' do
      it 'returns true' do
        allow(validator).to receive(:restricted_events?).and_return(false)
        allow(validator).to receive(:restricted_platforms?).and_return(true)
        allow(validator).to receive(:testing_mode_enabled?).and_return(true)
        expect(validator.send(:skip_validation?)).to eq(true)
      end
    end
  end

  describe '#restricted_events?' do
    context 'when event is in the allowed events' do
      it 'returns true' do
        params[:event] = 'MESSAGE_RECEIVED'
        expect(validator.send(:restricted_events?)).to eq(true)
      end
    end

    context 'when event is not in the allowed events' do
      it 'returns false' do
        params[:event] = 'INVALID_EVENT'
        expect(validator.send(:restricted_events?)).to eq(false)
      end
    end
  end

  describe '#restricted_platforms?' do
    context 'when channel type is in the allowed platforms' do
      it 'returns true' do
        params[:channel_type] = 'SLACK'
        expect(validator.send(:restricted_platforms?)).to eq(true)
      end
    end

    context 'when channel type is not in the allowed platforms' do
      it 'returns false' do
        params[:channel_type] = 'invalid_platform'
        expect(validator.send(:restricted_platforms?)).to eq(false)
      end
    end
  end

  describe '#testing_mode_enabled?' do
    context 'when testing mode is enabled' do
      it 'returns true' do
        allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(true)
        expect(validator.send(:testing_mode_enabled?)).to eq(true)
      end
    end

    context 'when testing mode is disabled' do
      it 'returns false' do
        allow(testing_config_service).to receive(:testing_mode_enabled?).and_return(false)
        expect(validator.send(:testing_mode_enabled?)).to eq(false)
      end
    end
  end

  describe '#testing_access?' do
    context 'when source is DM and user is in testing group' do
      it 'returns true' do
        allow(validator).to receive(:dm_source?).and_return(true)
        allow(testing_config_service).to receive(:user_in_testing_group?).with(1).and_return(true)
        expect(validator.send(:testing_access?)).to eq(true)
      end
    end

    context 'when source is not DM and either user or channel is not in testing group' do
      it 'returns false' do
        allow(validator).to receive(:dm_source?).and_return(false)
        allow(testing_config_service).to receive(:user_in_testing_group?).with(1).and_return(false)
        allow(testing_config_service).to receive(:channel_in_testing_group?).with('group_id').and_return(true)
        expect(validator.send(:testing_access?)).to eq(false)
      end
    end
  end

  describe '#dm_source?' do
    context 'when source is DM' do
      it 'returns true' do
        params[:metadata] = { source: 'DM' }
        expect(validator.send(:dm_source?)).to eq(true)
      end
    end

    context 'when source is not DM and group_id is blank' do
      it 'returns true' do
        params[:metadata] = { source: 'OTHER' }
        params[:group_id] = nil
        expect(validator.send(:dm_source?)).to eq(true)
      end
    end

    context 'when source is not DM and group_id is present' do
      it 'returns false' do
        params[:metadata] = { source: 'OTHER' }
        params[:group_id] = 'group_id'
        expect(validator.send(:dm_source?)).to eq(false)
      end
    end
  end

  describe '#restricted_platforms?' do
    context 'when channel type is in the allowed platforms' do
      it 'returns true' do
        params[:channel_type] = 'SLACK'
        expect(validator.send(:restricted_platforms?)).to eq(true)
      end
    end

    context 'when channel type is not in the allowed platforms' do
      it 'returns false' do
        params[:channel_type] = 'invalid_platform'
        expect(validator.send(:restricted_platforms?)).to eq(false)
      end
    end
  end

  describe '#testing_config_service' do
    it 'returns an instance of TestingConfigService' do
      expect(validator.send(:testing_config_service)).to eq(testing_config_service)
    end
  end

  describe '#user_in_testing_group?' do
    it 'delegates to testing_config_service' do
      expect(testing_config_service).to receive(:user_in_testing_group?).with(1)
      validator.send(:user_in_testing_group?, 1)
    end
  end

  describe '#channel_in_testing_group?' do
    it 'delegates to testing_config_service' do
      expect(testing_config_service).to receive(:channel_in_testing_group?).with('group_id')
      validator.send(:channel_in_testing_group?, 'group_id')
    end
  end
end
