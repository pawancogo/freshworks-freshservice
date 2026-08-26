# frozen_string_literal: true
require 'spec_helper'

RSpec.describe TimeOff::ApplicationController, type: :controller do
  routes { TimeOff::Engine.routes }

  it 'should call engine_url_for' do
    expect(controller).to receive_message_chain(:time_off_engine, :url_for).with(only_path: false)
    controller.send(:engine_url_for)
  end
end
