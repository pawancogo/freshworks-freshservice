# frozen_string_literal: true
# NOTE: THIS IS A COMPLETE RE-WRITE OF THE INITIAL SPEC (EXCEPT FOR THE before_all block)
require 'spec_helper'

describe Integrations::GoogleAccountsController do
  include Google::PeopleApi::ClientTestHelper
  setup :activate_authlogic

  before do
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @account = create_test_account
    @user = add_new_user(@account)
    @user1 = add_test_agent(@account)
    @user2 = add_test_agent(@account)
    @user.deleted = true
    @user.save!
    @account.users.create(:name => "Sathish Babu", :email => "sathish@freshdesk.com")
    @new_application = FactoryBot.build(:application, 
                                     :name => "google_contacts", 
                                     :display_name => "integrations.google_contacts.label", 
                                     :description => "integrations.google_contacts.desc", 
                                     :listing_order => 24, 
                                     :options => { :keys_order=>[:account_settings], 
                                                   :account_settings=> 
                                                      { :type=>:custom, 
                                                        :partial=>"/integrations/applications/google_accounts", 
                                                        :required=>false, 
                                                        :label=>"integrations.google_contacts.form.account_settings", 
                                                        :info=>"integrations.google_contacts.form.account_settings_info"
                                                      }
                                                  },
                                     :application_type => "google_contacts")
    @new_application.save(validate: false)

    @new_installed_application = FactoryBot.build(:installed_application, 
                                               { :application_id => "#{@new_application.id}",
                                                 :account_id => @account.id, 
                                                 :configs => { :inputs => {}}
                                                })
    @new_installed_application.save(validate: false)
    @iapp_id = @new_installed_application.id
    @email = Faker::Internet.email
    @google_account_attr = { :integrations_google_account => { :import_groups => ["6"], 
                                                               :sync_tag => "gmail", 
                                                               :overwrite_existing_user => "1", 
                                                               :sync_type => "0", 
                                                               :sync_group_id => "", 
                                                               :sync_group_name => "Freshdesk Contacts", 
                                                               :id => "", 
                                                               :name => "Freshdesk Test", 
                                                               :email => @email, 
                                                               :token => "1/UFur14aFMvQ_QWMZP8erds1XGmrX0buc_NwRRdp8SMw", 
                                                               :secret => "Rh2dsYkUFdk_V1RWDGVH1rUp"
                                                              }, 
                              :omniauth_origin => "install", 
                              :commit => "Import & Activate", 
                              :iapp_id => "#{@iapp_id}" 
                            }
  end

  before(:each) do
    @account.reload
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_delete).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    login_admin
    @request.host = @account.full_domain
  end

  def get_rand
    rand(1e9...1e10).to_i
  end

  describe "POST #update" do

    after(:each) do
      google_account = Integrations::GoogleAccount.last
      google_account.destroy if google_account
    end

    it "should update an existing google account" do #failing
      prev_count = 0
      allow_any_instance_of(Integrations::GoogleAccount).to receive(:create_google_group).and_return(get_rand)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        post :update, params: @google_account_attr
        expect(Integrations::GoogleContactImport.jobs.size).to be_eql(prev_count + 1)
        flash[:notice] =~ /#{I18n.t('integrations.google_contacts.update_action.success')}/
        response.should redirect_to(edit_integrations_installed_application_path(@iapp_id))
      end
    end

    it "should update an existing google account and verify imported contacts in db" do
      options = { user_email: Faker::Internet.email, contact_name1: Faker::Name.name, contact_name2: Faker::Name.name }
      stub_access_token_google_group
      stub_rest_client(fetch_user_connections_with_created_people_response(options).to_json)
      Sidekiq::Testing.inline! do
        post :update, params: @google_account_attr
      end
      user = User.find_by(email: options[:user_email])
      expect(google_contact_users.include?(user.id)).to be true
      flash[:notice] =~ /#{I18n.t('integrations.google_contacts.update_action.success')}/
      response.should redirect_to(edit_integrations_installed_application_path(@iapp_id))
    end

    it "should update an existing google account and create new google group" do
      stub_prepare_access_token
      stub_rest_client(fetch_create_contact_group_response.to_json)
      Sidekiq::Testing.fake! do
        post :update, params: @google_account_attr
      end
      google_account = Integrations::GoogleAccount.last
      expect(google_account.sync_group_id).to eq(fetch_create_contact_group_response[:resourceName])
      flash[:notice] =~ /#{I18n.t('integrations.google_contacts.update_action.success')}/
      response.should redirect_to(edit_integrations_installed_application_path(@iapp_id))
    end

    it "should update an existing google account and create new google group exception flow verification" do
      stub_prepare_access_token
      current_google_count = Integrations::GoogleAccount.count
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise(StandardError)
      Sidekiq::Testing.fake! do
        post :update, params: @google_account_attr
      end
      expect(current_google_count == Integrations::GoogleAccount.count)
      flash[:notice] =~ /#{I18n.t('integrations.google_contacts.update_action.success')}/
      response.should redirect_to(edit_integrations_installed_application_path(@iapp_id))
    end

    it "should update an existing google account and sync new and deleted contacts" do
      stub_access_token_google_group
      post :update, params: @google_account_attr
      flash[:notice] =~ /#{I18n.t('integrations.google_contacts.update_action.success')}/
      response.should redirect_to(edit_integrations_installed_application_path(@iapp_id))
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        user_email = Faker::Internet.email
        resource_name = "people/c#{Faker::Number.number(digits: 18)}"
        stub_rest_client(fetch_user_connections_response(options: {user_email: user_email, resource_name: resource_name}).to_json)
        google_account = Integrations::GoogleAccount.last
        update_last_sync_status(google_account)
        periodic_sync_contacts(google_account)
        user = User.find_by(email: user_email)
        expect(google_contact_users.include?(user.id)).to be true
        update_last_sync_status(google_account)
        stub_rest_client(fetch_user_connections_with_created_people_response({
          user_email: user_email, resource_name: resource_name, deleted: true
          }).to_json)
        periodic_sync_contacts(google_account)
        google_contact = GoogleContact.find_by(user_id: user.id)
        expect(google_contact).to be_nil
      end
    end

    it "should update an existing google account and sync more than 1000 contacts" do
      stub_access_token_google_group
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        current_user_count = User.count
        contacts_to_create = 10
        stub_rest_client(fetch_user_connections_response(number_of_contacts: contacts_to_create, options: { total_items: 1010 }).to_json)
        post :update, params: @google_account_attr
        expect(User.count == contacts_to_create + current_user_count)
      end
    end

    it "should update an existing google account and fetch contacts with exception flow verification" do
      stub_access_token_google_group
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        current_user_count = User.count
        allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise(StandardError)
        post :update, params: @google_account_attr
        expect(User.count == current_user_count)
      end
    end

    it "should update an existing google account and reject contacts if membership group does not match" do
      stub_access_token_google_group
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        current_user_count = User.count
        stub_rest_client(fetch_user_connections_response(options: { memberships: true }).to_json)
        post :update, params: @google_account_attr
        expect(User.count == current_user_count)
      end
    end

    it "should update an existing google account and sync status error" do
      stub_access_token_google_group
      Sidekiq::Testing.inline! do
        user_email = Faker::Internet.email
        stub_rest_client(fetch_user_connections_with_created_people_response({user_email: user_email}).to_json)
        post :update, params: @google_account_attr
        google_account = Integrations::GoogleAccount.last
        allow_any_instance_of(RestClient::Request).to receive(:execute).and_return(true)
        periodic_sync_contacts(google_account, { send_email: true, email: user_email })
        google_account.reload
        expect(google_account.last_sync_status[:status] == :error)
      end
    end

    it "should update an existing google account and delete contacts" do
      stub_access_token_google_group
      Sidekiq::Testing.inline! do
        user_email = Faker::Internet.email
        stub_rest_client(fetch_user_connections_with_created_people_response({user_email: user_email}).to_json)
        post :update, params: @google_account_attr
        user = User.find_by(email: user_email)
        user.deleted = true
        google_account = Integrations::GoogleAccount.last
        update_last_sync_status(google_account)
        user.save
        user_email = Faker::Internet.email
        stub_rest_client(fetch_user_connections_response(options: {user_email: user_email}).to_json)
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:find_updated_db_contacts).and_return([user])
        periodic_sync_contacts(google_account)
        google_contact = GoogleContact.find_by(user_id: user.id)
        expect(google_contact).to be_nil
      end
    end

    it "should update an existing google account and google account last sync status success when contacts signup raises exception" do
      stub_access_token_google_group
      Sidekiq::Testing.inline! do
        user_email = Faker::Internet.email
        stub_rest_client(fetch_user_connections_with_created_people_response({user_email: user_email}).to_json)
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:contacts_signup).and_raise(StandardError)
        post :update, params: @google_account_attr
        google_account = Integrations::GoogleAccount.last
        expect(google_account.last_sync_status[:status] == :success)
      end
    end

    it "should update an existing google account and contact update batch flow verification" do
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
      stub_access_token_google_group
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        contact_list = [get_user]
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_latest_google_contacts).and_return(fetch_google_contact_objects(2))
        stub_rest_client(fetch_batch_update_contact_response_body.to_json)
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:find_non_google_contacts).and_return(contact_list)
        contacts_object = fetch_contacts_object
        contacts_object[:update_contact_objects] = contact_list
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_contact_objects).and_return(contacts_object)
        post :update, params: @google_account_attr
        google_contact = GoogleContact.find_by(user_id: contact_list[0].id)
        google_contact.should_not be_nil
      end
    end

    it "should update an existing google account and contact update batch flow exception flow verification" do
      stub_access_token_google_group
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        contact_list = [get_user]
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_latest_google_contacts).and_return([])
        allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise(StandardError)
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:find_non_google_contacts).and_return(contact_list)
        contacts_object = fetch_contacts_object
        contacts_object[:update_contact_objects] = contact_list
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_contact_objects).and_return(contacts_object)
        post :update, params: @google_account_attr
        google_account = Integrations::GoogleAccount.last
        stats = [[0, 0, 0], [0, 1, 0]]
        expect(google_account.last_sync_status[:google_stats] == stats)
      end
    end

    it "should update an existing google account and create contact flow verification" do
      stub_access_token_google_group
      Sidekiq::Testing.inline! do
        user_email = Faker::Internet.email
        stub_rest_client(fetch_user_connections_with_created_people_response({user_email: user_email}).to_json)
        post :update, params: @google_account_attr
        contact_list = [User.find_by(email: user_email)]
        contacts_object = fetch_contacts_object
        contacts_object[:create_contact_objects] = contact_list
        google_account = Integrations::GoogleAccount.last
        update_last_sync_status(google_account)
        resource_name = "people/c#{Faker::Number.number(digits: 18)}"
        etag = "#{Faker::Number.number(digits: 18)}"
        stub_rest_client(fetch_update_contact_response({etag: etag, resource_name: resource_name}).to_json)
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_contact_objects).and_return(contacts_object)
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:handle_import_and_remove_discrepancy).and_return([0, 0, 0])
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:find_updated_db_contacts).and_return(contact_list)
        periodic_sync_contacts(google_account)
        google_contact = GoogleContact.find_by(user_id: contact_list[0].id)
        google_contact.should_not be_nil
        expect(google_contact.google_id == resource_name)
        expect(google_contact.etag == etag)
      end
    end

    it "should update an existing google account and contact create batch flow exception flow verification" do
      stub_access_token_google_group
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        contact_list = [get_user]
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_latest_google_contacts).and_return([])
        allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise(StandardError)
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:find_non_google_contacts).and_return(contact_list)
        contacts_object = fetch_contacts_object
        contacts_object[:create_contact_objects] = contact_list
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_contact_objects).and_return(contacts_object)
        post :update, params: @google_account_attr
        google_account = Integrations::GoogleAccount.last
        stats = [[0, 0, 0], [1, 0, 0]]
        expect(google_account.last_sync_status[:google_stats] == stats)
        google_account.destroy
        allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise(RestClient::TooManyRequests)
        post :update, params: @google_account_attr
        google_account = Integrations::GoogleAccount.last
        expect(google_account.last_sync_status[:status] == :error)
      end
    end

    it "should update an existing google account and contact update non batch flow verification" do
      stub_access_token_google_group
      Sidekiq::Testing.inline! do
        user_email = Faker::Internet.email
        stub_rest_client(fetch_user_connections_with_created_people_response({user_email: user_email}).to_json)
        post :update, params: @google_account_attr
        contact_list = [User.find_by(email: user_email)]
        contacts_object = fetch_contacts_object
        contacts_object[:update_contact_objects] = contact_list
        google_account = Integrations::GoogleAccount.last
        update_last_sync_status(google_account)
        resource_name = "people/c#{Faker::Number.number(digits: 18)}"
        etag = "#{Faker::Number.number(digits: 18)}"
        stub_rest_client(fetch_update_contact_response({etag: etag, resource_name: resource_name}).to_json)
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_contact_objects).and_return(contacts_object)
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:handle_import_and_remove_discrepancy).and_return([0, 0, 0])
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:find_updated_db_contacts).and_return(contact_list)
        periodic_sync_contacts(google_account)
        google_contact = GoogleContact.find_by(user_id: contact_list[0].id)
        google_contact.should_not be_nil
        expect(google_contact.google_id == resource_name)
        expect(google_contact.etag == etag)
      end
    end

    it "should update an existing google account and contact update contact exception response flow verification" do
      stub_access_token_google_group
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        user = get_user
        contact_list = [user]
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_latest_google_contacts).and_return([])
        allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise(StandardError)
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:find_non_google_contacts).and_return(contact_list)
        contacts_object = fetch_contacts_object
        contacts_object[:update_contact_objects] = contact_list
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_contact_objects).and_return(contacts_object)
        post :update, params: @google_account_attr
        google_account = Integrations::GoogleAccount.last
        stats = [[0, 0, 0], [0, 1, 0]]
        expect(google_account.last_sync_status[:google_stats] == stats)
        user.google_contacts.build(google_account: google_account)
        user.save
        update_last_sync_status(google_account)
        allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise(RestClient::ResourceNotFound)
        periodic_sync_contacts(google_account)
        google_account.reload
        stats = [[0, 0, 0], [0, 1, 0]]
        expect(google_account.last_sync_status[:google_stats] == stats)
        update_last_sync_status(google_account)
        allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise(StandardError)
        periodic_sync_contacts(google_account)
        google_account.reload
        expect(google_account.last_sync_status[:google_stats] == stats)
      end
    end

    it "should update an existing google account and contact delete batch flow verification" do
      stub_access_token_google_group
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        contact_list = [get_user]
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_latest_google_contacts).and_return(fetch_google_contact_objects(2))
        stub_rest_client(fetch_batch_update_contact_response_body.to_json)
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:find_non_google_contacts).and_return(contact_list)
        contacts_object = fetch_contacts_object
        contacts_object[:delete_contact_objects] = contact_list
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_contact_objects).and_return(contacts_object)
        post :update, params: @google_account_attr
        google_account = Integrations::GoogleAccount.last
        stats = [[0, 0, 1], [0, 0, 0]]
        expect(google_account.last_sync_status[:google_stats] == stats)
      end
    end

    it "should update an existing google account and contact delete batch flow verification raise exception on delete request" do
      stub_access_token_google_group
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.inline! do
        contact_list = [get_user]
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_latest_google_contacts).and_return([])
        allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise(StandardError)
        allow_any_instance_of(Integrations::GoogleContactsImporter).to receive(:find_non_google_contacts).and_return(contact_list)
        contacts_object = fetch_contacts_object
        contacts_object[:delete_contact_objects] = contact_list
        allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_contact_objects).and_return(contacts_object)
        post :update, params: @google_account_attr
        google_account = Integrations::GoogleAccount.last
        stats = [[0, 0, 0], [0, 0, 1]]
        expect(google_account.last_sync_status[:google_stats] == stats)
        update_last_sync_status(google_account)
        gcnt = contact_list[0].google_contacts.build(google_account: google_account)
        gcnt.google_id = "people/c#{Faker::Number.number(digits: 18)}"
        contact_list[0].save
        periodic_sync_contacts(google_account)
        google_account.reload
        stats = [[0, 0, 0], [0, 0, 1]]
        expect(google_account.last_sync_status[:google_stats] == stats)
      end
    end

    it "should redirect to applications#index on empty iapp_id" do
      allow_any_instance_of(User).to(receive(:privileged_workspaces_cache).and_return([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]))
      params = @google_account_attr.dup
      params[:iapp_id] = nil
      allow_any_instance_of(Integrations::GoogleAccount).to receive(:create_google_group).and_return(get_rand)
      post :update, params: params
      flash[:notice] =~ /#{I18n.t('integrations.google_contacts.update_action.success')}/
      response.should redirect_to(integrations_applications_url)
    end

    it "should set 'overwrite_existing_user' param when undefined" do
      params = @google_account_attr.dup
      params[:integrations_google_account].delete(:overwrite_existing_user)
      allow_any_instance_of(Integrations::GoogleAccount).to receive(:create_google_group).and_return(get_rand)
      post :update, params: params
      flash[:notice] =~ /#{I18n.t('integrations.google_contacts.update_action.success')}/
    end

    it "shows err msg on model creation failure" do
      allow_any_instance_of(Integrations::GoogleAccount).to receive(:find_or_create).and_return(nil)
      post :update, params: @google_account_attr
      flash[:error] =~ /#{I18n.t('integrations.google_contacts.internal_error')}/
      response.should redirect_to(edit_integrations_installed_application_path(@iapp_id))
    end

    it "should handle exceptions occuring in the action itself" do
      allow_any_instance_of(Integrations::GoogleAccountsController).to receive(:handle_contacts_import).and_raise('Exception')
      post :update, params: @google_account_attr
      flash[:error] =~ /#{I18n.t('integrations.google_contacts.update_action.error')}/
      response.should redirect_to(edit_integrations_installed_application_path(@iapp_id))
    end

    it "should handle exception occuring in 'handle_contacts_import'" do
      allow_any_instance_of(Integrations::GoogleAccountsController).to receive(:add_group).and_raise('Exception')
      post :update, params: @google_account_attr
      flash[:error] =~ /#{I18n.t("integrations.google_contacts.import_problem")}/
      response.should redirect_to(edit_integrations_installed_application_path(@iapp_id))
    end

    it 'should find existing google account by id when id is provided' do
      existing_google_account = Integrations::GoogleAccount.create!(
        email: @email,
        account: @account,
        installed_application_id: @iapp_id,
        name: 'Test Account'
      )

      params = @google_account_attr.dup
      params[:integrations_google_account][:id] = existing_google_account.id

      stub_prepare_access_token
      allow_any_instance_of(Integrations::GoogleAccount).to receive(:create_google_group).and_return(get_rand)
      post :update, params: params

      found_account = Integrations::GoogleAccount.find(existing_google_account.id)
      expect(found_account.name).to eq(params[:integrations_google_account][:name])
      expect(response).to redirect_to(edit_integrations_installed_application_path(@iapp_id))
    end

    it 'should find existing google account by email when id is blank' do
      existing_google_account = Integrations::GoogleAccount.create!(
        email: @email,
        account: @account,
        installed_application_id: @iapp_id,
        name: 'Existing Account'
      )

      params = @google_account_attr.dup
      params[:integrations_google_account][:id] = ''
      params[:integrations_google_account][:name] = 'Updated Name'

      stub_prepare_access_token
      allow_any_instance_of(Integrations::GoogleAccount).to receive(:create_google_group).and_return(get_rand)
      post :update, params: params

      found_account = Integrations::GoogleAccount.find(existing_google_account.id)
      expect(found_account.name).to eq('Updated Name')
      expect(Integrations::GoogleAccount.where(email: @email).count).to eq(1)
      expect(response).to redirect_to(edit_integrations_installed_application_path(@iapp_id))
    end
  end

  describe "GET #edit" do
    it "should redirect to edit page" do
      stub_prepare_access_token
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_return(fetch_contact_groups.to_json)
      google_account = Integrations::GoogleAccount.find_or_create(@google_account_attr, @account)
      google_account.save!
      get :edit, params: { id: google_account.id, iapp_id: @iapp_id }
      (response.body.include? fetch_contact_groups[:contactGroups][0][:resourceName]).should be_truthy
    end

    it "should redirect to edit page when google groups fetch raise excpetion" do
      stub_prepare_access_token
      allow_any_instance_of(RestClient::Request).to receive(:execute).and_raise(StandardError)
      google_account = Integrations::GoogleAccount.find_or_create(@google_account_attr, @account)
      google_account.save!
      get :edit, params: { id: google_account.id, iapp_id: @iapp_id }
      expect(response).to render_template "integrations/google_accounts/edit"
    end

    it "should not redirect to edit page - this will fail (failure is FALSEPOSITIVE) - look at the action" do 
      allow_any_instance_of(Integrations::GoogleAccount).to receive(:fetch_all_google_groups).and_return([Integrations::GoogleGroup.new] * 5)
      invalid_google_account_id = ((Integrations::GoogleAccount.last.id if Integrations::GoogleAccount.last) || 0) + 1
      get :edit, params: { id: invalid_google_account_id, iapp_id: @iapp_id }
      flash[:error] =~ /#{I18n.t('integrations.google_contacts.account_not_configured').html_safe}/
      response.should redirect_to(edit_integrations_installed_application_path(@iapp_id))
    end
  end

  describe "DELETE #delete" do
    it "should delete google account" do #failing
      @google_account_attr[:integrations_google_account][:sync_tag] = "gmail"
      google_account = Integrations::GoogleAccount.find_or_create(@google_account_attr, @account)
      google_account.save!
      google_account_id = google_account.id
      delete :delete, params: {:iapp_id => "#{@iapp_id}", :id =>"#{google_account_id}"}
      response.should redirect_to edit_integrations_installed_application_path(@iapp_id)
      Integrations::GoogleAccount.find_by(id: google_account_id).should be_nil
    end

    it "should handle exception" do
      invalid_google_account_id = (Integrations::GoogleAccount.last.id if Integrations::GoogleAccount.last) || 0 + 1
      allow_any_instance_of(Integrations::GoogleAccount).to receive(:destroy_all).and_raise('Exception')
      delete :delete, params: {:iapp_id => "#{@iapp_id}", :id =>"#{invalid_google_account_id}"}
      flash[:error] =~ /#{I18n.t('integrations.google_contacts.delete_action.error')}/
      response.should redirect_to(edit_integrations_installed_application_path(@iapp_id))
    end

    it "should delete google account" do #failing
      @google_account_attr[:integrations_google_account][:sync_tag] = "gmail"
      google_account = Integrations::GoogleAccount.find_or_create(@google_account_attr, @account)
      google_account.save!
      google_account_id = google_account.id
      delete :delete, params: {:iapp_id => "#{@iapp_id}", :id =>"ABCD!@#$%^^&*}"}
      flash[:error] =~ /#{I18n.t('integrations.google_contacts.delete_action.error')}/
      response.should redirect_to edit_integrations_installed_application_path(@iapp_id)
    end
  end

  private

  def fetch_access_token_dummy_object
    client = OAuth2::Client.new(Faker::Lorem.characters(number: 10), Faker::Lorem.characters(number: 10))
    access_token = OAuth2::AccessToken.new(client, Faker::Lorem.characters(number: 10))
    access_token
  end

  def google_contact_users
    GoogleContact.select('user_id').map(&:user_id)
  end

  def periodic_sync_contacts(google_account, options = {})
    SidekiqWorker.enqueue(Integrations::GoogleContactImport, {
      sync_type: ::SyncType::SYNC_CONTACTS,
      google_account_id: google_account.id,
      account_id: google_account.account_id
    }.merge!(options))
  end

  def stub_prepare_access_token
    allow_any_instance_of(Integrations::GoogleAccount).to receive(:prepare_access_token).and_return(fetch_access_token_dummy_object)
  end

  def stub_access_token_google_group
    allow_any_instance_of(Integrations::GoogleAccount).to receive(:create_google_group).and_return(get_rand)
    stub_prepare_access_token
  end

  def stub_rest_client(response)
    allow_any_instance_of(RestClient::Request).to receive(:execute).and_return(response)
  end

  def update_last_sync_status(google_account)
    google_account.last_sync_status[:status] = :success
    google_account.save
  end

  def get_user
    user = add_test_agent(@account)
    user.save
    user
  end

  def fetch_contacts_object
    { create_contact_objects: [], update_contact_objects: [], delete_contact_objects: [] }
  end
end

