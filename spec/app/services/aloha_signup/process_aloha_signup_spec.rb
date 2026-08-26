# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AlohaSignup::ProcessAlohaSignup, type: :service do
  let(:request) do
    double(
      'Request',
      remote_ip: '10.0.0.1',
      env: { 'HTTP_X_FORWARDED_FOR' => '10.0.0.2', 'SERVER_ADDR' => '10.0.0.3' },
      host_with_port: 'example.com:443'
    )
  end
  let(:default_locale) { 'en' }
  let(:base_user) do
    {
      email: 'admin@company.com',
      first_name: 'Ada',
      middle_name: 'M',
      last_name: 'Lovelace',
      mobile: '+10000000000',
      id: 99
    }
  end
  let(:base_organisation) do
    {
      id: 1,
      name: 'Acme Corp',
      domain: 'acme.test',
      time_zone: '-5.0',
      locale: 'en-US'
    }
  end
  let(:base_misc) do
    {
      account_domain: 'acme',
      account_lang: 'en',
      preferredDomain: 'ignored.example'
    }
  end
  let(:signup_slice) do
    {
      user_email: 'admin@company.com',
      account_name: 'Acme Corp',
      account_domain: 'preset'
    }
  end

  let(:params) do
    ActionController::Parameters.new(
      user: base_user,
      organisation: base_organisation,
      misc: base_misc,
      signup: signup_slice,
      cloud_type: 'itsm',
      freshid_account_id: 'fid-acct',
      bundle_details: ActionController::Parameters.new(bundle_id: 'b1'),
      signup_type: { plan: 'trial' },
      msp_acct: false,
      msp_freshid_signup: false,
      skip_itim: false,
      signup_mode: 'standard',
      temp_features: [],
      fs_cookie: 'fs-cookie',
      first_referrer: 'https://ref.example',
      first_landing_page: 'https://land.example',
      first_landing_url: 'https://first.example',
      session_json: nil
    ).permit!
  end

  let(:domain_generator) { instance_double(DomainGenerator, subdomain: 'generated', errors: domain_errors) }
  let(:domain_errors) { ActiveModel::Errors.new(Object.new) }
  let(:account_record) do
    instance_double(
      Account,
      id: 42,
      errors: account_active_errors,
      fs_cookie: nil,
      signup_details: nil
    )
  end
  let(:account_active_errors) { ActiveModel::Errors.new(Account.new) }
  let(:signup_instance) do
    instance_double(Signup, account: account_record, errors: signup_active_errors, inspect: '#<Signup>')
  end
  let(:signup_active_errors) { ActiveModel::Errors.new(Signup.new) }

  before do
    allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(false)
    allow(DomainGenerator).to receive(:new).and_return(domain_generator)
    allow(domain_generator).to receive(:valid?).and_return(true)
    allow(BaseRedis::SpamWatcher).to receive(:smembers).with(Itil::RedisKeys::BLACKLISTED_SPAM_DOMAINS).and_return([])
    allow(BaseRedis).to receive(:sismember?).with(Redis::RedisKeys::WEB_SIGNUP_RESTRICTED_DOMAINS, 'company.com').and_return(false)
    allow(Erm.config).to receive(:temporary_features).and_return({ 'tmp_a' => {}, 'tmp_b' => {} })
    allow(SidekiqWorker).to receive(:enqueue)
    allow(SidekiqWorker).to receive(:enqueue_in)
    allow(SidekiqWorker).to receive(:enqueue_at)
    allow(NewRelic::Agent).to receive(:notice_error)
    RequestStore.clear!
  end

  describe '.call' do
    context 'when delegating to an instance' do
      let(:service_double) { instance_double(described_class) }

      before do
        allow(described_class).to receive(:new).with(params: :p, request: :r, default_locale: :l).and_return(service_double)
        allow(service_double).to receive(:call).and_return([:account, :err])
      end

      it 'instantiates and delegates to #call' do
        expect(described_class.call(params: :p, request: :r, default_locale: :l)).to eq([:account, :err])
      end
    end
  end

  describe '#call' do
    subject(:service) { described_class.new(params: params, request: request, default_locale: default_locale) }

    before do
      allow(Signup).to receive(:new).and_return(signup_instance)
      allow(signup_instance).to receive(:save).and_return(true)
      allow(account_record).to receive(:fs_cookie=)
      allow(account_record).to receive(:signup_details=)
    end

    it 'returns the account and nil error when signup succeeds' do
      account, err = service.call
      expect(account).to eq(account_record)
      expect(err).to be_nil
      expect(SidekiqWorker).to have_received(:enqueue).with(SignupSpamChecker, account_id: 42)
      expect(SidekiqWorker).to have_received(:enqueue_in).with(
        10.seconds,
        AlohaPostSignupFidSyncWorker,
        { account_id: 42 }
      )
    end

    context 'when domain generation fails' do
      before do
        allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(true)
        allow(domain_generator).to receive(:valid?).and_return(false)
        allow(domain_errors).to receive(:fd_json).and_return('[["base","bad domain"]]')
      end

      it 'returns nil and domain errors' do
        expect(service.call).to eq([nil, '[["base","bad domain"]]'])
      end
    end

    context 'when email domain is blocked' do
      before do
        mailer = double(deliver_custom: true)
        allow(CustomMailer).to receive(:post).and_return(mailer)
        # Match any sismember? call so the stub always wins over the default (real Redis can return false).
        allow(BaseRedis).to receive(:sismember?).and_return(true)
        allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('test-pod')
        # Production uses fd_json on error-shaped Arrays; mirror that so the inner rescue does not swallow the block.
        allow_any_instance_of(Array).to receive(:fd_json) { |arr| arr.to_json }
      end

      it 'notifies devops and returns blocked error json' do
        account, err = service.call
        expect(account).to be_nil
        expect(JSON.parse(err)).to eq([['blocked_email_domain', 'company.com']].as_json)
        expect(CustomMailer).to have_received(:post).with(
          hash_including(
            subject: 'Skipped Account Signup',
            to: Helpdesk::EMAIL[:devops_email]
          )
        )
      end
    end

    context 'when blacklist partial-matches domain' do
      before do
        mailer = double(deliver_custom: true)
        allow(CustomMailer).to receive(:post).and_return(mailer)
        allow(BaseRedis::SpamWatcher).to receive(:smembers).and_return(['ompany.c'])
        allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('test-pod')
        allow_any_instance_of(Array).to receive(:fd_json) { |arr| arr.to_json }
      end

      it 'blocks signup' do
        expect(service.call.first).to be_nil
      end
    end

    context 'when spam check raises' do
      before do
        allow(BaseRedis).to receive(:sismember?).and_raise(StandardError, 'redis down')
      end

      it 'logs to NewRelic and continues to signup' do
        expect(service.call.first).to eq(account_record)
        expect(NewRelic::Agent).to have_received(:notice_error).with(
          an_instance_of(StandardError),
          description: 'error occured in while checking spam at signup'
        )
      end
    end

    context 'when signup save returns false' do
      before do
        account_active_errors.add(:domain, 'taken')
        allow(signup_instance).to receive(:save).and_return(false)
      end

      it 'returns false and signup/account errors json' do
        result = service.call
        expect(result.first).to be(false)
        expect(JSON.parse(result.last)).to eq([%w(domain taken)])
      end
    end

    context 'when signup save raises OrgCreateError' do
      before do
        allow(signup_instance).to receive(:save).and_raise(OrgCreateError)
        account_active_errors.add(:base, 'org failed')
      end

      it 'returns false and errors json' do
        result = service.call
        expect(result.first).to be(false)
        expect(JSON.parse(result.last)).to eq([['base', 'org failed']])
      end
    end

    context 'when Signup.new raises' do
      before do
        allow(Signup).to receive(:new).and_raise(StandardError, 'boom')
        # Rescue block returns the value of `Rails.logger.info`; stub so #call destructures to [nil, nil].
        allow(Rails.logger).to receive(:info).and_return(nil)
      end

      it 'returns nil for account and error' do
        expect(service.call).to eq([nil, nil])
      end
    end
  end

  describe '#compose_signup_base (private)' do
    subject(:service) { described_class.new(params: params, request: request, default_locale: default_locale) }

    context 'with default params' do
      it 'merges user/account fields, sets Aloha flags, and permits signup params' do
        service.send(:compose_signup_base)
        permitted = params[:signup]
        expect(permitted[:aloha_signup]).to be true
        expect(permitted[:freshid_account_id]).to eq('fid-acct')
        expect(permitted[:metrics]).to be_nil
      end
    end

    context 'when user fields include blanks in the merge loop' do
      let(:user_params_for_dup) do
        ActionController::Parameters.new(
          base_user.merge(first_name: '', email: 'x@y.com', mobile: nil, phone: nil)
        ).permit!
      end
      let(:dup) { params.to_unsafe_h.deep_dup.tap { |h| h[:user] = user_params_for_dup } }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'skips blank inner values' do
        svc.send(:compose_signup_base)
        expect(params[:signup].to_unsafe_h.keys).not_to include('user_first_name')
      end
    end

    context 'when cloud_type matches MSP constant' do
      let(:dup) { params.to_unsafe_h.deep_dup.tap { |h| h[:cloud_type] = AccountConstants::FRESHSERVICE_FOR_MSP_CLOUD_TYPE.upcase } }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'sets MSP account_mode' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:account_mode]).to eq(AccountConstants::FRESHSERVICE_FOR_MSP_ACCOUNT_MODE)
      end
    end

    context 'when cloud_type is a Symbol matching MSP (exercises &.to_s on non-nil receiver)' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap { |h| h[:cloud_type] = AccountConstants::FRESHSERVICE_FOR_MSP_CLOUD_TYPE.to_sym }
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'sets MSP account_mode' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:account_mode]).to eq(AccountConstants::FRESHSERVICE_FOR_MSP_ACCOUNT_MODE)
      end
    end

    context 'when cloud_type key is absent (dig nil; safe navigation on cloud_type; empty cloud_type_params name)' do
      let(:dup) { params.to_unsafe_h.deep_dup.except(:cloud_type) }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'sets ITSM account_mode and falsey esm_essentials_signup' do
        svc.send(:compose_signup_base)
        permitted = svc.send(:params)[:signup]
        expect(permitted[:account_mode]).to eq(AccountConstants::ITSM_ACCOUNT_MODE)
        expect(permitted[:esm_essentials_signup]).to be_falsey
      end
    end

    context 'when cloud_type does not match MSP (ITSM path)' do
      let(:dup) { params.to_unsafe_h.deep_dup.tap { |h| h[:cloud_type] = 'itsm' } }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'sets ITSM account_mode' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:account_mode]).to eq(AccountConstants::ITSM_ACCOUNT_MODE)
      end
    end

    context 'when cloud_type is ESM essentials (business teams)' do
      let(:dup) { params.to_unsafe_h.deep_dup.tap { |h| h[:cloud_type] = AccountConstants::FRESHSERVICE_FOR_BUSINESS_TEAMS } }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'sets esm_essentials_signup from cloud type name' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:esm_essentials_signup]).to be true
      end
    end

    context 'when cloud_type matches ESM essentials case-insensitively (exercises &.to_s on name)' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap { |h| h[:cloud_type] = AccountConstants::FRESHSERVICE_FOR_BUSINESS_TEAMS.upcase }
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'sets esm_essentials_signup to true' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:esm_essentials_signup]).to be true
      end
    end

    context 'when cloud type name is not ESM essentials' do
      let(:dup) { params.to_unsafe_h.deep_dup.tap { |h| h[:cloud_type] = 'itsm' } }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'sets esm_essentials_signup to false' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:esm_essentials_signup]).to be false
      end
    end

    context 'with temp_features and ubx_pc_version on misc' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap do |h|
          h[:temp_features] = %w[tmp_a unknown]
          h[:misc] = (h[:misc] || {}).merge(ubx_pc_version: '2.1')
        end
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'intersects temp_features with ERM keys and sets ubx_pc_version' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:temp_features]).to eq(['tmp_a'])
        expect(svc.send(:params)[:signup][:ubx_pc_version]).to eq('2.1')
      end
    end

    context 'when temp_features param is omitted (Array wraps nil)' do
      let(:dup) { params.to_unsafe_h.deep_dup.except(:temp_features) }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'sets temp_features to empty array from intersection' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:temp_features]).to eq([])
      end
    end

    context 'when temp_features has no overlap with ERM keys (both sides of & exercised)' do
      let(:dup) { params.to_unsafe_h.deep_dup.tap { |h| h[:temp_features] = %w[unknown_x unknown_y] } }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'sets temp_features to empty array' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:temp_features]).to eq([])
      end
    end

    context 'when ERM temporary_features keys are empty' do
      let(:dup) { params.to_unsafe_h.deep_dup.tap { |h| h[:temp_features] = %w[tmp_a] } }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      before do
        allow(Erm.config).to receive(:temporary_features).and_return({})
      end

      it 'intersection yields empty temp_features' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:temp_features]).to eq([])
      end
    end

    context 'when misc is blank' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap { |h| h[:misc] = {} }
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'does not set ubx_pc_version from misc' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:ubx_pc_version]).to be_nil
      end
    end

    context 'when signup slice includes top-level account_domain' do
      let(:dup) { params.to_unsafe_h.deep_dup.tap { |h| h[:signup] = signup_slice.merge(account_domain: 'keep-me') } }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'keeps account_domain from misc; only nested signup.account.domain overrides in compose_signup_base' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:account_domain]).to eq('acme')
      end
    end

    context 'when signup slice omits account_domain' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap do |h|
          h[:signup] = signup_slice.except(:account_domain)
        end
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'does not apply preserved account_domain (uses merged account domain from misc)' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:account_domain]).to eq('acme')
      end
    end

    context 'when signup includes nested account.domain' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap do |h|
          h[:signup] = signup_slice.merge(account: { domain: 'nested-preserved.example' })
        end
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'assigns account_domain from preserved nested account.domain' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:account_domain]).to eq('nested-preserved.example')
      end
    end

    context 'when signup includes nested account with blank domain' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap do |h|
          h[:signup] = signup_slice.merge(account: { domain: '' })
        end
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'does not override account_domain when nested domain is blank (presence is false)' do
        svc.send(:compose_signup_base)
        expect(svc.send(:params)[:signup][:account_domain]).to eq('acme')
      end
    end
  end

  describe '#build_cloud_type_params (private)' do
    let(:dup) { params.to_unsafe_h.deep_dup }
    let(:service_params) { ActionController::Parameters.new(dup).permit! }
    let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

    context 'when cloud_type is blank' do
      let(:dup) { super().tap { |h| h[:cloud_type] = nil } }

      it 'returns empty hash' do
        expect(svc.send(:build_cloud_type_params)).to eq({})
      end
    end

    context 'when cloud_type and template are present (whitespace trimmed)' do
      let(:dup) { super().tap { |h| h[:cloud_type] = ' pro '; h[:template] = ' tpl ' } }

      it 'returns name and optional template_type' do
        expect(svc.send(:build_cloud_type_params)).to eq(
          'name' => 'pro',
          'template_type' => 'tpl'
        )
      end
    end
  end

  describe '#user_params (private)' do
    subject(:service) { described_class.new(params: params, request: request, default_locale: default_locale) }

    context 'when user overrides mobile and name fields' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap do |h|
          h[:user] = { email: 'a@b.c', first_name: 'A', middle_name: 'B', last_name: 'C', mobile: '111', phone: '222' }
        end
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'prefers mobile over phone and builds display name' do
        expect(service.send(:user_params)['phone']).to eq('+10000000000')
        expect(svc.send(:user_params)['phone']).to eq('111')
        expect(svc.send(:user_params)['name']).to eq('A B C')
      end
    end
  end

  describe '#account_params (private)' do
    context 'when misc has preferredDomain and account_domain is absent' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap do |h|
          h[:misc] = { preferredDomain: 'pref.example', account_lang: 'en' }
          h[:organisation] = { name: 'N' }
        end
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'uses preferredDomain for domain' do
        expect(svc.send(:account_params)['domain']).to eq('pref.example')
      end
    end
  end

  describe '#aloha_assign_language (private)' do
    let(:dup) { params.to_unsafe_h.deep_dup }
    let(:service_params) { ActionController::Parameters.new(dup).permit! }
    let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

    context 'when organisation locale code is unknown' do
      let(:dup) { super().tap { |h| h[:organisation] = base_organisation.merge(locale: 'xx-YY') } }

      it 'returns nil' do
        expect(svc.send(:aloha_assign_language)).to be_nil
      end
    end

    context 'when organisation has no locale' do
      let(:dup) { super().tap { |h| h[:organisation] = base_organisation.except(:locale) } }

      it 'returns nil when extracted code is blank' do
        expect(svc.send(:aloha_assign_language)).to be_nil
      end
    end

    context 'when organisation locale yields a code with no Language record' do
      let(:dup) { super().tap { |h| h[:organisation] = base_organisation.merge(locale: 'en-US') } }

      before do
        allow(Language).to receive(:by_code).and_wrap_original do |m, code|
          ( code == :en ) ? nil : m.call(code)
        end
      end

      it 'returns nil' do
        expect(svc.send(:aloha_assign_language)).to be_nil
      end
    end

    context 'when organisation locale is valid' do
      let(:dup) { super().tap { |h| h[:organisation] = base_organisation.merge(locale: 'en') } }

      it 'returns language code' do
        expect(svc.send(:aloha_assign_language)).to eq('en')
      end
    end
  end

  describe '#aloha_build_metrics (private)' do
    subject(:service) { described_class.new(params: params, request: request, default_locale: default_locale) }

    context 'when session_json is blank' do
      it 'returns nil' do
        expect(service.send(:aloha_build_metrics)).to be_nil
      end
    end

    context 'when session_json is a JSON string with full payload' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap do |h|
          h[:session_json] = {
            referrer: 'r',
            location: {
              countryName: 'US',
              countryCode: 'US',
              cityName: 'NYC',
              ipAddress: '203.0.113.1'
            },
            locale: { lang: 'en' },
            search: { engine: 'google', query: 'q' },
            pre_visits: 3,
            device: { is_mobile: true },
            browser: { browser: 'Chrome', os: 'mac' },
            time: { tz_offset: '-300', observes_dst: true }
          }.to_json
        end
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'builds metric/account objects including location and device M' do
        metrics_obj, account_obj = svc.send(:aloha_build_metrics)
        expect(metrics_obj[:device]).to eq('M')
        expect(account_obj[:country_code]).to eq('US')
        expect(account_obj[:source_ip]).to eq('203.0.113.1')
        expect(account_obj[:first_referrer]).to eq('https://ref.example')
        expect(account_obj[:first_landing_url]).to eq('https://land.example')
      end
    end

    context 'when session_json is present but first_referrer and first_landing_page are blank' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap do |h|
          h[:first_referrer] = nil
          h[:first_landing_page] = nil
          h[:session_json] = { referrer: 'r', device: {}, browser: {}, time: {} }.to_json
        end
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'does not set account_obj first_referrer and first_landing_url from params' do
        _, account_obj = svc.send(:aloha_build_metrics)
        expect(account_obj[:first_referrer]).to be_nil
        expect(account_obj[:first_landing_url]).to be_nil
      end
    end

    context 'when device flags vary' do
      it 'sets device P, T, or C based on device flags' do
        [
          [{ is_phone: true }, 'P'],
          [{ is_tablet: true }, 'T'],
          [{}, 'C']
        ].each do |device_hash, expected|
          dup = params.to_unsafe_h.deep_dup
          dup[:session_json] = { device: device_hash }.to_json
          svc = described_class.new(
            params: ActionController::Parameters.new(dup).permit!,
            request: request,
            default_locale: default_locale
          )
          m, = svc.send(:aloha_build_metrics)
          expect(m[:device]).to eq(expected), "expected #{expected} for #{device_hash.inspect}"
        end
      end
    end

    context 'when session_json is ActionController::Parameters' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap { |h| h[:session_json] = ActionController::Parameters.new('referrer' => 'from-ac') }
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'uses to_unsafe_h when passed as object' do
        m, = svc.send(:aloha_build_metrics)
        expect(m[:referrer]).to eq('from-ac')
      end
    end

    context 'when location omits ipAddress' do
      let(:dup) do
        params.to_unsafe_h.deep_dup.tap do |h|
          h[:session_json] = {
            location: { countryName: 'X' },
            device: {},
            browser: {},
            time: {}
          }.to_json
        end
      end
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'fills source_ip from request' do
        _, account_obj = svc.send(:aloha_build_metrics)
        expect(account_obj[:source_ip]).to eq('10.0.0.1')
      end
    end

    context 'when session_json is invalid JSON' do
      before do
        # Rescue returns the value of `Rails.logger.error`; stub so the method returns nil.
        allow(Rails.logger).to receive(:error).and_return(nil)
      end

      let(:dup) { params.to_unsafe_h.deep_dup.tap { |h| h[:session_json] = 'not-json{' } }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'rescues StandardError, notifies NewRelic, and logs' do
        expect(svc.send(:aloha_build_metrics)).to be_nil
        expect(NewRelic::Agent).to have_received(:notice_error).with(
          an_instance_of(JSON::ParserError),
          custom_params: { description: 'Error occoured while building conversion metrics' }
        )
      end
    end
  end

  describe '#aloha_set_additional_signup_params (private)' do
    context 'when signup.account.domain is present (nested)' do
      context 'and local signup is disabled' do
        let(:dup) do
          params.to_unsafe_h.deep_dup.tap do |h|
            h[:signup] = signup_slice.merge(account: { domain: 'early-return.example' })
          end
        end
        let(:service_params) { ActionController::Parameters.new(dup).permit! }
        let(:service) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

        before do
          allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(false)
        end

        it 'returns true early without DomainGenerator' do
          expect(service.send(:aloha_set_additional_signup_params)).to be true
          expect(DomainGenerator).not_to have_received(:new)
        end
      end

      context 'and local signup is enabled' do
        let(:dup) do
          params.to_unsafe_h.deep_dup.tap do |h|
            h[:signup] = signup_slice.merge(account: { domain: 'with-local.example' }, account_domain: nil)
          end
        end
        let(:service_params) { ActionController::Parameters.new(dup).permit! }
        let(:service) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

        before do
          allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(true)
        end

        it 'does not short-circuit and uses DomainGenerator' do
          expect(service.send(:aloha_set_additional_signup_params)).to eq('generated')
          expect(service.send(:params)[:signup][:account_domain]).to eq('generated')
          expect(DomainGenerator).to have_received(:new)
        end
      end
    end

    context 'when local signup is enabled and account_domain is nil' do
      before do
        allow(AccountSignup::SignupHelper).to receive(:local_signup_enabled?).and_return(true)
      end

      let(:dup) { params.to_unsafe_h.deep_dup.tap { |h| h[:signup] = signup_slice.merge(account_domain: nil, user_email: 'a@b.com', account_name: 'Co') } }
      let(:service_params) { ActionController::Parameters.new(dup).permit! }
      let(:svc) { described_class.new(params: service_params, request: request, default_locale: default_locale) }

      it 'assigns generated subdomain when domain generator valid' do
        expect(svc.send(:aloha_set_additional_signup_params)).to eq('generated')
        expect(svc.send(:params)[:signup][:account_domain]).to eq('generated')
      end
    end
  end

  describe '#push_subscription_data_to_crm (private)' do
    let(:svc) { described_class.new(params: params, request: request, default_locale: default_locale) }

    context 'when not in production' do
      before do
        allow(Rails.env).to receive(:production?).and_return(false)
      end

      it 'does not enqueue' do
        svc.send(:push_subscription_data_to_crm)
        expect(SidekiqWorker).not_to have_received(:enqueue_at)
      end
    end

    context 'when in production' do
      let(:frozen) { Time.zone.parse('2020-01-01 12:00:00') }

      before do
        allow(Rails.env).to receive(:production?).and_return(true)
      end

      it 'enqueues SubscriptionEventsWorker at three minutes from now' do
        Timecop.freeze(frozen) do
          svc.send(:push_subscription_data_to_crm)
          expect(SidekiqWorker).to have_received(:enqueue_at).with(
            frozen + 3.minutes,
            Interstellar::SubscriptionEventsWorker,
            { event: :new_signup }
          )
        end
      end
    end
  end
end
