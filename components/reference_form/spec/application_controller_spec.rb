# frozen_string_literal: true

RSpec.describe ReferenceForm::ApplicationController, type: :controller, v2_controller: true do

  it 'should call engine_url_for' do
    expect(controller).to receive_message_chain(:reference_form_engine, :url_for).with(only_path: false)
    controller.send(:engine_url_for)
  end
end
