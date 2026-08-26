# frozen_string_literal: true

require 'spec_helper'

RSpec.describe InstanceManagement::ManageConfigurationWorker do

  before do
    @account = create_test_account
    allow(ActsAsTenant).to receive(:current_tenant=)
    password = Faker::Internet.password(min_length: 8, max_length: 10)
    @user = AdminUser.new({ name: Faker::Name.first_name,
                            email: 'sample_admin_user@freshworks.com',
                            role: AdminUser::ADMIN_ROLES_KEYS_BY_NAME['Root User'],
                            password: "#{password}$Abi2",
                            password_confirmation: "#{password}$Abi2"
                          })
    @user.active = true
    @user.save!
    subscription = @account.subscription
    subscription.set_billing_params('USD')
    subscription.save
    allow_any_instance_of(InstanceManagement::ManageConfigurationWorker).to receive(:safe_send)
    allow(Rails.logger).to receive(:info)
  end

  describe '#perform' do
    context 'when instance_management_feature_enabled? is true' do
      it 'sets current_tenant and calls safe_send with the appropriate action' do
        expect(@account).to receive(:instance_management_feature_enabled?).and_return(true)
        expect(ActsAsTenant).to receive(:current_tenant=).with(account)
        args = {
          model_field: {
            article_creator_email: 'article_creator_email', article_status: 'article_status', article_title: 'article_title',
            article_type: 'article_type', attachment_password: 'attachment_password',
            attachment_username: 'attachment_username', attachments_url: 'attachments_url', category_name: 'category_name',
            folder_name: 'folder_name', article_description: 'article_description', article_id: 'Article id'
          },
          admin_user_id: @user.id,
          type_of_import: 'solution',
          attachment_limit: nil,
          username: 'abishek.srinivasann@freshworks.com',
          password: 'test1234'
        }
        expect_any_instance_of(InstanceManagement::ManageConfigurationWorker).to receive(:safe_send).with('_config', args)
        subject.perform(args)
        expect(Rails.logger).to have_received(:info).with('IM_CLONE Instance Configuration completed')
      end
    end

    context 'when instance_management_feature_enabled? is false' do
      it 'does not set current_tenant or call safe_send' do
        allow(@account).to receive(:current).and_return(instance_double('Account', instance_management_feature_enabled?: false))
        expect(ActsAsTenant).not_to receive(:current_tenant=)
        expect_any_instance_of(InstanceManagement::ManageConfigurationWorker).not_to receive(:safe_send)
        subject.perform(:args)
        expect(Rails.logger).not_to have_received(:info)
      end
    end
  end
end
