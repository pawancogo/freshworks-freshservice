# frozen_string_literal: true
require 'spec_helper'

RSpec.describe SkillCore::ApplicationController, type: :controller, v2_controller: true do

  routes { SkillCore::Engine.routes }

  it 'should call engine_url_for' do
    expect(controller).to receive_message_chain(:skill_core_engine, :url_for).with(only_path: false)
    controller.send(:engine_url_for)
  end
end
