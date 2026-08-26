# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DataVersion::ControllerCaching do
  # Use a dummy controller class instead of ApplicationController to avoid
  # polluting the real ApplicationController and breaking other specs in the same process
  def build_test_controller
    Class.new(ApplicationController) do
      include DataVersion::ControllerCaching
    end
  end

  it 'expects controller to raise error for non hash action_entity_map' do
    expect { build_test_controller.cached_response(action_entity_map: []) }.to raise_error(ArgumentError, 'Invalid action_entity_map')
  end

  it 'expects controller to raise error for empty action_entity_map' do
    expect { build_test_controller.cached_response(action_entity_map: {}) }.to raise_error(ArgumentError, 'Invalid action_entity_map')
  end

  it 'expects controller to store etag config in class variables' do
    controller_class = build_test_controller
    action_entity_map = { action_1: Faker::Lorem.word, action_2: Faker::Lorem.word }
    controller_class.cached_response(action_entity_map: action_entity_map)

    expect(controller_class.cached_entity_map).to eq(action_entity_map)
  end

  it 'expects to register a callback of kind around' do
    controller_class = build_test_controller
    controller_class.cached_response(action_entity_map: { index: Faker::Lorem.word })
    result = controller_class._process_action_callbacks.any? do |f|
      f.filter.eql?(:respond_from_cache) && f.kind.eql?(:around)
    end
    expect(result).to be_truthy
  end
end
