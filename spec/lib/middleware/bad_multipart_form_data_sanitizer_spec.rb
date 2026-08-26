# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Middleware::BadMultipartFormDataSanitizer do

  def env_for(url, opts = {})
    Rack::MockRequest.env_for(url, opts)
  end

  it 'should process request with invalid boundary in content type' do
    test_app = lambda { |_env| [404, {'HTTP_HOST' => 'localhost'}, ['OK']] }
    bad_multipart = Middleware::BadMultipartFormDataSanitizer.new(test_app)
    allow(Rack::Multipart).to receive(:parse_multipart).and_raise(EOFError)
    status, _headers, _response = bad_multipart.call env_for('http://localhost.freshservice.com', {'HTTP_HOST' => 'admin.freshdesk.com', 'method' => 'POST', 'params' => { 'user' => 'A profile' }, 'CONTENT_TYPE' => 'multipart/form-data; boundary=---------------------------6230707608200005481346647437'})
    status.should eql 404
  end

  it 'should process request' do
    test_app = lambda { |_env| [404, {'HTTP_HOST' => 'localhost'}, ['OK']] }
    bad_multipart = Middleware::BadMultipartFormDataSanitizer.new(test_app)
    status, _headers, _response = bad_multipart.call env_for('http://localhost.freshservice.com', {'HTTP_HOST' => 'admin.freshdesk.com', 'method' => 'POST', 'params' => { 'user' => 'A profile' }})
    status.should eql 404
  end

  it 'should not raise when content type is not passed' do
    test_app = lambda { |_env| [404, {'HTTP_HOST' => 'localhost'}, ['OK']] }
    bad_multipart = Middleware::BadMultipartFormDataSanitizer.new(test_app)
    status, _headers, _response = bad_multipart.call env_for('http://localhost.freshservice.com', {'HTTP_HOST' => 'admin.freshdesk.com', 'method' => 'POST', 'params' => { 'user' => 'A profile' }})
    status.should eql 404
  end
end
