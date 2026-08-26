# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::Version::TryItOut::CookieService do
  include PortalVersionsHelpers

  describe '#set_cookie' do

    context 'when user is in try_it_out mode' do
      it 'sets try_it_out cookie as true' do
        stub_try_it_out_rspec
        response = Portal::Version::TryItOut::CookieService.new(cookies: {}, portal: @account.main_portal).set_cookie
        expect(response[:value]).to eq(true)
      end
    end

    context 'when user is not in try_it_out' do
      it 'does not set try_it_out cookie' do
        expect(Portal::Version::TryItOut::CookieService.new(cookies: {}, portal: @account.main_portal).set_cookie).to eq(nil)
      end
    end
  end

  describe '#clear_cookie' do
    context 'when user publish the portal in try_it_out mode' do
      it 'clear try_it_out cookie' do
        expect(Portal::Version::TryItOut::CookieService.new(cookies: {try_it_out: true}, portal: @account.main_portal).clear_cookie). to eq(nil)
      end
    end
  end

  describe '#cookie_present?' do
    context 'when user is in try_it_out mode' do
      it 'returns true' do
        stub_try_it_out_rspec
        expect(Portal::Version::TryItOut::CookieService.new(cookies: {try_it_out: true}.with_indifferent_access, portal: @account.main_portal).cookie_present?). to eq(true)
      end
    end

    context 'when user is not in try_it_out mode' do
      it 'returns false' do
        expect(Portal::Version::TryItOut::CookieService.new(cookies: {}, portal: @account.main_portal).cookie_present?). to eq(false)
      end
    end
  end
end
