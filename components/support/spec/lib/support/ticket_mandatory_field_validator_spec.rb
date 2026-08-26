# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ::Support::TicketMandatoryFieldValidator do
  describe '#valid' do
    context 'when mandatory_field_validation is not enabled' do
      it 'returns true' do
        allow(BaseRedis).to receive(:sismember?).and_return(false)
        expect(::Support::TicketMandatoryFieldValidator.new(params: {}).valid?).to eq(true)
      end
    end
    context 'when mandatory_field_validation is enabled' do
      context 'when all mandatory fields are passed' do
        it 'returns true' do
          Account.first.make_current
          allow(BaseRedis).to receive(:sismember?).and_return(true)
          params = ActionController::Parameters.new({
                     'email' => 'me@suryadavinci.onmicrosoft.com',
                     'custom_field' => {
                         'test_the_field_1' => 'test'
                     },
                     'subject' => 'test subject',
                     'ticket_body_attributes' => {
                         'description_html' => 'test'
                     },
                     'cmdb_requests_attributes' => {
                         'item_ids' => ''
                    }
                   })
          custom_mandatory_field = FactoryBot.build(:ticket_field, account_id: Account.current.id,
            name: 'test_the_field_1',
            label: 'test_the_field_1',
            label_in_portal: 'Incident',
            required_in_portal: true,
            deleted: false
          )
          custom_mandatory_field.save
          expect(::Support::TicketMandatoryFieldValidator.new(params: params).valid?).to eq(true)
        end
      end

      context 'when label_in_portal is not present' do
        it 'Ticket Field not valid' do
          label = 'test_the_field_1'
          custom_mandatory_field = FactoryBot.build(:ticket_field, account_id: Account.current.id,
            name: 'test_the_field_1',
            label: label,
            label_in_portal: '',
            required_in_portal: true,
            deleted: false
          )
          custom_mandatory_field.save
          expect(custom_mandatory_field.valid?).to eq(true)
          expect(custom_mandatory_field.label_in_portal).to eq(label)
        end
      end

      context 'when a mandatory field is not passed' do
        context 'when the mandatory field is part of a ticket business rule' do
          it 'returns true' do
            Account.first.make_current
            allow(BaseRedis).to receive(:sismember?).and_return(true)
            user_passed_params = ActionController::Parameters.new({
                                  'email' => 'me@suryadavinci.onmicrosoft.com',
                                  'subject' => 'test subject',
                                  'ticket_body_attributes' => {
                                      'description_html' => 'test'
                                  },
                                  'cmdb_requests_attributes' => {
                                      'item_ids' => ''
                                  }
                                })
            custom_mandatory_field = FactoryBot.build(:ticket_field, account_id: Account.current.id,
              name: 'test_the_field_1',
              label: 'test_the_field_1',
              label_in_portal: 'Incident',
              required_in_portal: true,
              deleted: false
            )
            custom_mandatory_field.save
            Account.current.features.business_rules.create
            Account.current.business_rules.destroy_all
            rule1_data = {'action_data': {'action': [{'name': ['test_the_field_1'], 'property': 'enable'}]}, 'condition_data': {'any': [{'name': 'priority', 'value': '2', 'operator': 'is', 'evaluate_on': 'ticket'}]}}
            business_rule1 = FactoryBot.build(:business_rule, rule_data: rule1_data, flags: 1)
            business_rule1.save(validate: false)
            expect(::Support::TicketMandatoryFieldValidator.new(params: user_passed_params).valid?).to eq(true)
          end
        end

        context 'when mandatory field is not part of a ticket business rule' do
          it 'returns false' do
            Account.first.make_current
            allow(BaseRedis).to receive(:sismember?).and_return(true)
            user_passed_params = ActionController::Parameters.new({ 'email' => 'me@suryadavinci.onmicrosoft.com', 'subject' => 'test subject', 'ticket_body_attributes' => { 'description_html' => 'test'}, 'cmdb_requests_attributes' => { 'item_ids' => '' }})
            custom_mandatory_field = FactoryBot.build(:ticket_field, account_id: Account.current.id,
              name: 'test_the_field_1',
              label: 'test_the_field_1',
              label_in_portal: 'Incident',
              required_in_portal: true,
              deleted: false
            )
            custom_mandatory_field.save
            expect(::Support::TicketMandatoryFieldValidator.new(params: user_passed_params).valid?).to eq(false)
          end
        end
        context 'when all_mandatory_fields_passed raises exception' do
          it 'returns true' do
            Account.first.make_current

            allow(BaseRedis).to receive(:sismember?).and_return(true)
            user_passed_params = ActionController::Parameters.new({ 'email' => 'me@suryadavinci.onmicrosoft.com', 'subject' => 'test subject', 'ticket_body_attributes' => { 'description_html' => 'test'}, 'cmdb_requests_attributes' => { 'item_ids' => '' }})
            allow_any_instance_of(::Support::TicketMandatoryFieldValidator).to receive(:all_mandatory_fields_passed?).and_raise(Exception, 'Test Exception Message')
            expect(::Support::TicketMandatoryFieldValidator.new(params: user_passed_params).valid?).to eq(true)
          end
        end
        context 'when mandatory custom lookup fields are present' do
          context 'when user is present and does not pass field value' do
            it 'validates lookup fields and returns false' do
              Account.first.make_current
              @user = User.first
              @user.make_current
              allow(BaseRedis).to receive(:sismember?).and_return(true)
              user_passed_params = ActionController::Parameters.new({ 'email' => 'me@suryadavinci.onmicrosoft.com', 'subject' => 'test subject', 'ticket_body_attributes' => { 'description_html' => 'test'}, 'cmdb_requests_attributes' => { 'item_ids' => '' }})
              custom_mandatory_lookup_field = FactoryBot.build(:ticket_field, account_id: Account.current.id,
                name: 'test_the_field_1',
                label: 'test_the_field_1',
                label_in_portal: 'Incident',
                required_in_portal: true,
                deleted: false,
                field_type: 'custom_multi_lookup'
              )
              custom_mandatory_lookup_field.save
              expect(::Support::TicketMandatoryFieldValidator.new(params: user_passed_params).valid?).to eq(false)
            end
          end
          context 'when user is non logged in' do
            it 'filters validation for custom lookup fields and returns true' do
              Account.first.make_current
              allow(BaseRedis).to receive(:sismember?).and_return(true)
              user_passed_params = ActionController::Parameters.new({ 'email' => 'me@suryadavinci.onmicrosoft.com', 'subject' => 'test subject', 'ticket_body_attributes' => { 'description_html' => 'test'}, 'cmdb_requests_attributes' => { 'item_ids' => '' }})
              custom_mandatory_lookup_field = FactoryBot.build(:ticket_field, account_id: Account.current.id,
                name: 'test_the_field_1',
                label: 'test_the_field_1',
                label_in_portal: 'Incident',
                required_in_portal: true,
                deleted: false,
                field_type: 'custom_multi_lookup'
              )
              custom_mandatory_lookup_field.save
              validator_instance = ::Support::TicketMandatoryFieldValidator.new(params: user_passed_params)
              validator_instance.instance_variable_set(:@user, nil)
              expect(validator_instance.valid?).to eq(true)
            end
          end
        end
      end
    end
  end

  describe '#workspace' do
    context 'when workspace_id is present' do
      it 'returns the workspace with the given display_id' do
        user_passed_params = ActionController::Parameters.new({ 'workspace_id' => '1', 'email' => 'me@suryadavinci.onmicrosoft.com', 'subject' => 'test subject', 'ticket_body_attributes' => { 'description_html' => 'test'}, 'cmdb_requests_attributes' => { 'item_ids' => '' }})
        validator = ::Support::TicketMandatoryFieldValidator.new(params: user_passed_params)
        workspace = double
        allow(Workspace).to receive(:find_by).with(display_id: '1').and_return(workspace)
        expect(validator.send(:workspace)).to eq(workspace)
      end
    end
  end
  describe '#br_rules' do
    context 'when in a multi-workspace account' do
      it 'returns business_rules from the workspace' do

        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        user_passed_params = ActionController::Parameters.new({ 'workspace_id' => '1', 'email' => 'me@suryadavinci.onmicrosoft.com', 'subject' => 'test subject', 'ticket_body_attributes' => { 'description_html' => 'test'}, 'cmdb_requests_attributes' => { 'item_ids' => '' }})
        validator = ::Support::TicketMandatoryFieldValidator.new(params: user_passed_params)
        workspace = double('Workspace')
        allow(workspace).to receive(:business_rules).and_return(%w(business_rule_1 business_rule_2))
        allow(Workspace).to receive(:find_by).and_return(workspace)
        expect(validator.send(:br_rules)).to eq(%w(business_rule_1 business_rule_2))
      end
    end
    context 'when not in a multi-workspace account' do
      it 'returns business_rules from the account' do
        account = double('Account')
        allow(account).to receive(:business_rules).and_return(%w(business_rule_1 business_rule_2))
        allow(account).to receive(:multi_workspace_mode?).and_return(false)
        user_passed_params = ActionController::Parameters.new({ 'workspace_id' => '1', 'email' => 'me@suryadavinci.onmicrosoft.com', 'subject' => 'test subject', 'ticket_body_attributes' => { 'description_html' => 'test'}, 'cmdb_requests_attributes' => { 'item_ids' => '' }})
        validator = ::Support::TicketMandatoryFieldValidator.new(params: user_passed_params)
        validator.instance_variable_set(:@account, account)
        expect(validator.send(:br_rules)).to eq(account.business_rules)
      end
    end
  end

  describe '#ticket_fields' do
    context 'when in a multi-workspace account' do
      it 'returns ticket_fields from the workspace' do

        allow_any_instance_of(Account).to receive(:multi_workspace_mode?).and_return(true)
        user_passed_params = ActionController::Parameters.new({ 'workspace_id' => '1', 'email' => 'me@suryadavinci.onmicrosoft.com', 'subject' => 'test subject', 'ticket_body_attributes' => { 'description_html' => 'test'}, 'cmdb_requests_attributes' => { 'item_ids' => '' }})
        validator = ::Support::TicketMandatoryFieldValidator.new(params: user_passed_params)
        workspace = double('Workspace')
        allow(workspace).to receive(:ticket_fields).and_return(%w(ticket_field_1 ticket_field_2))
        allow(Workspace).to receive(:find_by).and_return(workspace)
        expect(validator.send(:ticket_fields)).to eq(%w(ticket_field_1 ticket_field_2))
      end
    end
    context 'when not in a multi-workspace account' do
      it 'returns ticket_fields from the account' do
        account = double('Account')
        allow(account).to receive(:ticket_fields).and_return(%w(ticket_field_1 ticket_field_2))
        allow(account).to receive(:multi_workspace_mode?).and_return(false)
        user_passed_params = ActionController::Parameters.new({ 'workspace_id' => '1', 'email' => 'me@suryadavinci.onmicrosoft.com', 'subject' => 'test subject', 'ticket_body_attributes' => { 'description_html' => 'test'}, 'cmdb_requests_attributes' => { 'item_ids' => '' }})
        validator = ::Support::TicketMandatoryFieldValidator.new(params: user_passed_params)
        validator.instance_variable_set(:@account, account)
        expect(validator.send(:ticket_fields)).to eq(account.ticket_fields)
      end
    end
  end
  describe '#condition_fields' do
    context 'when there are no conditions or conditions with invalid names or evaluate_on values' do
      it 'returns an empty array' do
        condition_data = {
          'key1' => nil,
          'key2' => nil
        }
        validator = ::Support::TicketMandatoryFieldValidator.new(params: {})
        result = validator.send(:condition_fields, condition_data)
        expect(result).to be_empty
      end
    end
  end
end
