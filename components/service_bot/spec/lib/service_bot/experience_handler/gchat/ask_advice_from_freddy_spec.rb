# frozen_string_literal: true

require 'spec_helper'

# Pin the GChat-flavoured subclass: its sole responsibility is to wrap the base
# +AskAdviceFromFreddy+ result through +Gchat::ResponseWrapper+ so the GChat
# webhook gets a well-formed FreshConnect envelope. All actual freddy/advice
# business logic still lives in the base class and is covered by
# +ask_advice_from_freddy_spec.rb+.
RSpec.describe ServiceBot::ExperienceHandler::Gchat::AskAdviceFromFreddy, type: :unit do
  let(:freddy_payload) { { foo: :bar } }

  before do
    # Stub the inherited private +#ask_advice_from_freddy+ so we don't need a
    # full freddy/advice fixture -- this spec is about the wrap step only.
    allow_any_instance_of(described_class).to receive(:ask_advice_from_freddy).and_return(freddy_payload)
  end

  describe '#call' do
    it 'wraps the base result through Gchat::ResponseWrapper for GChat callers' do
      expect(ServiceBot::ExperienceHandler::Gchat::ResponseWrapper)
        .to receive(:wrap).with(freddy_payload).and_call_original

      expect(described_class.new(params: { channel_type: 'GCHAT' }).call).to eq(view: freddy_payload)
    end

    # The controller routes this subclass for GChat-only action ids
    # (+FS_SERVICE_BOT_GCHAT_SHOW_MY_TICKETS+ /
    # +FS_SERVICE_BOT_GCHAT_SHOW_MY_PENDING_APPROVALS+), but the wrap itself
    # is unconditional -- we don't re-check +channel_type+ inside the
    # subclass because routing already guarantees the channel.
    it 'wraps unconditionally (no channel_type re-check) and produces { view: result }' do
      expect(described_class.new(params: {}).call).to eq(view: freddy_payload)
    end

    # Inheritance contract: the base class' +#call+ is invoked via +super+
    # so future changes to advice logic in the base flow through.
    it 'invokes the base AskAdviceFromFreddy#call via super' do
      expect_any_instance_of(ServiceBot::ExperienceHandler::AskAdviceFromFreddy)
        .to receive(:call).and_call_original

      described_class.new(params: { channel_type: 'GCHAT' }).call
    end
  end
end
