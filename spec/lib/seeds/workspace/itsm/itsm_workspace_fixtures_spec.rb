# frozen_string_literal: true
require 'rails_helper'
RSpec.describe Seeds::Workspace::Itsm do

  before(:context) do
    RSpec::Mocks.with_temporary_scope do
      allow_any_instance_of(Account).to receive(:skip_seed_populate?).and_return(true)
      signup = Signup.new(
        account_name: Faker::Internet.domain_word,
        account_domain: Faker::Internet.domain_word,
        account_mode: 'itsm',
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

  context 'Itsm Workspace Level Fixtures' do

    it 'seeds itsm ticket type' do
      allow(Current).to receive(:workspace_creation_seeding).and_return({ selected_request_type: 'it' })
      workspace_ticket_type_seeder = Seeds::Workspace::TicketTypes.new
      workspace_ticket_type_seeder.seed
      expect(Helpdesk::FieldChoiceWsMapping.where(account_id: Account.current.id).first.field_id).to be_present
    end

    it 'should not seed itil shared picklist values for non primary workspace' do
      allow(Workspace.current).to receive(:display_id).and_return(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      expect_any_instance_of(Itil::SharedPicklistValue).not_to receive(:seed_many)
      itil_shared_picklist_values_seeder = Seeds::Workspace::Itsm::ItilSharedPicklistValues.new
      itil_shared_picklist_values_seeder.seed
    end

    it 'should not seed itil shared picklist values for cloned workspace' do
      allow(Workspace.current).to receive(:display_id).and_return(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      allow_any_instance_of(Workspace).to receive(:cloned_workspace?).and_return(true)
      expect_any_instance_of(Itil::SharedPicklistValue).not_to receive(:seed_many)
      itil_shared_picklist_values_seeder = Seeds::Workspace::Itsm::ItilSharedPicklistValues.new
      itil_shared_picklist_values_seeder.seed
    end
  end

end
