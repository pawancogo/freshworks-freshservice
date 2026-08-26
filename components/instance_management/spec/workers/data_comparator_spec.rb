# frozen_string_literal: true
require 'rails_helper'
require_relative('../spec_helper')

RSpec.describe InstanceManagement::DataComparator, type: :worker, instance_management: true do

  let(:source_account) { @account.make_current }
  let(:sandbox_account) { @target_account }
  let(:args) { { account_id: source_account.id, sandbox_account_id: sandbox_account.id } }
  let(:data_comparator) { described_class.new }

  before do
    @sandbox_cloned_instance = InstanceManagement::ClonedInstance.new({ name: 'Sandbox Account', clone_type: 2, parent_account_id: source_account.id, source_account_id: source_account.id, cloned_account_id: sandbox_account.id, status: :completed })
    @sandbox_cloned_instance.save(validate: false)
    @sandbox_cloned_instance_id = @sandbox_cloned_instance.reload.id
  end

  describe '#perform' do
    context 'Handle Exceptions' do
      it 'api name comparison failed' do
        allow_any_instance_of(described_class).to receive(:prod_api_names).and_raise('Exception')
        data_comparator.perform(args)
        @sandbox_cloned_instance.reload
        assert_equal(@sandbox_cloned_instance.additional_data['data_comparator_status'], false)
      end
    end

    context 'when source and sandbox accounts are same' do
      it 'api name comparison failed' do
        args[:sandbox_account_id] = source_account.id,
        data_comparator.perform(args)
        @sandbox_cloned_instance.reload
      end
    end

    context 'when source and sandbox accounts are different' do
      it 'stores result' do
        RSpec::Mocks.with_temporary_scope do
          @temp = Account.current
          Account.reset_current_account
          allow_any_instance_of(InstanceManagement::Core::DataImporter).to receive(:cleanup_all_configuration_cache).and_return(true)
          allow_any_instance_of(InstanceManagement::Modules::ServiceFormFieldConfiguration).to receive(:scoper).and_return([])
          allow_any_instance_of(Itil::Department).to receive(:custom_field_aliases).and_return([])
          new_sb_cloned_instance = InstanceManagement::ClonedInstance.new({ name: 'New Sandbox Account', clone_type: 2, parent_account_id: @source_account.id, source_account_id: @source_account.id, cloned_account_id: @cloned_account.id, status: :completed })
          new_sb_cloned_instance.save(validate: false)

          Sidekiq::Testing.inline! do
            @cloned_account.make_current
            purchase_order = Account.current.purchase_order_form
            create_purchase_order_form(@cloned_account) if purchase_order.blank?
            Account.reset_current_account
            @source_account.make_current
            purchase_order = Account.current.purchase_order_form
            create_purchase_order_form(@source_account) if purchase_order.blank?
            SidekiqWorker.enqueue(InstanceManagement::ClonedDataWorker, {
              account_id: @source_account.id,
              cloned_instance_id: new_sb_cloned_instance.id,
              current_user_email: @source_account.users.first.email
            })
            @source_account.make_current
            new_sb_cloned_instance.reload
            new_sb_cloned_instance.status = :completed
            new_sb_cloned_instance.additional_data = {}
            new_sb_cloned_instance.save
            data_comparator.perform({ account_id: @source_account.id, sandbox_account_id: @cloned_account.id})
            new_sb_cloned_instance.reload
            additional_data  = new_sb_cloned_instance.additional_data

            assert_equal(additional_data.key?('data_comparator_status'), true)
            assert_equal(additional_data.key?('api_name_corrupted'), true)
            assert_equal(additional_data.key?('missing_configs'), true)
            assert_equal(additional_data.key?('api_name_diff'), true)
            assert_equal(additional_data.key?('configuration_diff'), true)
          end
        ensure
          @temp.make_current
        end
      end
    end
  end

  def create_purchase_order_form(account)
    po_form = account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
    po_form.save!
  end
end
