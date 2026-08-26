# frozen_string_literal: true

require 'rspec'

RSpec.describe 'WorkspaceService::BaseService' do

  it "raises an error if #transform_params is not implemented" do
    class TestService < WorkspaceService::BaseService; end

    service = TestService.new
    expect { service.transform_params({}, nil) }.to raise_error(NotImplementedError)
  end

  it "raises an error if #entity is not implemented" do
    class TestService < WorkspaceService::BaseService; end

    service = TestService.new
    expect { service.entity }.to raise_error(NotImplementedError)
  end

  it "raises an error if #validator is not implemented" do
    class TestService < WorkspaceService::BaseService; end

    service = TestService.new
    expect { service.validator }.to raise_error(NotImplementedError)
  end

  it "raises an error if #scoper is not implemented" do
    class TestService < WorkspaceService::BaseService; end
    service = TestService.new
    expect { service.scoper }.to raise_error(NotImplementedError)
  end

  it "raises an error if #transform_before_validation is not implemented" do
    class TestService < WorkspaceService::BaseService; end
    service = TestService.new
    expect { service.transform_before_validation({}, nil) }.to raise_error(NotImplementedError)
  end
end
