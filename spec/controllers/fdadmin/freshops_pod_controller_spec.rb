# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Fdadmin::FreshopsPodController do

  common_params = {
    subdomain: 'fsopspoduseast1',
    name_prefix: 'fdadmin_',
    path_prefix: nil
  }

  Fdadmin::FreshopsPodController.skip_before_action :check_freshops_subdomain, :verify_signature

  describe '#clear_domain_mapping_cache_for_pods' do
    it 'should return the domain values when cleared from cached ' do
      domain_val = Faker::Internet.domain_name
      params = {
        domains:[domain_val],
        target_method: :clear_domain_mapping_cache_for_pods
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to match_array([domain_val])
    end

    it 'should return nil when domain parameter is not present' do
      params = {
        target_method: :clear_domain_mapping_cache_for_pods
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to eq nil
    end

    it 'should return empty array when domain is not empty' do
      params = {
        domains:[],
        target_method: :clear_domain_mapping_cache_for_pods
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to eq []
    end
  end

  describe '#set_shard_mapping_for_pods' do

    it 'should create shard mapping when params are passed correctly and nil when same values passed again' do
      domain_val = Faker::Internet.domain_name
      params = {
          shard: {
            shard_name: 'Shard2',
            status: 200,
            pod_info: 'poduseast1',
            region: 'us-east1',
        },
        domain: domain_val,
        target_method: :set_shard_mapping_for_pods
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(ShardMapping.find_by(account_id: result).id).to eq(result)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to eq nil
    end

  end

  describe '#remove_shard_mapping_for_pod' do

    it 'Should return true if shard mapping is removed' do
      params = {
        shard_name: 'Shard2',
        status: 200,
        pod_info: 'poduseast1',
        region: 'us-east1',
      }
      account_id = ShardMapping.create(params).account_id
      params = {
        account_id: account_id,
        target_method: :remove_shard_mapping_for_pod
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to be true
      expect(ShardMapping.find_by(account_id: account_id)).to eq(nil)
    end

    it 'Should Return false if shard mapping is not removed by passing invalid account id' do
      params = {
        account_id: Faker::Number.number(digits: 10),
        target_method: :remove_shard_mapping_for_pod
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to be false
    end
  end

  describe '#change_domain_mapping_for_pod' do

    it 'should return the modified account id if domain mapping is changed' do
      @val = DomainMapping.create({account_id: @account.id, portal_id: Faker::Number.number(digits: 4), domain:Faker::Internet.domain_name })
      params = {
        account_id: @val.account_id,
        old_domain: @val.domain,
        new_domain: Faker::Internet.domain_name,
        target_method: :change_domain_mapping_for_pod
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to eq @val.account_id
      expect(DomainMapping.find(@val.id).domain).to eq params[:new_domain]
    end

    it 'should return nil if old domain and new domain is not present' do
      params = {
        account_id: @account.id,
        old_domain: Faker::Internet.domain_name,
        new_domain: Faker::Internet.domain_name,
        target_method: :change_domain_mapping_for_pod
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to eq nil
    end

    it 'should return nil if old domain is not present' do
      params = {
        account_id: @account.id,
        old_domain: Faker::Internet.domain_name,
        target_method: :change_domain_mapping_for_pod
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to eq nil
    end
  end

  describe 'update_domain_mapping_for_pod' do

    let(:old_domain) { Faker::Internet.domain_name }
    let(:account_id) { Faker::Number.number(digits: 5) }
    let(:portal_id) {  Faker::Number.number(digits: 2) }
    let(:domain) { Faker::Internet.domain_name }
    let(:updated_domain) { Faker::Internet.domain_name }

    before(:each) do
      @create_params = {
        operation: 'create',
        custom_portal: {
          portal_id: portal_id,
          account_id: account_id,
          domain: domain
        },
        target_method: :update_domain_mapping_for_pod
      }.merge(common_params)
    end

    it 'should return true when domain mapping is created' do
      post :pod_endpoint, params: @create_params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(DomainMapping.find_by(account_id: account_id).account_id).to eq account_id.to_i
      expect(result).to eq true
    end

    it 'should return true when domain mapping is updated with old domain and false when update fails' do
      post :pod_endpoint, params: @create_params, format: :json
      params = {
        old_domain: domain,
        custom_portal: {
          portal_id: portal_id,
          account_id: account_id,
          domain: updated_domain
        },
        target_method: :update_domain_mapping_for_pod
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to eq true
      expect(DomainMapping.find_by(account_id: account_id).domain).to eq updated_domain
      allow_any_instance_of(DomainMapping).to receive(:update).and_return(false)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to eq false
    end

    it 'should return false if DomainMapping update fails' do
      allow_any_instance_of(DomainMapping).to receive(:update).and_return(false)
      post :pod_endpoint, params: @create_params, format: :json
      params = {
        old_domain: domain,
        custom_portal: {
          portal_id: portal_id,
          account_id: account_id,
          domain: updated_domain
        },
        target_method: :update_domain_mapping_for_pod
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to eq false
    end

    it 'should return false and destory domain mapping when old domain is given' do
      post :pod_endpoint, params: @create_params, format: :json
      params = {
        old_domain:domain,
        custom_portal: {
          account_id: account_id,
        },
        target_method: :update_domain_mapping_for_pod
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(DomainMapping.find_by(account_id: account_id)).to eq nil
      expect(result).to eq true
    end

    it 'should return false when destroy domain mapping fails' do
      post :pod_endpoint, params: @create_params, format: :json
      allow_any_instance_of(DomainMapping).to receive(:destroy).and_return(false)
      params = {
        old_domain:domain,
        custom_portal: {
          account_id: @create_params[:custom_portal][:account_id],
        },
        target_method: :update_domain_mapping_for_pod
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to eq false
    end

  end

  describe '#remove_domain_mapping_for_pod' do

    it 'should return true when domain mapping is removed' do
      @val = DomainMapping.create({account_id: @account.id, portal_id: Faker::Number.number(digits: 4), domain:Faker::Internet.domain_name })
      params = {
        account_id: @account.id,
        domain: @val.domain,
        target_method: :remove_domain_mapping_for_pod
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(DomainMapping.exists?(domain:@val.domain)).to eq false
      expect(result).to eq true
    end

    it 'should return false when domain is not present and it is tried to removed' do
      params = {
        account_id: @account_id,
        domain: Faker::Internet.domain_name,
        target_method: :remove_domain_mapping_for_pod
      }.merge(common_params)
      post :pod_endpoint, params: params, format: :json
      result = JSON.parse(response.body)['account_id']
      expect(result).to eq false
    end
  end

  describe '#generate_helpdesk_url' do
    it 'should return domain url when generate_helpdesk_url is triggered'do
      domain_params = {
        company_name: Faker::Company.name,
        email_domain_name: Faker::Internet.domain_name,
        email_name: Faker::Lorem.word,
        target_method: :generate_helpdesk_url
      }
      controller = Fdadmin::FreshopsPodController.new
      controller.params = ActionController::Parameters.new(domain_params)
      result = controller.send(:generate_helpdesk_url)
      expect(result[:domain]).to eq "#{domain_params[:email_name]}.freshgenie.com"
    end
  end

  describe '#pod_endpoint' do
    it 'should return success response when pod endpoint is hit'do
      params = {
        company_name: Faker::Company.name,
        email_domain_name: Faker::Internet.domain_name,
        email_name: Faker::Lorem.word,
        target_method: :generate_helpdesk_url}.merge(common_params)
      post :pod_endpoint, params: params, format: :json
    end
  end

  describe '#fetch_pod_info' do
    before :each do
      @domain_val = Faker::Internet.domain_name
      controller = Fdadmin::FreshopsPodController.new
      params = {
        shard: {
          shard_name: 'Shard2',
          status: 200,
          pod_info: 'poduseast1',
          region: 'us-east1',
        },
        domain: @domain_val
      }
      controller.params = ActionController::Parameters.new(params)
      @account_id = controller.send(:set_shard_mapping_for_pods)
    end
    it 'should fetch_pod_info when needed params are provided' do
      params = {
        account_id: @account_id,
        domain_name: @domain_val}.merge(common_params)
      get :fetch_pod_info, params: params, format: :json
      expect(response.status).to be_eql(200)
      parsed_values = JSON.parse(response.body)
      expect(parsed_values['domain']).to be_eql @domain_val
      expect(parsed_values['message']).to be_eql('Account found')
      expect(parsed_values['pod_info']).to be_eql('poduseast1')
    end

    it 'when domain_record is not present check the set_return_params values' do
      allow_any_instance_of(ShardMapping).to receive(:find_by).with({'account_id' => Faker::Number.number(digits: 5)}).and_return(false)
      params = {
        account_id: Faker::Number.number(digits: 5),
      }.merge(common_params)
      get :fetch_pod_info, params: params, format: :json
      expect(response.status).to be_eql(200)
      parsed_values = JSON.parse(response.body)
      expect(parsed_values['domain']).to eq nil
      expect(parsed_values['message']).to be_eql('Account not found')
      expect(parsed_values['pod_info']).to eq nil
    end

    it 'should fetch_pod_info when needed params of domain name alone is provided' do
      params = {
        domain_name: @domain_val
      }.merge(common_params)
      get :fetch_pod_info, params: params, format: :json
      expect(response.status).to be_eql(200)
      parsed_values = JSON.parse(response.body)
      expect(parsed_values['domain']).to be_eql @domain_val
      expect(parsed_values['message']).to be_eql('Account found')
      expect(parsed_values['pod_info']).to be_eql('poduseast1')
    end

    it 'should not fetch_pod_info when domain_name is not present' do
      @domain_val = Faker::Internet.domain_name
      params = {
        domain_name: @domain_val
      }.merge(common_params)
      get :fetch_pod_info, params: params, format: :json
      expect(response.status).to be_eql(200)
      parsed_values = JSON.parse(response.body)
      expect(parsed_values['domain']).to eq nil
      expect(parsed_values['message']).to be_eql('Account not found')
      expect(parsed_values['pod_info']).to eq nil
    end

    it 'when params are not provided check if target method is executed' do
      params = {
        target_method: :generate_helpdesk_url
      }.merge(common_params)
      get :fetch_pod_info, params: params, format: :json
    end
  end

  describe '#fetch_freshid_org_info' do
    it 'should fetch_freshid_org_info when needed params are provided' do
      org_url = Faker::Internet.domain_word + '.' + Faker::Internet.domain_name
      allow_any_instance_of(Account).to receive(:organisation_domain).and_return(org_url)
      params = {
        account_id: 1,
        domain_name: @domain_val,
      }.merge(common_params)
      get :fetch_freshid_org_info, params: params, format: :json
      expect(response.status).to be_eql(200)
      expect(JSON.parse(response.body)['org_details']['org_domain']).to eq org_url
    end

    it 'should return success when empty param with constrains is passed' do
      get :fetch_freshid_org_info, params: common_params, format: :json
      expect(response.status).to be_eql(200)
    end
  end

  describe '#update_version_info' do
    it 'should update minor version if empty param is sent' do
      BaseRedis.set_key(Itil::RedisKeys::SOFTWARE_VERSION, '2020.06.4')
      post :update_version_info, params: common_params, format: :json
      expect(response.status).to be_eql(200)
      expect(JSON.parse(response.body)['message']).to eq 'Succesfully updated to 2020.06.05'
      expect(BaseRedis.get_key(Itil::RedisKeys::SOFTWARE_VERSION)).to eq '2020.06.05'
    end

    it 'should update major version when is major is sent as true in params' do
      BaseRedis.set_key(Itil::RedisKeys::SOFTWARE_VERSION, '2020.06.4')
      params = {
        is_major: 'true'
      }.merge(common_params)
      post :update_version_info, params: params, format: :json
      expect(response.status).to be_eql(200)
      expect(JSON.parse(response.body)['message']).to eq 'Succesfully updated to 2020.07.00'
      expect(BaseRedis.get_key(Itil::RedisKeys::SOFTWARE_VERSION)).to eq '2020.07.00'
    end

    it 'should update major version update if Ga version is greater than 1 then major version is updated as per that' do
      BaseRedis.set_key(Itil::RedisKeys::SOFTWARE_VERSION, '2020.06.4')
      params = {
        number_of_ga_epics: 5,
        is_major: 'true',
      }.merge(common_params)
      post :update_version_info, params: params, format: :json
      expect(response.status).to be_eql(200)
      expect(JSON.parse(response.body)['message']).to eq 'Succesfully updated to 2020.11.00'
      expect(BaseRedis.get_key(Itil::RedisKeys::SOFTWARE_VERSION)).to eq '2020.11.00'
    end

    it 'should return current year if it is years first deployment' do
      BaseRedis.set_key(Itil::RedisKeys::SOFTWARE_VERSION, '2020.06.4')
      current_year = Time.zone.now.year
      params = {
        is_year_first_deployment: 'true',
      }.merge(common_params)
      post :update_version_info, params: params, format: :json
      expect(response.status).to be_eql(200)
      expect(JSON.parse(response.body)['message']).to eq "Succesfully updated to #{current_year}.00.01"
      expect(BaseRedis.get_key(Itil::RedisKeys::SOFTWARE_VERSION)).to eq "#{current_year}.00.01"
    end

    it  'should return 200 when params is empty'  do
      post :update_version_info, params: common_params, format: :json
      expect(response.status).to be_eql(200)
    end
  end

  describe 'trigger_cross_pod_clone_worker' do

    admin_email = Faker::Internet.email; admin_name = Faker::Name.name
    signup_params = { 'callback' => '', 'account' => {'name' => 'RSpec Test', 'domain' => 'rspectest'},
                      'utc_offset' => '5.5', 'user' => {'email' => admin_email, 'name' => admin_name} }
    request_params = {
      signup_params: signup_params,
      options: 1,
      s3_path: 'https://s3.amazonaws.com/dummy-bucket/dummy-path/file.txt',
      notify_to: Faker::Internet.email,
      agent_email: Faker::Internet.email,
      source_domain: 'mihgwinfocity210908062408.freshcamp.co',
      parent_account_support_v2_enabled: true,
      parent_freshid_v2_enabled: true,
      source_region: 'US',
    }

    it 'should enqueue cross pod clone worker if params are passed correctly' do
      Sidekiq::Testing.disable! do
        initial_queue_size = Sidekiq::Queue.new('heavyjob_low').size
        controller = Fdadmin::FreshopsPodController.new
        controller.params = ActionController::Parameters.new(request_params)
        result = controller.send(:trigger_cross_pod_clone_worker)
        expect(result).to eq true
        current_queue_size = Sidekiq::Queue.new('heavyjob_low').size
        expect(current_queue_size).to eq(initial_queue_size + 1)
      end
    end

    it 'should return false when sidekiq worker fails to enqueue' do
      allow(GlobalSidekiqWorker).to receive(:enqueue).with(Account::TriggerClone, anything).and_raise(StandardError)
      controller = Fdadmin::FreshopsPodController.new
      controller.params = ActionController::Parameters.new(request_params)
      result = controller.send(:trigger_cross_pod_clone_worker)
      expect(result).to eq false
    end

    context 'when cross_pod_im_flow is enabled' do
      before do
        allow_any_instance_of(Fdadmin::FreshopsPodController).to receive(:cross_pod_im_flow_enabled?).and_return(true)
      end

      it 'should enqueue Account::TriggerCrossPodClone worker with permitted params' do
        expect(GlobalSidekiqWorker).to receive(:enqueue).with(Account::TriggerCrossPodClone, request_params)

        controller = Fdadmin::FreshopsPodController.new
        controller.params = ActionController::Parameters.new(request_params)

        # Test the specific line: GlobalSidekiqWorker.enqueue(Account::TriggerCrossPodClone, args)
        result = controller.send(:trigger_cross_pod_clone_worker)
        expect(result).to eq true
      end

      it 'should convert params to hash using permit! before enqueuing' do
        controller = Fdadmin::FreshopsPodController.new
        controller.params = ActionController::Parameters.new(request_params)

        # Mock permit! to verify it's called
        expect(controller.params).to receive(:permit!).and_return(request_params)
        expect(GlobalSidekiqWorker).to receive(:enqueue).with(Account::TriggerCrossPodClone, request_params)

        controller.send(:trigger_cross_pod_clone_worker)
      end
    end
  end

  describe '#cross_pod_im_flow_enabled?' do
    let(:source_account_id) { '12345' }
    let(:controller) { Fdadmin::FreshopsPodController.new }

    before do
      controller.params = ActionController::Parameters.new({ source_account_id: source_account_id })
    end

    context 'when redis_value equals "true"' do
      it 'should return true directly without JSON parsing' do
        redis_value = 'true'
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW).and_return(redis_value)

        # Test the specific condition: if redis_value == 'true'
        result = controller.send(:cross_pod_im_flow_enabled?)
        expect(result).to eq true
      end
    end

    context 'when redis_value is present and contains JSON array' do
      it 'should return true when parsed JSON array includes source_account_id' do
        redis_value = %w[12345 67890].to_json
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW).and_return(redis_value)

        # Test the specific JSON parsing logic
        result = controller.send(:cross_pod_im_flow_enabled?)
        expect(result).to eq true
      end

      it 'should return false when parsed JSON array does not include source_account_id' do
        redis_value = %w[67890 11111].to_json
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW).and_return(redis_value)

        result = controller.send(:cross_pod_im_flow_enabled?)
        expect(result).to eq false
      end

      it 'should return false when parsed JSON is not an array' do
        redis_value = { key: 'value' }.to_json
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW).and_return(redis_value)

        result = controller.send(:cross_pod_im_flow_enabled?)
        expect(result).to eq false
      end

      it 'should handle JSON::ParserError and log error when redis_value is invalid JSON' do
        redis_value = 'invalid_json_string'
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW).and_return(redis_value)
        expect(Rails.logger).to receive(:info).with(/Error while parsing JSON/)

        # Test the specific error handling in lines 170-172
        result = controller.send(:cross_pod_im_flow_enabled?)
        expect(result).to eq false
      end

      it 'should convert source_account_id to string for comparison' do
        redis_value = %w[12345 67890].to_json  # JSON with strings to match .to_s conversion
        allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW).and_return(redis_value)

        # Test that params[:source_account_id].to_s is used for comparison
        result = controller.send(:cross_pod_im_flow_enabled?)
        expect(result).to eq true
      end
    end
  end

  describe '#select_finder_by_parameter method to return domain name' do

    it 'should return account_id when account id param alone is passed' do
      account_id = Faker::Number.number(digits: 5)
      params = {
        account_id: account_id,
      }
      controller = Fdadmin::FreshopsPodController.new
      controller.params = ActionController::Parameters.new(params)
      result = controller.send(:select_finder_by_parameter)
      expect(result).to match_array ['account_id', account_id]
    end

    it 'should return domain when domain name param alone is passed' do
      domain_val = Faker::Internet.domain_name
      params = {
        domain_name: domain_val,
      }
      controller = Fdadmin::FreshopsPodController.new
      controller.params = ActionController::Parameters.new(params)
      result = controller.send(:select_finder_by_parameter)
      expect(result).to match_array ['domain', domain_val]
    end

    it 'should return nil when empty param is passed' do
      controller = Fdadmin::FreshopsPodController.new
      controller.params = ActionController::Parameters.new({})
      result = controller.send(:select_finder_by_parameter)
      expect(result).to eq nil
    end
  end
end
