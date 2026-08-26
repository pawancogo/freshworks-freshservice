# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Itil::Announcement::SlackWorker do
  describe '#perform' do
    it 'calls SlackHandler' do
      args = { announcement_id: 1 }
      expect(Itil::Announcement::SlackHandler).to receive(:new).with(params: args).and_return(double('SlackHandler', call: nil))
      Itil::Announcement::SlackWorker.new.perform(args)
    end
  end
end
