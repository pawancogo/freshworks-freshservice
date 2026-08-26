# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::ReplyAiOptionsBlueprintHelper, type: :helper do
  let(:test_class) { Class.new { extend Ticket::ReplyAiOptionsBlueprintHelper } }
  let(:ticket) { double('ticket') }

  describe '.follow_up?' do
    it 'returns false when agent has not responded' do
      allow(ticket).to receive(:agent_responded_at).and_return(nil)
      expect(test_class.follow_up?(ticket)).to be false
    end

    it 'returns true when agent responded but requester has not' do
      allow(ticket).to receive(:agent_responded_at).and_return(2.hours.ago)
      allow(ticket).to receive(:requester_responded_at).and_return(nil)
      expect(test_class.follow_up?(ticket)).to be true
    end

    it 'returns true when requester responded before agent' do
      allow(ticket).to receive(:agent_responded_at).and_return(2.hours.ago)
      allow(ticket).to receive(:requester_responded_at).and_return(3.hours.ago)
      expect(test_class.follow_up?(ticket)).to be true
    end

    it 'returns false when requester responded after agent' do
      allow(ticket).to receive(:agent_responded_at).and_return(2.hours.ago)
      allow(ticket).to receive(:requester_responded_at).and_return(1.hour.ago)
      expect(test_class.follow_up?(ticket)).to be false
    end
  end

  describe '.first_response?' do
    it 'returns true when ticket has no email conversations' do
      notes_double = double('notes')
      visible_double = double('visible')
      allow(ticket).to receive(:notes).and_return(notes_double)
      allow(notes_double).to receive(:visible).and_return(visible_double)
      allow(visible_double).to receive(:include_source).with('email').and_return([])
      expect(test_class.first_response?(ticket)).to be true
    end

    it 'returns false when ticket has existing email conversations' do
      notes_double = double('notes')
      visible_double = double('visible')
      email_note = double('email_note')
      allow(ticket).to receive(:notes).and_return(notes_double)
      allow(notes_double).to receive(:visible).and_return(visible_double)
      allow(visible_double).to receive(:include_source).with('email').and_return([email_note])
      expect(test_class.first_response?(ticket)).to be false
    end
  end

  describe '.response_suggested?' do
    it 'returns true when AI response suggestion is generated' do
      allow(ticket).to receive(:response_suggestion_info).and_return({ generated: true })
      expect(test_class.response_suggested?(ticket)).to be true
    end

    it 'returns false when generated is false' do
      allow(ticket).to receive(:response_suggestion_info).and_return({ generated: false })
      expect(test_class.response_suggested?(ticket)).to be false
    end

    it 'returns nil when generated is nil' do
      allow(ticket).to receive(:response_suggestion_info).and_return({ generated: nil })
      expect(test_class.response_suggested?(ticket)).to be_nil
    end

    it 'returns nil when response_suggestion_info is empty' do
      allow(ticket).to receive(:response_suggestion_info).and_return({})
      expect(test_class.response_suggested?(ticket)).to be_nil
    end
  end
end
