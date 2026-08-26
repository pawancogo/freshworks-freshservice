# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Seeds::Account::Msp do
  let(:sign_up_params) do |account_mode|
    {
      account_name: Faker::Internet.domain_word,
      account_domain: Faker::Internet.domain_word,
      account_mode: account_mode,
      locale: I18n.default_locale,
      user_name: Faker::Internet.username,
      user_email: Faker::Internet.email,
      user_helpdesk_agent: true,
      user_api_key_enabled: true,
      ws_signup_params: {},
    }
  end

  before(:context) do
    RSpec::Mocks.with_temporary_scope do
      allow_any_instance_of(Account).to receive(:skip_seed_populate?).and_return(true)
      allow_any_instance_of(Signup).to receive(:seed_fixtures).and_return(true)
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
    Account.fetch_by_id(Account.current.id)&.delete
    Account.reset_current_account
  end

  before { @agent.make_current }
  context 'MSP Account Level Fixtures' do

    # Signup level fixtures
    it 'seeds system user' do
      system_user_seeder = Seeds::Account::SystemUser.new
      system_user_seeder.seed
      expect(User.exists?(name: 'System', account_id: Account.current.id)).to be true
    end
    it 'seeds ticket fields' do
      ticket_fields_seeder = Seeds::Account::Msp::TicketFields.new
      ticket_fields_seeder.seed
      expect(Helpdesk::TicketField.where(account_id:Account.current.id).count).to eq(14)
    end
    it 'seeds ticket statuses' do
      ticket_statuses_seeder = Seeds::Account::TicketStatuses.new
      ticket_statuses_seeder.seed
      expect(Helpdesk::TicketStatus.where(account_id:Account.current.id).pluck(:name)).to match_array(%w[Closed Pending Resolved Open])
    end
    it 'seeds contact fields' do
      contact_fields_seeder = Seeds::Account::Msp::ContactFields.new
      contact_fields_seeder.seed
    end
    it 'seeds global fields' do
      map_global_fields_seeder = Seeds::Account::Msp::MapGlobalFields.new
      map_global_fields_seeder.seed
    end

    # Account level fixtures
    it 'seeds default users' do
      default_user_seeder = Seeds::Account::DefaultUsers.new
      default_user_seeder.seed
      expect(User.where(account_id: Account.current.id).count).to eq(3)
    end
    it 'seeds department forms' do
      department_forms_seeder = Seeds::Account::DepartmentForms.new
      department_forms_seeder.seed
    end
    it 'save only new department form records' do
      allow_any_instance_of(DepartmentForm).to receive(:new_record?).and_return(false)
      expect_any_instance_of(DepartmentForm).not_to receive(:save_with_fallback)
      department_forms_seeder = Seeds::Account::DepartmentForms.new
      department_forms_seeder.seed
    end
    it 'logs an error if updating department form  fails' do
      allow_any_instance_of(DepartmentForm).to receive(:save_with_fallback).and_raise(StandardError.new('Test error'))
      expect(NewRelic::Agent).to receive(:notice_error).at_least(:once)
      department_forms_seeder = Seeds::Account::DepartmentForms.new
      department_forms_seeder.seed
    end
    it 'seeds department form for cloned accounts with empty default fields' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      department_forms_seeder = Seeds::Account::DepartmentForms.new
      department_forms_seeder.seed
    end
    it 'seeds IT task form' do
      it_form_seeder = Seeds::Account::Msp::ItTaskForm.new
      it_form_seeder.seed
    end
    it 'save only new IT Task form records' do
      allow_any_instance_of(Itil::ItTaskForm).to receive(:new_record?).and_return(false)
      expect_any_instance_of(Itil::ItTaskForm).not_to receive(:save!)
      it_form_seeder = Seeds::Account::Msp::ItTaskForm.new
      it_form_seeder.seed
    end
    it 'logs an error if updating IT task form fails' do
      allow_any_instance_of(Itil::ItTaskForm).to receive(:save!).and_raise(StandardError.new('Test error'))
      allow_any_instance_of(Itil::ItTaskForm).to receive(:errors).and_return(double(messages: { base: ['invalid input'] }))
      expect(NewRelic::Agent).to receive(:notice_error).at_least(:once)
      it_form_seeder = Seeds::Account::Msp::ItTaskForm.new
      it_form_seeder.seed
    end
    it 'handle if building task form fails' do
      allow_any_instance_of(Account).to receive(:build_ticket_task_form).and_return(nil)
      expect(NewRelic::Agent).to receive(:notice_error).at_least(:once)
      it_form_seeder = Seeds::Account::Msp::ItTaskForm.new
      it_form_seeder.seed
    end
    it 'seeds IT task form for cloned accounts with empty default fields' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      it_form_seeder = Seeds::Account::Msp::ItTaskForm.new
      it_form_seeder.seed
    end
    it 'seeds helpdesk ticket sources' do
      helpdesk_ticket_source_seeder = Seeds::Account::Msp::HelpdeskTicketSources.new
      helpdesk_ticket_source_seeder.seed
      expect(Helpdesk::TicketSource.where(account_id: Account.current.id).pluck(:value)).to match_array(%w[phone email chat portal_key walk-up ms_teams slack gchat])
    end
    it 'seeds day pass configs' do
      day_pass_config_seeder = Seeds::Account::DayPassConfigs.new
      day_pass_config_seeder.seed
      expect(DayPassConfig.where(account_id: Account.current.id).first.available_passes).to eq(3)
    end
    it 'should seed the default sla policy in global workspace' do
      sla_policy_seeder = Seeds::Account::TicketSlaPolicy.new
      sla_policy_seeder.seed
      expect(Account.current.sla_policies.ticket_default.workspace_id).eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
    it 'does not call seed_sla_policy if account is cloned' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      sla_policy_seeder = Seeds::Account::TicketSlaPolicy.new
      sla_policy_seeder.seed
      expect(sla_policy_seeder).not_to receive(:seed_sla_policy)
    end
  end
end
