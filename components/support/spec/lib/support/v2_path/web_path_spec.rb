# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::V2Path::WebPath do
  include PortalVersionsHelpers
  describe '#matches?' do
    context 'when legacy equals true' do
      it 'returns false' do
        request = ActionDispatch::TestRequest.create
        request.params[:legacy] = 'true'
        webpath = Support::V2Path::WebPath.new
        expect(webpath.matches?(request)).to be false
      end
    end
    context 'when non legacy request' do

      context 'when request format is */*' do
        context 'when support_v2 enabled' do
          it 'sends true for routing request to v2 path' do
            @account.make_current
            @account.enable_support_v2
            request = ActionDispatch::TestRequest.create
            request.params[:legacy] = 'false'
            request.headers['Accept'] = '*/*'
            request.host = @account.full_domain
            webpath = Support::V2Path::WebPath.new
            expect(webpath.matches?(request)).to be true
            @account.disable_support_v2
          end
        end
      end

      context 'when request format html and try_it_out enabled' do
        it 'returns true' do
          @account.make_current
          request = ActionDispatch::TestRequest.create
          request.params[:legacy] = 'false'
          request.host = @account.full_domain
          request.cookies["try_it_out"] = true
          webpath = Support::V2Path::WebPath.new
          expect(webpath.matches?(request)).to be true
        end
      end
      context 'when request format html and freshdesk integrated' do
        it 'returns true' do
          @account.make_current
          request = ActionDispatch::TestRequest.create
          request.params[:legacy] = 'false'
          request.host = @account.full_domain
          request.query_parameters[:Authorization] = true
          request.query_parameters[:page_type] = "freshdesk"
          webpath = Support::V2Path::WebPath.new
          expect(webpath.matches?(request)).to be true
        end
      end
      context 'when request format html and domain mapping not found' do
        it 'returns false' do
          request = ActionDispatch::TestRequest.create
          request.params[:legacy] = 'false'
          webpath = Support::V2Path::WebPath.new
          expect(webpath.matches?(request)).to be false
        end
      end
    end
  end
end
