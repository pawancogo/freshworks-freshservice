# frozen_string_literal: true
require 'spec_helper'

RSpec.describe IntelligentAssignment::ApplicationController, type: :controller, v2_controller: true do

  routes { IntelligentAssignment::Engine.routes }

  it 'should call engine_url_for' do
    expect(controller).to receive_message_chain(:intelligent_assignment_engine, :url_for).with(only_path: false)
    controller.send(:engine_url_for)
  end
end
