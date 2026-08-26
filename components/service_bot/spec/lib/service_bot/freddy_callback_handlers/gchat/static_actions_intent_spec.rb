# frozen_string_literal: true

require 'spec_helper'
require_relative 'static_actions/payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActionsIntent, type: :controller do
  include GchatStaticActionsPayloadHelper

  describe '#call' do
    context 'when scope is DM' do
      it 'delegates to Gchat::StaticActions::Dm' do
        dm_handler = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Dm, call: 'dm_success')
        allow(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Dm).to receive(:new).and_return(dm_handler)

        result = described_class.new(params: static_action_params(scope: 'DM')).call

        expect(result).to eq('dm_success')
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Dm).to have_received(:new).with(params: static_action_params(scope: 'DM'))
      end
    end

    context 'when scope is GROUP' do
      it 'delegates to Gchat::StaticActions::Group' do
        group_handler = instance_double(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group, call: 'group_success')
        allow(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group).to receive(:new).and_return(group_handler)

        result = described_class.new(params: static_action_params(scope: 'GROUP')).call

        expect(result).to eq('group_success')
        expect(ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group).to have_received(:new).with(params: static_action_params(scope: 'GROUP'))
      end
    end
  end
end
