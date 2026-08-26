# frozen_string_literal: true
require 'spec_helper'

RSpec.describe GlobalWorkspaceConcern do
  it 'raises NotImplementedError if call is not implemented in the child class' do
    class DummyService < ApiValidation
      include GlobalWorkspaceConcern
    end

    dummy_service = DummyService.new({})

    expect { dummy_service.send(:global_workspace_check) }.to raise_error(NotImplementedError)
  end
end
