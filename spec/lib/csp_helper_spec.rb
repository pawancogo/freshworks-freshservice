# frozen_string_literal: true
require 'spec_helper'

RSpec.describe CspHelper do
  include CspHelper

  it 'should check if script-src directive contains Ember & React asset host urls in the csp policies' do
    ember_urls = $ember_asset_host_url_https.join(' ')
    react_urls = $react_asset_host_url_https.join(' ')
    vue_urls = $vue_asset_host_url_https.join(' ')
    expect(csp_policies).to match(/script-src[^;]*#{Regexp.escape(ember_urls)}[^;]*;/)
    expect(csp_policies).to match(/script-src[^;]*#{Regexp.escape(react_urls)}[^;]*;/)
    expect(csp_policies).to match(/script-src[^;]*#{Regexp.escape(vue_urls)}[^;]*;/)
  end

  it 'should check if script-src directive contains Ember & React asset host urls in the csp policies with Rails ENV as production' do
    reset_policies
    allow(Rails).to receive(:env).and_return("production".inquiry)
    ember_urls = $ember_asset_host_url_https.join(' ')
    react_urls = $react_asset_host_url_https.join(' ')
    vue_urls = $vue_asset_host_url_https.join(' ')
    expect(csp_policies).to match(/script-src[^;]*#{Regexp.escape(ember_urls)}[^;]*;/)
    expect(csp_policies).to match(/script-src[^;]*#{Regexp.escape(react_urls)}[^;]*;/)
    expect(csp_policies).to match(/script-src[^;]*#{Regexp.escape(vue_urls)}[^;]*;/)
    allow(Rails).to receive(:env).and_call_original
  end

  it 'should check if connect-src directive contains Ember & React asset host urls in the csp policies with Rails ENV as production' do
    reset_policies
    allow(Rails).to receive(:env).and_return("production".inquiry)
    ember_urls = $ember_asset_host_url_https.join(' ')
    react_urls = $react_asset_host_url_https.join(' ')
    vue_urls = $vue_asset_host_url_https.join(' ')
    expect(csp_policies).to include("connect-src"), "CSP should have connect-src directive"
    expect(csp_policies).to match(/connect-src[^;]*#{Regexp.escape(ember_urls)}[^;]*;/)
    expect(csp_policies).to include("connect-src"), "CSP should have connect-src directive"
    expect(csp_policies).to match(/connect-src[^;]*#{Regexp.escape(react_urls)}[^;]*;/)
    expect(csp_policies).to include("connect-src"), "CSP should have connect-src directive"
    expect(csp_policies).to match(/connect-src[^;]*#{Regexp.escape(vue_urls)}[^;]*;/)
    allow(Rails).to receive(:env).and_call_original
  end

  it 'should check if connect-src directive contains Ember & React asset host urls and localhost url in the csp policies with Rails ENV as development' do
    reset_policies
    allow(Rails).to receive(:env).and_return("development".inquiry)
    ember_urls = $ember_asset_host_url_https.join(' ')
    react_urls = $react_asset_host_url_https.join(' ')
    vue_urls = $vue_asset_host_url_https.join(' ')
    localhost_url = 'http://localhost.freshservice-dev.com:4000/api'
    expect(csp_policies).to match(/connect-src[^;]*#{Regexp.escape(ember_urls)}[^;]*;/)
    expect(csp_policies).to match(/connect-src[^;]*#{Regexp.escape(react_urls)}[^;]*;/)
    expect(csp_policies).to match(/connect-src[^;]*#{Regexp.escape(vue_urls)}[^;]*;/)
    expect(csp_policies).to match(/connect-src[^;]*#{Regexp.escape(localhost_url)}[^;]*;/)
    allow(Rails).to receive(:env).and_call_original
  end

  describe 'Userpilot tracking methods' do
    describe '#userpilot_tracking_enabled?' do
      it 'should return true for staging environment' do
        allow(Rails).to receive(:env).and_return("staging".inquiry)
        expect(userpilot_tracking_enabled?).to be true
      end

      it 'should return false for production environment' do
        allow(Rails).to receive(:env).and_return("production".inquiry)
        expect(userpilot_tracking_enabled?).to be false
      end

      it 'should return false for development environment' do
        allow(Rails).to receive(:env).and_return("development".inquiry)
        expect(userpilot_tracking_enabled?).to be false
      end

      it 'should return true if the redis flag is enabled for production environment' do
        BaseRedis.set_key(Redis::RedisKeys::USER_PILOT_ANALYTICS_ENABLED, true)
        allow(Rails).to receive(:env).and_return("production".inquiry)
        expect(userpilot_tracking_enabled?).to be true
      ensure
        BaseRedis.remove_key(Redis::RedisKeys::USER_PILOT_ANALYTICS_ENABLED)
      end

      it 'should return false if the redis flag is not present for production environment' do
        BaseRedis.remove_key(Redis::RedisKeys::USER_PILOT_ANALYTICS_ENABLED)
        allow(Rails).to receive(:env).and_return("production".inquiry)
        expect(userpilot_tracking_enabled?).to be false
      end
    end

    describe '#staging_userpilot_connect_src_urls' do
      it 'should return userpilot connect URLs when userpilot tracking is enabled' do
        allow(Rails).to receive(:env).and_return("staging".inquiry)
        expected_urls = [
          'https://uploads.userpilot.io',
          'https://api.userpilot.io',
          'wss://api.userpilot.io',
          'https://find.userpilot.io',
          'https://find-x.userpilot.io',
          'https://find-y.userpilot.io',
          'https://find-z.userpilot.io',
          'https://find-w.userpilot.io',
          'wss://analytex.userpilot.io',
          'wss://analytex-us.userpilot.io',
          'wss://analytex-eu.userpilot.io',
          'wss://analytex-in.userpilot.io',
          'https://analytex.userpilot.io',
          'https://analytex-us.userpilot.io',
          'https://analytex-eu.userpilot.io',
          'https://analytex-in.userpilot.io',
          'https://reporting.userpilot.io',
          'wss://reporting.userpilot.io',
          'https://playground.userpilot.io'
        ].join(' ')
        expect(staging_userpilot_connect_src_urls).to eq(expected_urls)
      end

      it 'should return empty string when userpilot tracking is disabled' do
        allow(Rails).to receive(:env).and_return("development".inquiry)
        expect(staging_userpilot_connect_src_urls).to eq('')
      end
    end

    describe '#staging_userpilot_font_src_urls' do
      it 'should return userpilot font URLs when userpilot tracking is enabled' do
        allow(Rails).to receive(:env).and_return("staging".inquiry)
        expected_urls = [
          'https://fonts.googleapis.com',
          'https://fonts.gstatic.com',
          'https://fonts.userpilot.io'
        ].join(' ')
        expect(staging_userpilot_font_src_urls).to eq(expected_urls)
      end

      it 'should return empty string when userpilot tracking is disabled' do
        allow(Rails).to receive(:env).and_return("development".inquiry)
        expect(staging_userpilot_font_src_urls).to eq('')
      end
    end

    describe '#staging_userpilot_media_src_urls' do
      it 'should return userpilot media URL when userpilot tracking is enabled' do
        allow(Rails).to receive(:env).and_return("staging".inquiry)
        expect(staging_userpilot_media_src_urls).to eq('https://js.userpilot.io')
      end

      it 'should return empty string when userpilot tracking is disabled' do
        allow(Rails).to receive(:env).and_return("development".inquiry)
        expect(staging_userpilot_media_src_urls).to eq('')
      end
    end

    describe '#staging_userpilot_img_src_urls' do
      it 'should return userpilot image URLs when userpilot tracking is enabled' do
        allow(Rails).to receive(:env).and_return("staging".inquiry)
        expected_urls = [
          'https://media.userpilot.io',
          'https://uploads.userpilot.io',
          'https://gifs.userpilot.io',
          'https://videos.userpilot.io'
        ].join(' ')
        expect(staging_userpilot_img_src_urls).to eq(expected_urls)
      end

      it 'should return empty string when userpilot tracking is disabled' do
        allow(Rails).to receive(:env).and_return("development".inquiry)
        expect(staging_userpilot_img_src_urls).to eq('')
      end
    end

    describe '#staging_userpilot_script_src_urls' do
      it 'should return userpilot script URLs when userpilot tracking is enabled' do
        allow(Rails).to receive(:env).and_return("staging".inquiry)
        expected_urls = [
          'https://userpilotsdk.freshservice.com',
          'https://js.userpilot.io',
          'https://deploy.userpilot.io'
        ].join(' ')
        expect(staging_userpilot_script_src_urls).to eq(expected_urls)
      end

      it 'should return empty string when userpilot tracking is disabled' do
        allow(Rails).to receive(:env).and_return("development".inquiry)
        expect(staging_userpilot_script_src_urls).to eq('')
      end
    end

    describe 'CSP policy integration with Userpilot URLs' do
      it 'should include userpilot URLs in connect-src directive when in staging environment' do
        reset_policies
        allow(Rails).to receive(:env).and_return("staging".inquiry)
        userpilot_connect_urls = staging_userpilot_connect_src_urls
        expect(csp_policies).to match(/connect-src[^;]*#{Regexp.escape(userpilot_connect_urls)}[^;]*;/)
        allow(Rails).to receive(:env).and_call_original
      end

      it 'should include userpilot URLs in font-src directive when in staging environment' do
        reset_policies
        allow(Rails).to receive(:env).and_return("staging".inquiry)
        userpilot_font_urls = staging_userpilot_font_src_urls
        expect(csp_policies).to match(/font-src[^;]*#{Regexp.escape(userpilot_font_urls)}[^;]*;/)
        allow(Rails).to receive(:env).and_call_original
      end

      it 'should include userpilot URLs in media-src directive when in staging environment' do
        reset_policies
        allow(Rails).to receive(:env).and_return("staging".inquiry)
        userpilot_media_urls = staging_userpilot_media_src_urls
        expect(csp_policies).to match(/media-src[^;]*#{Regexp.escape(userpilot_media_urls)}[^;]*;/)
        allow(Rails).to receive(:env).and_call_original
      end

      it 'should include userpilot URLs in img-src directive when in staging environment' do
        reset_policies
        allow(Rails).to receive(:env).and_return("staging".inquiry)
        userpilot_img_urls = staging_userpilot_img_src_urls
        expect(csp_policies).to match(/img-src[^;]*#{Regexp.escape(userpilot_img_urls)}[^;]*;/)
        allow(Rails).to receive(:env).and_call_original
      end

      it 'should include userpilot URLs in script-src directive when in staging environment' do
        reset_policies
        allow(Rails).to receive(:env).and_return("staging".inquiry)
        userpilot_script_urls = staging_userpilot_script_src_urls
        expect(csp_policies).to match(/script-src[^;]*#{Regexp.escape(userpilot_script_urls)}[^;]*;/)
        allow(Rails).to receive(:env).and_call_original
      end

      it 'should include userpilot URLs in CSP policies for production environment only if redis key is enabled' do
        reset_policies
        BaseRedis.set_key(Redis::RedisKeys::USER_PILOT_ANALYTICS_ENABLED, true)
        allow(Rails).to receive(:env).and_return("production".inquiry)
        expect(csp_policies).to include('userpilot.io')
        allow(Rails).to receive(:env).and_call_original
      ensure
        BaseRedis.remove_key(Redis::RedisKeys::USER_PILOT_ANALYTICS_ENABLED)
      end

      it 'should not include userpilot URLs in CSP policies for production environment without redis flag' do
        reset_policies
        BaseRedis.remove_key(Redis::RedisKeys::USER_PILOT_ANALYTICS_ENABLED)
        allow(Rails).to receive(:env).and_return("production".inquiry)
        expect(csp_policies).not_to include('userpilot.io')
        allow(Rails).to receive(:env).and_call_original
      end

      it 'should not include userpilot URLs in CSP policies for development environment' do
        reset_policies
        allow(Rails).to receive(:env).and_return("development".inquiry)
        expect(csp_policies).not_to include('userpilot.io')
        allow(Rails).to receive(:env).and_call_original
      end
    end
  end

  describe 'TinyMCE Cloud CSP URLs' do
    def stub_account(emb_modern_text_editor)
      account = double(
        'Account',
        emb_modern_text_editor?: emb_modern_text_editor,
        organisation_domain: 'example.freshservice.com'
      )
      allow(self).to receive(:current_account).and_return(account)
    end

    def stub_hosting_mode(value)
      tinymce_key = Itil::RedisKeys::TINYMCE_EDITOR_HOSTING_MODE
      # Stub only the hosting-mode key. Do not use `receive(:get_key).with(tinymce_key)` alone —
      # `csp_policies` also calls `get_key` for Userpilot and other keys.
      allow(BaseRedis).to receive(:get_key).and_wrap_original do |method, key|
        (key == tinymce_key) ? value : method.call(key)
      end
    end

    describe '#tinymce_cloud_csp_urls' do
      context 'when temp feature is enabled AND hosting mode is "cloud"' do
        before do
          stub_account(true)
          stub_hosting_mode('cloud')
        end

        it 'returns the Tiny Cloud CDN host' do
          expect(tinymce_cloud_csp_urls).to eq('https://cdn.tiny.cloud')
        end
      end

      context 'when temp feature is enabled but hosting mode is "self-hosted"' do
        before do
          stub_account(true)
          stub_hosting_mode('self-hosted')
        end

        it 'returns an empty string' do
          expect(tinymce_cloud_csp_urls).to eq('')
        end
      end

      context 'when temp feature is enabled but hosting mode Redis key is missing' do
        before do
          stub_account(true)
          stub_hosting_mode(nil)
        end

        it 'returns an empty string' do
          expect(tinymce_cloud_csp_urls).to eq('')
        end
      end

      context 'when temp feature is disabled even though hosting mode is "cloud"' do
        before do
          stub_account(false)
          stub_hosting_mode('cloud')
        end

        it 'returns an empty string' do
          expect(tinymce_cloud_csp_urls).to eq('')
        end
      end

      context 'when current_account is nil' do
        before do
          allow(self).to receive(:current_account).and_return(nil)
          stub_hosting_mode('cloud')
        end

        it 'returns an empty string' do
          expect(tinymce_cloud_csp_urls).to eq('')
        end
      end
    end

    describe 'CSP policy integration' do
      context 'when temp feature is enabled AND hosting mode is "cloud"' do
        before do
          reset_policies
          stub_account(true)
          stub_hosting_mode('cloud')
        end

        it 'includes cdn.tiny.cloud in the script-src directive' do
          expect(csp_policies).to match(%r{script-src[^;]*https://cdn\.tiny\.cloud[^;]*;})
        end

        it 'includes cdn.tiny.cloud in the connect-src directive' do
          expect(csp_policies).to match(%r{connect-src[^;]*https://cdn\.tiny\.cloud[^;]*;})
        end
      end

      context 'when hosting mode is "self-hosted"' do
        before do
          reset_policies
          stub_account(true)
          stub_hosting_mode('self-hosted')
        end

        it 'does not include cdn.tiny.cloud in the CSP policy' do
          expect(csp_policies).not_to include('cdn.tiny.cloud')
        end
      end

      context 'when temp feature is disabled' do
        before do
          reset_policies
          stub_account(false)
          stub_hosting_mode('cloud')
        end

        it 'does not include cdn.tiny.cloud in the CSP policy' do
          expect(csp_policies).not_to include('cdn.tiny.cloud')
        end
      end
    end
  end

end
