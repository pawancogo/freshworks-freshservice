# frozen_string_literal: true
require 'spec_helper'

RSpec.describe DynamicUi::ApplicationController, type: :controller, v2_controller: true do

  routes { DynamicUi::Engine.routes }

  it 'should call engine_url_for' do
    expect(controller).to receive_message_chain(:dynamic_ui_engine, :url_for).with(only_path: false)
    controller.send(:engine_url_for)
  end
end
