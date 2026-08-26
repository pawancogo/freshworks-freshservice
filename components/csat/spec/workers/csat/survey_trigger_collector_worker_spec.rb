# frozen_string_literal: true
require 'spec_helper'

module Csat
  RSpec.describe SurveyTriggerCollectorWorker, type: :worker do
    include ApiV2Helper
    let(:worker) { described_class.new }
    let(:args) do
      {
        workspace_id: Workspace.primary_workspace.display_id,
        account_id: Account.current.id,
      }
    end

    let(:schedule) do
      {
        'start_date' => Faker::Time.forward(days: 5).iso8601,
        'end_date' => Faker::Time.forward(days: 20).iso8601,
        'schedule_time' => '20:10',
        'frequency' => 'weeks',
        'interval' => '2',
        'day_list' => %w(MONDAY WEDNESDAY),
        'ends_after' => 10
      }
    end

    before(:each) do
      @agent.make_current
    end

    it 'should verify collector config update with global triggers' do
      allow(worker).to receive(:process_channel).and_call_original
      scheduled_trigger = FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule }, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, channels: [{ 'id' => Faker::Lorem.word, 'type' => Constants::EMAIL_CHANNEL } ])
      allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: {}))
      channel_hash = scheduled_trigger.channels.detect { |channel| channel['type'].eql?(Constants::EMAIL_CHANNEL) }
      expect(worker).to receive(:process_channel).with(channel_hash, Constants::UPDATE)
      args[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      worker.perform(args)
    ensure
      scheduled_trigger.destroy
    end

    it 'should verify collector config update with priamry workspace triggers' do
      allow(worker).to receive(:process_channel).and_call_original
      scheduled_trigger = FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule }, channels: [{ 'id' => Faker::Lorem.word, 'type' => Constants::EMAIL_CHANNEL } ])
      allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: {}))
      channel_hash = scheduled_trigger.channels.detect { |channel| channel['type'].eql?(Constants::EMAIL_CHANNEL) }
      expect(worker).to receive(:process_channel).with(channel_hash, Constants::UPDATE)
      worker.perform(args)
      expect(worker.request_params['survey_id']).to eq(scheduled_trigger.survey_id)
      expect(worker.request_params['channel_params']).to eq(scheduled_trigger.trigger_channel_params.merge('channel_info' => {}))
    ensure
      scheduled_trigger.destroy
    end

    it 'should verify collector config update with priamry workspace triggers with email embed channel' do
      scheduled_trigger = FactoryBot.create(:csat_scheduled_trigger, config: { 'schedule' => schedule }, channels: [{ 'id' => Faker::Lorem.word, 'type' => Constants::EMAIL_EMBED_CHANNEL } ])
      allow_any_instance_of(Proxy).to receive(:call).and_return(fd_response_builder(status: 200, body: {}))
      expect(worker).not_to receive(:process_channel)
      worker.perform(args)
    ensure
      scheduled_trigger.destroy
    end

    it 'should verify current user is set' do
      expect(worker.send(:current_user)).to eq(User.current)
    end
  end
end
