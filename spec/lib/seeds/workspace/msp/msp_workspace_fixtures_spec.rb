# frozen_string_literal: true
require 'rails_helper'
RSpec.describe Seeds::Workspace::Msp do

  before(:context) do
    RSpec::Mocks.with_temporary_scope do
      allow_any_instance_of(Account).to receive(:skip_seed_populate?).and_return(true)
      signup = Signup.new(
        account_name: Faker::Internet.domain_word,
        account_domain: Faker::Internet.domain_word,
        account_mode: 'msp',
        locale: I18n.default_locale,
        user_name: Faker::Internet.username,
        user_email: Faker::Internet.email,
        user_helpdesk_agent: true,
        user_api_key_enabled: true,
        ws_signup_params: {},
        )
      signup.save
      signup.account.make_current
    end
  end

  after(:context) do
    Account.reset_current_account
  end

  context 'MSP Workspace Level Fixtures' do
    before { Subscription::CloudTypes.clear_cached_cloud_type }

    it 'should not seed msp ticket type if account is cloned' do
      workspace_ticket_type_seeder = Seeds::Workspace::TicketTypes.new
      allow_any_instance_of(Workspace).to receive(:cloned_workspace?).and_return(true)
      expect(::Workspace::EnableTicketTypeChoices).not_to receive(:new)
      workspace_ticket_type_seeder.seed
    end

    it 'seeds msp ticket type' do
      workspace_ticket_type_seeder = Seeds::Workspace::TicketTypes.new
      workspace_ticket_type_seeder.seed
      mapping = Helpdesk::FieldChoiceWsMapping.find_by(account_id: Account.current.id)
      expect(mapping).to be_present
      expect(mapping.field_id).to be_present
    end

    it 'raise exception' do
      workspace_ticket_type_seeder = Seeds::Workspace::TicketTypes.new
      allow(::Workspace::EnableTicketTypeChoices).to receive(:new).and_raise(StandardError, 'Test exception')
      expect(Rails.logger).to receive(:tagged).with('ESM-FIXTURE')
      workspace_ticket_type_seeder.seed
    end

    it 'should seed itil shared picklist values for msp clients' do
      allow(Workspace.current).to receive(:display_id).and_return(::Client::MSP_CLIENT_DISPLAY_ID)
      itil_shared_picklist_values_seeder = Seeds::Workspace::Msp::ItilSharedPicklistValues.new
      itil_shared_picklist_values_seeder.seed
      expect(Itil::SharedPicklistValue.where(account_id: Account.current.id).count).to eq(114)
    end

    it 'should not seed itil shared picklist values for non msp clients' do
      allow(Workspace.current).to receive(:display_id).and_return(::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      expect_any_instance_of(Itil::SharedPicklistValue).not_to receive(:seed_many)
      itil_shared_picklist_values_seeder = Seeds::Workspace::Msp::ItilSharedPicklistValues.new
      itil_shared_picklist_values_seeder.seed
    end

    it 'should not seed itil shared picklist values for cloned workspace' do
      allow(Workspace.current).to receive(:display_id).and_return(::Client::MSP_CLIENT_DISPLAY_ID)
      allow_any_instance_of(Workspace).to receive(:cloned_workspace?).and_return(true)
      expect_any_instance_of(Itil::SharedPicklistValue).not_to receive(:seed_many)
      itil_shared_picklist_values_seeder = Seeds::Workspace::Msp::ItilSharedPicklistValues.new
      itil_shared_picklist_values_seeder.seed
    end
  end
end
