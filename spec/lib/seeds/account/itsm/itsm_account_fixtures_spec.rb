# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Seeds::Account::Itsm do
  let(:contact_form) { double('ContactForm', id: 1) }
  before(:context) do
    RSpec::Mocks.with_temporary_scope do
      allow_any_instance_of(Account).to receive(:skip_seed_populate?).and_return(true)
      allow_any_instance_of(Signup).to receive(:populate_seed_data).and_return(true)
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
    Account.fetch_by_id(Account.current.id)&.delete
    Account.reset_current_account
  end

  before { @agent.make_current }
  context 'ITSM Account Level Fixtures' do

    it 'seeds system user' do
      system_user_seeder = Seeds::Account::SystemUser.new
      system_user_seeder.seed
      expect(User.exists?(name: 'System', account_id: Account.current.id)).to be true
    end
    it 'seeds ticket fields' do
      ticket_fields_seeder = Seeds::Account::Itsm::TicketFields.new
      ticket_fields_seeder.seed
      expect(Helpdesk::TicketField.where(account_id:Account.current.id).count).to eq(14)
    end
    it 'should not seed ticket fields for cloned accounts' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      ticket_fields_seeder = Seeds::Account::Itsm::TicketFields.new
      ticket_fields_seeder.seed
      expect_any_instance_of(Helpdesk::TicketField).not_to receive(:seed_many)
    end
    it 'seed ticket fields when default status is not present' do
      allow_any_instance_of(Helpdesk::TicketField).to receive(:find_by).with(field_type: 'default_status').and_return(nil)
      ticket_fields_seeder = Seeds::Account::Itsm::TicketFields.new
      ticket_fields_seeder.seed
    end
    it 'seeds contact fields' do
      contact_fields_seeder = Seeds::Account::Itsm::ContactFields.new
      contact_fields_seeder.seed
    end
    it 'seeds ticket statuses' do
      ticket_statuses_seeder = Seeds::Account::TicketStatuses.new
      ticket_statuses_seeder.seed
      expect(Helpdesk::TicketStatus.where(account_id:Account.current.id).pluck(:name)).to match_array(%w[Closed Pending Resolved Open])
    end
    it 'should not seed ticket statuses for cloned accounts' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      ticket_statuses_seeder = Seeds::Account::TicketStatuses.new
      ticket_statuses_seeder.seed
      expect_any_instance_of(Helpdesk::TicketStatus).not_to receive(:import)
    end
    it 'seeds global fields' do
      map_global_fields_seeder = Seeds::Account::Itsm::MapGlobalFields.new
      map_global_fields_seeder.seed
    end
    it 'seeds default users' do
      default_user_seeder = Seeds::Account::DefaultUsers.new
      default_user_seeder.seed
      expect(User.where(account_id: Account.current.id).count).to eq(3)
    end

    it 'seeds default WorkSchedule' do
      Seeds::Account::Itsm::BusinessCalendar.new.seed
      work_schedule_seeder = Seeds::Account::WorkSchedule.new
      work_schedule_seeder.seed
      expect(WorkSchedule.where(account_id: Account.current.id).count).to eq(1)
    end

    it 'should not seeds default WorkSchedule if cloned account' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      work_schedule_seeder = Seeds::Account::WorkSchedule.new
      work_schedule_seeder.seed
      expect(WorkSchedule.where(account_id: Account.current.id).count).to eq(0)
    end

    it 'seeds default users - handles exception' do
      allow_any_instance_of(ContactFieldData).to receive(:save!).and_raise(StandardError.new('Test error'))
      default_user_seeder = Seeds::Account::DefaultUsers.new
      default_user_seeder.seed
    end
    it 'seeds default users with no contact forms' do
      allow_any_instance_of(Account).to receive(:contact_form).and_return(contact_form)
      allow_any_instance_of(ContactFieldData).to receive(:save!).and_return(true)
      default_user_seeder = Seeds::Account::DefaultUsers.new
      default_user_seeder.seed
    end
    it 'seeds department forms' do
      department_forms_seeder = Seeds::Account::DepartmentForms.new
      department_forms_seeder.seed
    end
    it 'seeds IT task form' do
      it_form_seeder = Seeds::Account::Itsm::ItTaskForm.new
      it_form_seeder.seed
    end
    it 'save only new IT Task form records' do
      allow_any_instance_of(Itil::ItTaskForm).to receive(:new_record?).and_return(false)
      expect_any_instance_of(Itil::ItTaskForm).not_to receive(:save!)
      it_form_seeder = Seeds::Account::Itsm::ItTaskForm.new
      it_form_seeder.seed
    end
    it 'logs an error if updating IT task form fails' do
      allow_any_instance_of(Itil::ItTaskForm).to receive(:save!).and_raise(StandardError.new('Test error'))
      expect(NewRelic::Agent).to receive(:notice_error).at_least(:once)
      it_form_seeder = Seeds::Account::Itsm::ItTaskForm.new
      it_form_seeder.seed
    end
    it 'handle if building task form fails' do
      allow_any_instance_of(Account).to receive(:build_ticket_task_form).and_return(nil)
      expect(NewRelic::Agent).to receive(:notice_error).at_least(:once)
      it_form_seeder = Seeds::Account::Itsm::ItTaskForm.new
      it_form_seeder.seed
    end
    it 'seeds IT task form for cloned accounts with empty default fields' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      it_form_seeder = Seeds::Account::Itsm::ItTaskForm.new
      it_form_seeder.seed
    end
    it 'seeds helpdesk ticket sources' do
      helpdesk_ticket_source_seeder = Seeds::Account::Itsm::HelpdeskTicketSources.new
      helpdesk_ticket_source_seeder.seed
      expect(Helpdesk::TicketSource.where(account_id: Account.current.id).pluck(:value)).to match_array(%w[phone email portal_key chat feedback_widget yammer aws_cloudwatch pagerduty walk-up slack chatbot workplace onboarding alerts ms_teams offboarding journey gchat])
    end

    context "when esm_cloud_type? is true" do
      before do
        account = Account.current
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:esm_cloud_type?).and_return(true)
      end

      it "seeds helpdesk ticket sources without aws_cloudwatch and pagerduty" do
        helpdesk_ticket_source_seeder = Seeds::Account::Itsm::HelpdeskTicketSources.new
        helpdesk_ticket_source_seeder.seed
        expect(Helpdesk::TicketSource.where(account_id: Account.current.id).pluck(:value)).to match_array(%w[phone email portal_key chat feedback_widget yammer walk-up slack chatbot workplace ms_teams journey gchat])
      end

      it 'seeds ticket fields for esm cloud type without incident and Tikcet' do
        ticket_fields_seeder = Seeds::Account::Itsm::TicketFields.new
        ticket_fields_seeder.seed
        expect(Helpdesk::TicketField.where(account_id:Account.current.id).count).to eq(14)
        expect(Helpdesk::PicklistValue.where(account_id:Account.current.id).count).to eq(4)
      end
    end

    it 'seeds ticket fields for itsm cloud type ' do
      ticket_fields_seeder = Seeds::Account::Itsm::TicketFields.new
      ticket_fields_seeder.seed
      expect(Helpdesk::TicketField.where(account_id:Account.current.id).count).to eq(14)
      expect(Helpdesk::PicklistValue.where(account_id:Account.current.id).count).to eq(6)
    end

    it 'seeds day pass configs' do
      day_pass_config_seeder = Seeds::Account::DayPassConfigs.new
      day_pass_config_seeder.seed
      expect(DayPassConfig.where(account_id: Account.current.id).first.available_passes).to eq(3)
    end
    it 'should seed the default sla policy in pirmary workspace display id' do
      sla_policy_seeder = Seeds::Account::TicketSlaPolicy.new
      sla_policy_seeder.seed
      expect(Account.current.sla_policies.ticket_default.workspace_id).eql?(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end
    it 'does not call seed_sla_policy if account is cloned' do
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(true)
      sla_policy_seeder = Seeds::Account::TicketSlaPolicy.new
      sla_policy_seeder.seed
      expect(sla_policy_seeder).not_to receive(:seed_sla_policy)
    end
  end
end
