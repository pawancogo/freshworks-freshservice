# frozen_string_literal: true
require_relative('../../spec_helper')

RSpec.describe InstanceManagement::ClonedInstanceController, type: :controller, instance_management: true do
  routes { InstanceManagement::Engine.routes }
  before { setup }
  let(:current_account) { Account.current }
  let(:parent_account) { Account.current }
  let(:current_instance) {  Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' }) }

  before do
    Account.current.system_user_from_cache.make_current
    allow(controller).to receive(:current_account).and_return(current_account)
    Account.current.features.instance_management.create
    Account.current.features.instance_management_enable.create
    allow_any_instance_of(Account).to receive(:current_instance).and_return(current_instance)
  end

  describe 'GET index' do
    let(:item) { FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id)) }

    it 'renders the public_index view of ClonedInstanceBlueprint' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      expected_keys = %w[id name description clone_type status source_account_id last_sync_at created_at created_by cloned_account updated_at deletion_scheduled_at]
      account_expected_keys = %w[id full_domain]
      get :index, format: 'json'

      expect(response).to have_http_status(:ok)
      response_body = JSON.parse(response.body)
      expect(response_body).to be_a(Hash)
      expect(response_body['cloned_instances']).to be_a(Array)
      expect(response_body['cloned_instances'].last.keys).to match_array(expected_keys)
      expect(response_body['cloned_instances'].last['cloned_account'].keys).to match_array(account_expected_keys)
    end

    it 'renders the public_index view of for detached ClonedInstanceBlueprint' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(true)
      ci = Account.current.cloned_instance
      old_status = ci.status
      ci.status = InstanceManagement::ClonedInstance.statuses[:detached]
      ci.save(validate: false)
      expected_keys = %w[id name description clone_type status source_account_id last_sync_at created_at created_by cloned_account updated_at deletion_scheduled_at]
      account_expected_keys = %w[id full_domain]
      get :index, format: 'json'

      expect(response).to have_http_status(:ok)
      response_body = JSON.parse(response.body)
      expect(response_body).to be_a(Hash)
      expect(response_body['cloned_instances']).to be_a(Array)
      expect(response_body['cloned_instances'].last.keys).to match_array(expected_keys)
      expect(response_body['cloned_instances'].last['cloned_account'].keys).to match_array(account_expected_keys)
      ci.status = old_status
      ci.save(validate: false)
    end

    it 'unauthorized error' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      get :index, format: 'json'
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'GET show' do
    before do
      allow(controller).to receive(:allowed_to_access?).and_call_original
      allow(controller).to receive(:ws_config_mig_req?).and_return(true)
      allow_any_instance_of(Account).to receive(:ws_configs_migration?).and_return(true)
    end

    after do
      allow(controller).to receive(:allowed_to_access?).and_return(true)
      allow(controller).to receive(:ws_config_mig_req?).and_call_original
      allow_any_instance_of(Account).to receive(:ws_configs_migration?).and_call_original
    end

    it 'renders the public_show view of ClonedInstanceBlueprint' do
      get :show, format: 'json', params: { id: current_instance.id }
      expect(response).to have_http_status(:success)
      response_body = JSON.parse(response.body)
      expect(response_body['cloned_instance']['cloned_account']).to be_a(Hash)
      expect(response_body['cloned_instance']['cloned_account']['id']).to eq(current_account.id)
    end

    it "should restrict access to if user doesn't have admin access" do
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      get :show, format: 'json', params: { id: current_instance.id }
      expect(response).to have_http_status(403)
    ensure
      allow_any_instance_of(User).to receive(:privilege?).and_call_original
    end
  end

  describe 'POST create' do
    context 'with valid parameters' do
      it 'creates a new ClonedInstance' do
        expect do
          post :create, format: 'json', params: { cloned_instance: { name: 'DEV 2', description: 'dev 2 creation', clone_type: 'test_instance', source_account_id: current_instance.parent_account_id } }
        end.to change(InstanceManagement::ClonedInstance, :count).by(1)
      end

      it 'renders the public_show view of ClonedInstanceBlueprint' do
        post :create, format: 'json', params: { cloned_instance: { name: 'DEV 3', description: 'dev 3 creation', clone_type: 'test_instance', source_account_id: current_instance.parent_account_id } }
        expect(response).to have_http_status(:created)
        cloned_instance = InstanceManagement::ClonedInstance.find_by(name: 'DEV 3')
        expect(cloned_instance).not_to be_nil
      end

      it 'access denied error when tried to create cloned instance' do
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        post :create, format: 'json', params: { cloned_instance: { name: 'DEV 2', description: 'dev 2 creation', clone_type: 'test_instance', source_account_id: current_instance.parent_account_id } }
        response_body = JSON.parse(response.body)
        expect(response_body['errors'][0]['message']).to eq('Access restricted. Only admins with "Play God with Super Admin" permissions can create a Sandbox')
        expect(response).to have_http_status(:forbidden)
      end
    end

    context 'with invalid parameters' do
      it 'renders the custom errors' do
        post :create, format: 'json', params: { cloned_instance: { name: nil, description: 'dev 3 creation', clone_type: 'test_instance', source_account_id: current_instance.parent_account_id } }
        expect(response).to have_http_status(:bad_request)
      end
    end
  end

  describe 'PATCH update' do
    let(:item) {  FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id)) }

    it 'with invalid parameters update the ClonedInstance' do
      patch :update, format: 'json', params: { id: item.id, cloned_instance: { clone_type: 'New Name' } }
      item.reload
      expect(item.clone_type).not_to eq('New Name')
    end

    it 'with valid parameters update the ClonedInstance' do
      patch :update, format: 'json', params: { id: item.id, cloned_instance: { description: 'description updated' } }
      item.reload
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['cloned_instance']['description']).not_to be_nil
      expect(item.description).to eq('description updated')
    end

    it 'access denied error when tried to update cloned instance' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      patch :update, format: 'json', params: { id: item.id, cloned_instance: { description: 'description updated' } }
      response_body = JSON.parse(response.body)
      expect(response_body['errors'][0]['message']).to eq('Access restricted. Only admins with "Play God with Super Admin" permissions can update a Sandbox')
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'DELETE destroy' do

    it 'updates the status of the ClonedInstance to "soft_deleted"' do
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(EmailConfig.first) # primary email config not populating
        @cloned_account = Account.find_by(name: 'Cloned account') || create_new_esm_account('Cloned account'.dup, 'clone-test'.dup)
      end
      cloned_instance = FactoryBot.create(:cloned_instance, {cloned_account_id:  @cloned_account.id})

      delete :destroy, format: 'json', params: { id: cloned_instance.id }
      cloned_instance.reload
      expect(cloned_instance.name).to include(' (Deleted)')
      expect(cloned_instance.status).to eq('soft_deleted')
      expect(cloned_instance.additional_data).not_to be_nil
      expect(cloned_instance.additional_data['original_domain']).not_to be_nil
    end

    it 'custom error when save instance fail' do
      allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:save).and_return(false)
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(EmailConfig.first) # primary email config not populating
        @cloned_account = Account.find_by(name: 'Cloned account') || create_new_esm_account('Cloned account'.dup, 'clone-test'.dup)
      end
      cloned_instance = FactoryBot.create(:cloned_instance, {cloned_account_id:  @cloned_account.id})

      delete :destroy, format: 'json', params: { id: cloned_instance.id }
      expect(response).to have_http_status(:internal_server_error)
    end

    it 'should remove the instance if the creation error' do
      cloned_instance = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      cloned_instance.status = 'creation_error'
      cloned_instance.cloned_account_id = nil
      cloned_instance.save
      allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:load_object).and_return(cloned_instance)
      delete :destroy, format: 'json', params: { id: cloned_instance.id }
      expect(response).to have_http_status(:success)
    end

    it 'access denied when tried to destroy prod instance' do
      delete :destroy, format: 'json', params: { id: current_instance.id }
      expect(response).to have_http_status(:forbidden)
    end

    it 'access denied error when tried to update cloned instance' do
      allow_any_instance_of(User).to receive(:privilege?).and_return(false)
      delete :destroy, format: 'json', params: { id: current_instance.id }
      response_body = JSON.parse(response.body)
      expect(response_body['errors'][0]['message']).to eq('Access restricted. Only admins with "Play God with Super Admin" permissions can destroy a Sandbox')
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'should not create im clone' do
    it 'limit is reached' do
      key = Redis::RedisKeys::IM_CLONE_LIMIT % { account_id: current_account.id }
      $redis_others.set(key, 0)
      expect do
        post :create, format: 'json', params: { cloned_instance: { name: 'DEV 7', description: 'dev 2 creation', clone_type: 'test_instance', source_account_id: current_instance.parent_account_id } }
      end.to change(InstanceManagement::ClonedInstance, :count).by(0)
    end
  end

  describe 'Sandbox addon cases' do
    it 'should validate addon lifecycle' do
      # addon purchase
      key = format(Redis::RedisKeys::IM_CLONE_LIMIT, account_id: Account.current.id)
      $redis_others.del(key)
      subscription = Account.current.subscription
      addon = { quantity: 2 }
      options = { operation: 'addition' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect($redis_others.get(key).to_i).to eq(3)

      FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      expect(Account.current.cloned_instances.other_active_instances.reload.count).to eq(3)

      # scheduled downgrade
      options = { operation: 'subscription_changes_scheduled', changed_quantity: 1 }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      instace1 = Account.current.cloned_instances.other_active_instances.reload.order(id: :desc).first
      expect(instace1.additional_data['scheduled_for_deletion']).to eq(true)

      # update the account to be deleted
      instace2 = Account.current.cloned_instances.other_active_instances.not_scheduled_for_deletion.first
      put :update_scheduled_instances, format: 'json', params: { ids: [instace2.id, 3] }
      expect(response.status).to eq(400) # should render bad request for invalid payload
      put :update_scheduled_instances, format: 'json', params: { ids: [instace2.id] }
      expect(instace2.reload.additional_data['scheduled_for_deletion']).to eq(true)
      expect(instace1.reload.additional_data).to eq(nil)

      # cancel scheduled downgrade
      options = { operation: 'subscription_scheduled_changes_removed', subscription_changed: false }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(instace2.reload.additional_data).to eq(nil)
    ensure
      $redis_others.del(key)
    end

    it 'should validate scheduled downgrade cases' do
      # buy 2 addon
      key = format(Redis::RedisKeys::IM_CLONE_LIMIT, account_id: Account.current.id)
      $redis_others.del(key)
      subscription = Account.current.subscription
      addon = { quantity: 2 }
      options = { operation: 'addition' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.detect(&:production?).reload.additional_data['allowed_instance_limit'].to_i).to eq(3)
      expect($redis_others.get(key).to_i).to eq(3)

      # scheduled downgrade 1 - R: 3, DB: 2 T: 1, no accounts should have marked for deletion
      instance1 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      options = { operation: 'subscription_changes_scheduled', changed_quantity: 1 }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.detect(&:production?).reload.additional_data['allowed_instance_limit'].to_i).to eq(2)
      expect(Account.current.cloned_instances.other_active_instances.count).to eq(1)
      expect(Account.current.cloned_instances.reload.scheduled_for_deletion.count).to eq(0)
      expect(instance1.reload.additional_data).to eq(nil)
      expect($redis_others.get(key).to_i).to eq(3)

      # remove schedules - R: 3, DB: 3 T: 1
      options = { operation: 'subscription_scheduled_changes_removed', subscription_changed: false }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.detect(&:production?).reload.additional_data['allowed_instance_limit'].to_i).to eq(3)
      expect($redis_others.get(key).to_i).to eq(3)

      # scheduled downgrade 2 - R: 3, DB: 1 T: 2, most recent account shd be marked for deletion
      instance2 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      options = { operation: 'subscription_changes_scheduled', changed_quantity: 0 }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.detect(&:production?).reload.additional_data['allowed_instance_limit'].to_i).to eq(1)
      expect(Account.current.cloned_instances.reload.scheduled_for_deletion.count).to eq(1)
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.first.id).to eq(instance2.id)
    end

    it 'should remove marked for deletion on manual deletion if needed' do
      key = format(Redis::RedisKeys::IM_CLONE_LIMIT, account_id: Account.current.id)
      $redis_others.del(key)
      subscription = Account.current.subscription
      addon = { quantity: 2 }
      options = { operation: 'addition' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.detect(&:production?).reload.additional_data['allowed_instance_limit'].to_i).to eq(3)
      expect($redis_others.get(key).to_i).to eq(3)

      instance1 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      instance2 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      instance3 = FactoryBot.create(:cloned_instance, name: Faker::Name.name, cloned_account_id: nil)

      options = { operation: 'subscription_changes_scheduled', changed_quantity: 1 }
      instance3.cloned_account_id = FactoryBot.generate(:instance_management_unique_cloned_account_id)
      instance3.save!(validate: false)
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.detect(&:production?).reload.additional_data['allowed_instance_limit'].to_i).to eq(2)
      expect(Account.current.cloned_instances.other_active_instances.count).to eq(3)
      expect(Account.current.cloned_instances.reload.scheduled_for_deletion.count).to eq(1)
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.first.id).to eq(instance3.id)
      expect($redis_others.get(key).to_i).to eq(3)

      instance3.soft_delete
      expect(Account.current.cloned_instances.reload.scheduled_for_deletion.count).to eq(0)

      instance4 = FactoryBot.create(:cloned_instance, cloned_account_id: nil)
      expect(instance4.additional_data['scheduled_for_deletion']).to eq(true)

      # [1,2*,4*]
      options = { operation: 'subscription_changes_scheduled', changed_quantity: 0 }
      instance4.cloned_account_id = FactoryBot.generate(:instance_management_unique_cloned_account_id)
      instance4.save!(validate: false)
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.other_active_instances.count).to eq(3)
      expect(Account.current.cloned_instances.reload.scheduled_for_deletion.count).to eq(2)
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.map(&:id).sort).to eq([instance2.id, instance4.id])
      expect($redis_others.get(key).to_i).to eq(3)

      # [1,2*,4*] -> [1*, 2, 4*] -> del(2) -> [1, 4*]
      put :update_scheduled_instances, format: 'json', params: { ids: [instance1.id, instance4.id] }
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.map(&:id).sort).to eq([instance1.id, instance4.id])
      instance2.soft_delete
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.map(&:id)).to eq([instance4.id])

      instance1.update(additional_data: {'detached_clone': true})
      instance1.send(:dequeue_soft_delete)
      instance1.send(:handle_post_creation)
      instance1.send(:handle_post_deletion)
    end

    it 'should handle downgrade scenarios' do
      key = format(Redis::RedisKeys::IM_CLONE_LIMIT, account_id: Account.current.id)
      $redis_others.del(key)
      subscription = Account.current.subscription
      addon = { quantity: 2 }
      options = { operation: 'addition' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)

      instance1 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      instance2 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      instance3 = FactoryBot.create(:cloned_instance, cloned_account_id: nil)
      instance3.cloned_account_id = FactoryBot.generate(:instance_management_unique_cloned_account_id)
      instance3.save!(validate: false)
      expect(Account.current.cloned_instances.other_active_instances.reload.count).to eq(3)

      # [1,2,3] -> down(1) -> [1,2]
      options = { operation: 'updated' }
      addon = { quantity: 1 }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.other_active_instances.reload.count).to eq(2)
      expect(Account.current.cloned_instances.other_active_instances.reload.map(&:id).sort).to eq([instance1.id, instance2.id])
      expect($redis_others.get(key).to_i).to eq(2)

      addon = { quantity: 2 }
      options = { operation: 'updated' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect($redis_others.get(key).to_i).to eq(3)
      instance4 = FactoryBot.create(:cloned_instance, cloned_account_id: nil)
      instance4.cloned_account_id = FactoryBot.generate(:instance_management_unique_cloned_account_id)
      instance4.save!(validate: false)
      expect(Account.current.cloned_instances.reload.scheduled_for_deletion.count).to eq(0)
      options = { operation: 'subscription_changes_scheduled', changed_quantity: 1 }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.reload.scheduled_for_deletion.count).to eq(1)
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.first.id).to eq(instance4.id)
      expect(Account.current.cloned_instances.detect(&:production?).additional_data['allowed_instance_limit'].to_i).to eq(2)
      expect($redis_others.get(key).to_i).to eq(3)

      options = { operation: 'subscription_scheduled_changes_removed', subscription_changed: true }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.reload.scheduled_for_deletion.count).to eq(1)
      expect(Account.current.cloned_instances.detect(&:production?).additional_data['allowed_instance_limit'].to_i).to eq(3)
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.first.id).to eq(instance4.id)
      expect($redis_others.get(key).to_i).to eq(3)

      options = { operation: 'updated' }
      addon = { quantity: 1 }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.count).to eq(0)
      expect(Account.current.cloned_instances.detect(&:production?).additional_data['allowed_instance_limit'].to_i).to eq(2)
      expect($redis_others.get(key).to_i).to eq(2)

      # update to same quanitity should not do any operation
      options = { operation: 'updated' }
      addon = { quantity: 1 }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.count).to eq(0)
      expect(Account.current.cloned_instances.detect(&:production?).additional_data['allowed_instance_limit'].to_i).to eq(2)
      expect($redis_others.get(key).to_i).to eq(2)

      options = { operation: 'invalid operation' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
    end

    it 'should handle addon removal scenarios' do
      key = format(Redis::RedisKeys::IM_CLONE_LIMIT, account_id: Account.current.id)
      $redis_others.del(key)
      subscription = Account.current.subscription
      addon = { quantity: 2 }
      options = { operation: 'addition' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect($redis_others.get(key).to_i).to eq(3)

      # should void scheduled upgrade cases
      options = { operation: 'subscription_changes_scheduled', changed_quantity: 3 }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      instance1 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      instance2 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      instance3 = FactoryBot.create(:cloned_instance, cloned_account_id: nil)
      instance3.cloned_account_id = FactoryBot.generate(:instance_management_unique_cloned_account_id)
      instance3.save!(validate: false)
      expect(Account.current.cloned_instances.other_active_instances.reload.count).to eq(3)
      expect($redis_others.get(key).to_i).to eq(3)

      # [1,2,3] -> [1,2*,3*] -> [1*,2,3*] -> addon removal -> [2]
      options = { operation: 'subscription_changes_scheduled', changed_quantity: 0 }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.map(&:id).sort).to eq([instance2.id, instance3.id])
      put :update_scheduled_instances, format: 'json', params: { ids: [instance1.id, instance3.id] }
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.map(&:id).sort).to eq([instance1.id, instance3.id])
      options = { operation: 'removal' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.other_active_instances.reload.map(&:id)).to eq([instance2.id])

      # [1*,2,3] -> [2]
      addon = { quantity: 2 }
      options = { operation: 'addition' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect($redis_others.get(key).to_i).to eq(3)
      instance4 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      instance5 = FactoryBot.create(:cloned_instance, cloned_account_id: nil)
      instance5.cloned_account_id = FactoryBot.generate(:instance_management_unique_cloned_account_id)
      instance5.save(validate: false)

      options = { operation: 'subscription_changes_scheduled', changed_quantity: 1 }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.map(&:id).sort).to eq([instance5.id])
      put :update_scheduled_instances, format: 'json', params: { ids: [instance2.id] }
      expect(Account.current.cloned_instances.other_active_instances.reload.scheduled_for_deletion.map(&:id).sort).to eq([instance2.id])
      options = { operation: 'removal' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect(Account.current.cloned_instances.other_active_instances.reload.map(&:id)).to eq([instance4.id])
    end

    it 'should handle misc cases' do
      key = format(Redis::RedisKeys::IM_CLONE_LIMIT, account_id: Account.current.id)
      $redis_others.del(key)
      subscription = Account.current.subscription
      addon = { quantity: 1 }
      options = { operation: 'addition' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect($redis_others.get(key).to_i).to eq(2)

      instance1 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      instance2 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))

      InstanceManagement::Pricing.new.send(:update_redis_and_db_counts, 1, 4)
      expect(Account.current.cloned_instances.detect(&:production?).additional_data['allowed_instance_limit'].to_i).to eq(3)
      expect($redis_others.get(key).to_i).to eq(2)

      instance1.enqueue_soft_delete
      instance2.enqueue_soft_delete
      expect(Account.current.cloned_instances.scheduled_for_deletion.map(&:id).sort).to eq([instance1.id, instance2.id])
      InstanceManagement::Pricing.new.send(:dequeue_deletion_job, 2)
      expect(Account.current.cloned_instances.scheduled_for_deletion.count).to eq(0)

      $redis_others.set(key, 3)
      InstanceManagement::Pricing.new.send(:soft_delete_excess_accounts)
      begin
        InstanceManagement::Pricing.new.send(:update_additional_data, :test, 2)
      rescue => e
        expect(e.message).to eq("undefined method '<' for nil")
      end
    end

    it 'should validate banner cases' do
      key = format(Redis::RedisKeys::IM_CLONE_LIMIT, account_id: Account.current.id)
      $redis_others.del(key)
      subscription = Account.current.subscription
      addon = { quantity: 1 }
      options = { operation: 'addition' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect($redis_others.get(key).to_i).to eq(2)

      FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      instance2 = FactoryBot.create(:cloned_instance, cloned_account_id: FactoryBot.generate(:instance_management_unique_cloned_account_id))
      instance2.enqueue_soft_delete

      obj = Object.new.extend(Itil::Banner)
      allow(obj).to(receive(:current_account).and_return(Account.current))
      allow_any_instance_of(Account).to(receive(:current_instance).and_return(Account.current.cloned_instance.reload))
      obj.send(:check_sandbox_scheduled_deletion_message)

      prod_instance = Account.current.cloned_instances.detect(&:production?)
      additional_data = prod_instance.additional_data
      updated_data = additional_data.dup
      updated_data['scheduled_for_deletion'] = true
      prod_instance.update_column(:additional_data, updated_data)
      allow_any_instance_of(Account).to(receive(:current_instance).and_return(Account.current.cloned_instance.reload))
      obj.send(:check_sandbox_scheduled_deletion_message)
      prod_instance.update(additional_data: additional_data)

      prod_instance.reload
      additional_data = prod_instance.additional_data
      prod_instance.update(additional_data: nil)
      allow_any_instance_of(Account).to(receive(:current_instance).and_return(Account.current.cloned_instance.reload))
      obj.send(:check_sandbox_scheduled_deletion_message)
      prod_instance.update(additional_data: additional_data)

      prod_instance.reload
      additional_data = prod_instance.additional_data
      updated_data = additional_data.dup
      updated_data['scheduled_for_deletion'] = true
      prod_instance.update(additional_data: updated_data)
      allow_any_instance_of(Account).to(receive(:current_instance).and_return(Account.current.cloned_instance.reload))
      allow_any_instance_of(InstanceManagement::ClonedInstance).to(receive(:production?).and_return(false))
      obj.send(:check_sandbox_scheduled_deletion_message)

      allow_any_instance_of(Account).to(receive(:instance_management_enabled?).and_return(true))
      allow_any_instance_of(User).to(receive(:agent?).and_return(true))
      allow_any_instance_of(Account).to(receive(:cloned_account?).and_return(true))
      allow(obj).to(receive(:is_assumed_user?).and_return(false))
      allow(obj).to(receive(:show_payment_banner).and_return(false))
      allow(obj).to(receive(:show_freddy_banner).and_return(false))
      obj.send(:list_banners)
      allow_any_instance_of(Account).to(receive(:cloned_account?).and_return(false))
      obj.send(:list_banners)
      expect(response).to have_http_status(:ok)
    end

    it 'should increment the limit to the args passed if the redis key already set and should return nil if the limit reached' do
      key = format(Redis::RedisKeys::IM_CLONE_LIMIT, account_id: Account.current.id)
      $redis_others.del(key)
      subscription = Account.current.subscription
      addon = { quantity: 1 }
      options = { operation: 'addition' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect($redis_others.get(key).to_i).to eq(2)

      addon = { quantity: 2 }
      options = { operation: 'updated' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect($redis_others.get(key).to_i).to eq(3) # increment 1

      addon = { quantity: 3 }
      options = { operation: 'updated' }
      Billing::Handler::Addons::Sandbox.call(addon: addon, subscription: subscription, options: options)
      expect($redis_others.get(key).to_i).to eq(3) # cannot increment since the limit is reached
    ensure
      $redis_others.del(key)
    end
  end
end
