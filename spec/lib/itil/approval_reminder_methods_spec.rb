# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::ApprovalReminderMethods, type: :unit do
  let(:host_class) { Class.new { include Itil::ApprovalReminderMethods } }
  let(:subject_instance) { host_class.new }

  describe '#journey_request_approval?' do
    it 'returns true when mod class name demodulizes to journeyrequestactivity' do
      mod = double('JourneyRequestActivity', class: double(name: 'JourneyRequestActivity'))
      expect(subject_instance.journey_request_approval?(mod)).to be true
    end

    it 'returns true when mod is namespaced and demodulizes to journeyrequestactivity' do
      mod = double('JRA', class: double(name: 'Itil::JourneyRequestActivity'))
      expect(subject_instance.journey_request_approval?(mod)).to be true
    end

    it 'returns false when mod class name demodulizes to something other than journeyrequestactivity' do
      mod = double('Ticket', class: double(name: 'Helpdesk::Ticket'))
      expect(subject_instance.journey_request_approval?(mod)).to be false
    end

    it 'returns false when mod is a Change' do
      mod = double('Change', class: double(name: 'Itil::Change'))
      expect(subject_instance.journey_request_approval?(mod)).to be false
    end
  end
end
