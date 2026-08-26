# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Itam::ApplicationController, type: :controller do
  routes { Itam::Engine.routes }
  it 'should call itam_engine.engine_url_for' do
    expect(controller).to receive_message_chain(:itam_engine, :url_for).with(only_path: false)
    controller.send(:engine_url_for)
  end
end
