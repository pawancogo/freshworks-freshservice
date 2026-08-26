# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Itil::Announcement::Audience do
  describe '#call' do
    context 'when announcement is visible to everyone' do
      it 'calls `everyone` method' do
        announcement = instance_double(Itil::Announcement, everyone: User.all, visible_to: :everyone)
        audience = Itil::Announcement::Audience.new(announcement: announcement)
        expect(audience).to receive(:everyone).and_call_original
        audience.call
      end
    end

    context 'when announcement is visible to agents only' do
      it 'calls `agents_only` method' do
        announcement = instance_double(Itil::Announcement, everyone: User.all, visible_to: :agents_only)
        audience = Itil::Announcement::Audience.new(announcement: announcement)
        expect(audience).to receive(:agents_only).and_call_original
        audience.call
      end
    end

    context 'when announcement is visible to requesters only' do
      it 'calls `requesters_only` method' do
        announcement = instance_double(Itil::Announcement, everyone: User.all, visible_to: :requesters_only)
        audience = Itil::Announcement::Audience.new(announcement: announcement)
        expect(audience).to receive(:requesters_only).and_call_original
        audience.call
      end
    end

    context 'when announcement is visible to grouped visibility' do
      it 'calls `grouped_users` method' do
        announcement = instance_double(Itil::Announcement, everyone: User.all, visible_to: :grouped_visibility)
        audience = Itil::Announcement::Audience.new(announcement: announcement)
        expect(audience).to receive(:grouped_users).and_call_original
        allow(Itil::Announcement::Audience::GroupedUsers).to receive_message_chain(:new, :call)
        audience.call
      end
    end

    context 'when announcement is visible to none' do
      it 'returns `User.none`' do
        announcement = instance_double(Itil::Announcement, everyone: User.all, visible_to: :none)
        audience = Itil::Announcement::Audience.new(announcement: announcement)
        expect(audience.call).to eq(User.none)
      end
    end
    context 'when announcement visibility is invalid' do
      it 'returns nil' do
        announcement = instance_double(Itil::Announcement, everyone: User.all, visible_to: :invalid)
        audience = Itil::Announcement::Audience.new(announcement: announcement)
        expect(audience.call).to eq(nil)
      end
    end
  end
end
