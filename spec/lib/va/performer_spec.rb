# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Va::Performer, type: :helper do
  include TicketHelper

  setup :activate_authlogic

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @evaluate_on = create_ticket
  end

  let(:system_user) { double(system_user?: true) }

  it 'return if doer is nil when system trigger is enabled' do
    @account.features.system_trigger_workflow.create
    Va::Performer.new({type: 1}).matches?(nil, @evaluate_on)
    ensure
      @account.features.system_trigger_workflow.destroy
  end

  describe '#system_event_performed?' do
    let(:performer) { described_class.new(type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:system_event]) }

    it 'returns true when ER system events are enabled and doer is system user' do
      allow(Account).to receive_message_chain(:current, :er_system_events?).and_return(true)
      doer = double(system_user?: true)

      expect(performer.send(:system_event_performed?, doer, nil)).to be(true)
    end

    it 'returns false when ER system events disabled' do
      allow(Account).to receive_message_chain(:current, :er_system_events?).and_return(false)
      doer = double(system_user?: true)

      expect(performer.send(:system_event_performed?, doer, nil)).to be(false)
    end

    it 'returns false when doer is not system user' do
      allow(Account).to receive_message_chain(:current, :er_system_events?).and_return(true)
      doer = double(system_user?: false)

      expect(performer.send(:system_event_performed?, doer, nil)).to be(false)
    end
  end
end
