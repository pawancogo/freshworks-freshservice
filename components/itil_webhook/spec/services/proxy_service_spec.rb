# frozen_string_literal: true
require 'spec_helper'
require_relative '../helpers/webhooks_spec_helper'

RSpec.describe ItilWebhook::ProxyService, type: :helper do
  def proxy_object
    ItilWebhook::ProxyService.new({},
                                  '/test',
                                  'GET',
                                  { message_uuid: Faker::Lorem.characters(number: 10),
                                    client_ip: Faker::Internet.ip_v4_address })
  end

  describe 'ProxyService' do
    it 'should work to get data from platform services' do
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_return({}.to_json)
      proxy_object.perform
    end

    it 'should catch error from platform services' do
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).and_raise(RestClient::Exception)
      begin
        proxy_object.perform
      rescue RestClient::Exception => e
        expect(e).to be_a(RestClient::Exception)
      end
    end
  end
end
