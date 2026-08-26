# frozen_string_literal: true
require_relative '../spec_helper'

describe Software::SaasAppUserProcessor do
  include Cmdb::CmdbTestHelper
  include Cmdb::RedisClearHelper
  include Software::ApplicationsTestHelper

  it 'should create saas app user by name' do
    Sidekiq::Testing.inline! do
      app = create_application
      user_email = Faker::Internet.email
      app_user_args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application_user', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_user_payload = { application_users:[ {source:'zoom', user_email: user_email} ], application_id: app.id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      user = Account.current.users.find_by_email(user_email)
      app_user = app.application_users.where('user_id = ?', user.id).first
      expect(app_user.user_id).to be_eql(user.id)
    end
  end

  it 'should not update saas app user updated_at with in an hour interval' do
    Sidekiq::Testing.inline! do
      app = create_application
      user_email = Faker::Internet.email
      app_user_args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application_user', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_user_payload = { application_users:[ {source:'zoom', user_email: user_email} ], application_id: app.id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      updated_app_user_payload = { application_users:[ {source:'zoom', user_email: user_email} ], application_id: app.id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      user = Account.current.users.find_by_email(user_email)
      app_user = app.application_users.where('user_id = ?', user.id).first
      expect(app_user.reload.updated_at).to be_eql(app_user.reload.created_at)
    end
  end

  it 'should update saas app user after conditional fd_lock is enabled' do
    Sidekiq::Testing.inline! do
      app = create_application
      user_email = Faker::Internet.email
      app_user_args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application_user', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_user_payload = { application_users:[ {source:'zoom', user_email: user_email} ], application_id: app.id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      Account.current.enable_fd_lock_mode!
      redis_connection = BaseRedis.connection.redis
      allow_any_instance_of(BaseRedis).to receive_message_chain(:connection, :redis).and_return(redis_connection)
      allow_any_instance_of(FdLock::Lock).to receive(:grab_lock).and_return('lock_key')
      allow_any_instance_of(FdLock::Lock).to receive(:release_lock).and_return(nil)
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      user = Account.current.users.find_by(email: user_email)
      app_user = app.application_users.where('user_id = ?', user.id).first
      time = Time.now.utc - 2.hours
      app_user.update(updated_at: time, created_at: time)
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      expect(app_user.reload.updated_at).not_to be_eql(app_user.reload.created_at)
      Account.current.clear_fd_lock_mode!
    end
  end

  it 'should update saas app user updated_at if interval > 1 hour' do
    Sidekiq::Testing.inline! do
      app = create_application
      user_email = Faker::Internet.email
      app_user_args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application_user', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_user_payload = { application_users:[ {source:'zoom', user_email: user_email} ], application_id: app.id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      user = Account.current.users.find_by_email(user_email)
      app_user = app.application_users.where('user_id = ?', user.id).first
      time = Time.now.utc - 2.hours
      app_user.update({ updated_at: time, created_at: time })
      updated_app_user_payload = { application_users:[ {source:'zoom', user_email: user_email} ], application_id: app.id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      expect(app_user.reload.updated_at).not_to be_eql(app_user.reload.created_at)
    end
  end

  it 'should not create saas app user duplicate entry' do
    Sidekiq::Testing.inline! do
      app = create_application
      user_email = Faker::Internet.email
      app_user_args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application_user', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_user_payload = { application_users:[ {source:'zoom', user_email: user_email} ], application_id: app.id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      allow_any_instance_of(UserCreateService).to(receive(:call).and_return(nil))
      allow_any_instance_of(Software::SaasAppUserDataProcessor).to(receive(:build_error_response).and_return([{ message: 'Email already taken', code: :email }]))
      allow_any_instance_of(Software::SaasAppUserDataProcessor).to receive(:build_error_response).with(any_args).and_return([{ message: 'Email already taken', code: :email }])
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      user = Account.current.users.find_by(email: user_email)
      expect(user).to be_nil
    end
  end

  it 'should not create saas app user duplicate entry with multiple errors' do
    Sidekiq::Testing.inline! do
      app = create_application
      user_email = Faker::Internet.email
      app_user_args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application_user', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_user_payload = { application_users:[ {source:'zoom', user_email: user_email} ], application_id: app.id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      allow_any_instance_of(UserCreateService).to(receive(:call).and_return(nil))
      allow_any_instance_of(Software::SaasAppUserDataProcessor).to(receive(:build_error_response).and_return([{ message: 'Email already taken', code: :email }]))
      allow_any_instance_of(Software::SaasAppUserDataProcessor).to receive(:build_error_response).with(any_args).and_return([{ message: 'Email already taken', code: :email }, { message: 'Name already taken', code: :name }])
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      user = Account.current.users.find_by(email: user_email)
      expect(user).to be_nil
    end
  end

  it 'should captured unexpected error while processing saas app user and retry' do
    Sidekiq::Testing.inline! do
      app = create_application
      user_email = Faker::Internet.email
      app_user_args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application_user', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_user_payload = { application_users:[ {source:'zoom', user_email: user_email}  ], application_id: app.id, payload_type: 'application_user' }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      allow_any_instance_of(Software::SaasAppUserDataProcessor).to receive(:set_failure).with(any_args).and_return(nil)
      allow_any_instance_of(Software::SaasAppUserDataProcessor).to receive(:process_payload).and_raise(StandardError)
      allow(Rails.logger).to receive(:error)
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      expect(Rails.logger).to have_received(:error).exactly(4).times
    end
  end

  it 'should captured ActiveRecord RecordNotFound error while processing saas app user and retry' do
    Sidekiq::Testing.inline! do
      app = create_application
      user_email = Faker::Internet.email
      app_user_args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application_user', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_user_payload = { application_users:[ {source:'zoom', user_email: user_email}  ], applications_id: app.id, payload_type: 'application_user',  }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      allow_any_instance_of(Software::SaasAppUserDataProcessor).to receive(:set_failure).with(any_args).and_return(nil)
      allow_any_instance_of(Software::SaasAppUserDataProcessor).to receive(:process_payload).and_raise(ActiveRecord::RecordNotFound)
      allow(Rails.logger).to receive(:error)
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      expect(Rails.logger).to have_received(:error)
    end
  end

  it 'should create saas app user after conditional fd_lock is enabled' do
    Sidekiq::Testing.inline! do
      app = create_application
      user_email = Faker::Internet.email
      app_user_args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application_user', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_user_payload = { application_users:[ {source:'zoom', user_email: user_email} ], application_id: app.id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      Account.current.enable_fd_lock_mode!
      redis_connection = BaseRedis.connection.redis
      allow_any_instance_of(BaseRedis).to receive_message_chain(:connection, :redis).and_return(redis_connection)
      allow_any_instance_of(FdLock::Lock).to receive(:grab_lock).and_return('lock_key')
      allow_any_instance_of(FdLock::Lock).to receive(:release_lock).and_return(nil)
      allow_any_instance_of(UserEmail).to receive(:find_by).with(user_email).and_return(nil)
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      user = Account.current.users.find_by(email: user_email)
      app_user = app.application_users.where('user_id = ?', user.id).first
      expect(app_user.user_id).to be_eql(user.id)
      Account.current.clear_fd_lock_mode!
    end
  end

  it 'should not create saas app user after conditional fd_lock is enabled' do
    Sidekiq::Testing.inline! do
      app = create_application
      user_email = Faker::Internet.email
      app_user_args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application_user', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_user_payload = { application_users:[ {source:'zoom', user_email: user_email} ], application_id: app.id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      Account.current.enable_fd_lock_mode!
      redis_connection = BaseRedis.connection.redis
      allow_any_instance_of(BaseRedis).to receive_message_chain(:connection, :redis).and_return(redis_connection)
      allow_any_instance_of(FdLock::Lock).to receive(:grab_lock).and_return('lock_key')
      allow_any_instance_of(FdLock::Lock).to receive(:release_lock).and_return(nil)
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      user = Account.current.users.find_by(email: user_email)
      allow(UserEmail).to receive(:where).with(email: [user_email]).and_return(UserEmail.none)
      allow_any_instance_of(UserEmail).to receive(:find_by).with(email: user_email).and_return(double('UserEmail', user_id: user.id))
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      app_user = app.application_users.where('user_id = ?', user.id).first
      expect(app_user.user_id).to be_eql(user.id)
      Account.current.clear_fd_lock_mode!
    end
  end

  it 'should captured duplication error while processing saas app user action' do
    Sidekiq::Testing.inline! do
      app = create_application
      user_email = Faker::Internet.email
      app_user_args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application_user', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_user_payload = { application_users:[ {source:'zoom', user_email: user_email} ], application_id: app.id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_user_payload))
      allow_any_instance_of(UserCreateService).to(receive(:call).and_return(nil))
      allow_any_instance_of(Software::SaasAppUserDataProcessor).to(receive(:duplication_error?).and_return(true))
      allow_any_instance_of(Software::SaasAppUserDataProcessor).to(receive(:build_error_response).and_return([{ message: 'Email already taken', code: :email }]))
      allow(Rails.logger).to receive(:error)
      Software::SaasAppUserDataProcessor.new.perform(app_user_args)
      expect(Rails.logger).to have_received(:error)
    end
  end
end
