require 'sinatra/base'
class FakeFreshid < Sinatra::Base
  post '/api/v1/account/:domain/user' do
    data = JSON.parse(json_response 200, "user.json")
    data['uuid'] = SecureRandom.urlsafe_base64(32)
    content_type :json
    status 200
    data.to_json
  end

  post '/oauth/token' do
    data = JSON.parse(json_response 200, 'token.json')
    content_type :json
    status 200
    data.to_json
  end

  private

  def json_response(response_code, file_name)
    content_type :json
    status response_code
    File.open(File.dirname(__FILE__) + '/../fixtures/files/freshid/' + file_name, 'rb').read
  end
end


