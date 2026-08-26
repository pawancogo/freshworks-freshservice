# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Helpdesk::Utils::LocaleMethods do
  let(:mod_host) { Class.new { include Helpdesk::Utils::LocaleMethods }.new }

  describe 'instance #set_locale' do
    let(:user) { double('User', language: :fr) }

    before do
      allow(User).to receive(:current).and_return(user)
      allow(Portal).to receive(:current).and_return(nil)
      allow(Account).to receive(:current).and_return(double('Account', language: :de))
      allow(I18n).to receive(:default_locale).and_return(:en)
    end

    it 'sets I18n.locale from User.current like the module class method' do
      expect(I18n).to receive(:locale=).with(:fr)
      mod_host.set_locale
    end
  end

  describe '#set_user_locale' do
    before do
      allow(Portal).to receive(:current).and_return(nil)
      allow(Account).to receive(:current).and_return(double('Account', language: 'en'))
      allow(I18n).to receive(:default_locale).and_return(:en)
    end

    it 'prefers the passed user language over portal and account' do
      user = double('User', language: 'it')
      mod_host.set_user_locale(user)
      expect(I18n.locale).to eq(:it)
    end

    it 'falls back when user language is nil' do
      user = double('User', language: nil)
      mod_host.set_user_locale(user)
      expect(I18n.locale).to eq(:en)
    end
  end

  describe '.set_locale' do
    let(:user) { double('User', language: :fr) }
    let(:portal) { double('Portal', language: :es) }
    let(:account) { double('Account', language: :de) }

    before do
      allow(User).to receive(:current).and_return(user)
      allow(Portal).to receive(:current).and_return(portal)
      allow(Account).to receive(:current).and_return(account)
      allow(I18n).to receive(:default_locale).and_return(:en)
    end

    context 'when current user is present' do
      it 'sets the I18n.locale to user language' do
        expect(I18n).to receive(:locale=).with(:fr)
        described_class.set_locale
      end
    end

    context 'when User is nil' do
      before do
        allow(User).to receive(:current).and_return(nil)
      end

      context 'when current portal is present' do
        it 'sets the locale to portal language' do
          expect(I18n).to receive(:locale=).with(:es)
          described_class.set_locale
        end
      end

      context 'when current portal is nil' do
        before do
          allow(Portal).to receive(:current).and_return(nil)
        end

        context 'and Account.current is present' do
          it 'sets the I18n.locale to account language' do
            expect(I18n).to receive(:locale=).with(:de)
            described_class.set_locale
          end
        end

        context 'and current account is nil' do
          before do
            allow(Account).to receive(:current).and_return(nil)
          end

          it 'sets the locale to default locale' do
            expect(I18n).to receive(:locale=).with(:en)
            described_class.set_locale
          end
        end
      end
    end
  end

  describe '#api_set_locale' do
    let(:request) { instance_double(ActionDispatch::Request, headers: request_headers) }
    let(:request_headers) { {} }
    let(:host) do
      Class.new do
        include Helpdesk::Utils::LocaleMethods
        attr_accessor :request
      end.new.tap { |h| h.request = request }
    end

    before do
      RequestStore.clear!
      I18n.locale = :de
      allow(I18n).to receive(:default_locale).and_return(:en)
    end

    after do
      RequestStore.clear!
      I18n.locale = I18n.default_locale
    end

    context 'when private API without Accept-Language' do
      before { Current.private_api = true }
      after { Current.private_api = false }

      it 'resets I18n.locale to default (integration API default language)' do
        host.api_set_locale
        expect(I18n.locale).to eq(:en)
      end
    end

    context 'when channel API without Accept-Language' do
      before { RequestStore.store[:channel_api] = true }

      it 'resets I18n.locale to default' do
        host.api_set_locale
        expect(I18n.locale).to eq(:en)
      end
    end

    context 'when neither private nor channel API' do
      before do
        Current.private_api = false
      end

      it 'still resets to default when Accept-Language did not apply (call set_locale separately for portal/user language)' do
        host.api_set_locale
        expect(I18n.locale).to eq(:en)
      end
    end

    context 'when private API and Accept-Language was applied (api_translate)' do
      before do
        Current.private_api = true
        Current.api_translate!
      end

      after do
        Current.private_api = false
        RequestStore.store.delete(:api_translate)
      end

      it 'does not force default locale' do
        I18n.locale = :fr
        host.api_set_locale
        expect(I18n.locale).to eq(:fr)
      end
    end

    context 'when private API with Accept-Language matching Language.by_code' do
      let(:request_headers) { { 'Accept-Language' => 'fr;q=1, en;q=0.5' } }

      before { Current.private_api = true }
      after { Current.private_api = false }

      it 'sets locale from the first recognized code and flags api_translate' do
        host.api_set_locale
        expect(I18n.locale.to_s).to eq('fr')
        expect(Current.api_translate?).to be true
      end
    end

    context 'when private API with Accept-Language using RAILS_ISO_LOCALE_MAPPINGS fallback' do
      let(:request_headers) { { 'Accept-Language' => 'ja' } }

      before { Current.private_api = true }
      after { Current.private_api = false }

      it 'resolves via mapping when Language.by_code has no exact ja entry' do
        allow(Language).to receive(:by_code).with('ja').and_return(nil)
        host.api_set_locale
        expect(I18n.locale.to_s).to eq('ja-JP')
        expect(Current.api_translate?).to be true
      end
    end

    context 'when private API with Accept-Language that does not resolve' do
      let(:request_headers) { { 'Accept-Language' => 'zz-ZZ' } }

      before { Current.private_api = true }
      after { Current.private_api = false }

      it 'still resets to default locale when no lang_code matches' do
        host.api_set_locale
        expect(I18n.locale).to eq(:en)
        expect(Current.api_translate?).to be_falsey
      end
    end

    context 'when not private/channel API but Accept-Language header is present' do
      let(:request_headers) { { 'Accept-Language' => 'fr' } }

      before { Current.private_api = false }

      it 'does not read Accept-Language and resets to default (portal must call set_locale for user language)' do
        host.api_set_locale
        expect(I18n.locale).to eq(:en)
        expect(Current.api_translate?).to be_falsey
      end
    end
  end
end
