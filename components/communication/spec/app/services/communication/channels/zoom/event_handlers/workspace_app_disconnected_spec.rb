# frozen_string_literal: true

require_relative '../../../../../../spec_helper'

RSpec.describe Communication::Channels::Zoom::EventHandlers::WorkspaceAppDisconnected do
  include Communication::ZoomHelper

  context 'with valid event params' do
    it 'destroys zoom installed app' do
      described_class.new(params: workspace_app_disconnected_event_params, application: installed_application).call
      expect(Integrations::InstalledApplication.find_by(application_id: zoom_application.id)).to be_nil
    end
  end

  context 'with invalid event params' do
    it 'does not destroy zoom installed app' do
      result = described_class.new(params: {}, application: installed_application).call
      expect(Integrations::InstalledApplication.find_by(application_id: zoom_application.id)).to be_present
      expect(result).to be_nil
    end
  end

  context 'without zoom_app' do
    it 'does not destroy zoom installed app' do
      result = described_class.new(params: workspace_app_disconnected_event_params, application: nil).call
      expect(result).to be_nil
    end
  end
end
