# frozen_string_literal: true

require 'spec_helper'

describe NullifyEmailConfig do
  include TicketHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper

  it { is_expected.to be_processed_in :scripts }
  it { is_expected.to be_retryable 1 }

  it 'should nullify associated email config' do
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, account_id: @account.id )
    email_config.save!
    ticket = create_ticket
    release = create_release
    change = create_change
    problem = create_problem
    ticket.email_config_id = release.email_config_id = change.email_config_id = problem.email_config_id = email_config.id
    ticket.save
    release.save
    change.save
    problem.save
    Sidekiq::Testing.inline! do
      NullifyEmailConfig.perform_async({ email_config_id: email_config.id })
    end
    ticket.reload.email_config_id.should be_nil
    release.reload.email_config_id.should be_nil
    change.reload.email_config_id.should be_nil
    problem.reload.email_config_id.should be_nil
  end

  it 'should return without nullify when email_config_id is nil' do
    email_config = FactoryBot.build(:email_config, to_email: Faker::Internet.email, reply_email: Faker::Internet.email, account_id: @account.id )
    email_config.save!
    ticket = create_ticket
    ticket.email_config_id = email_config.id
    ticket.save
    Sidekiq::Testing.inline! do
      NullifyEmailConfig.perform_async({})
    end
    assert_equal ticket.reload.email_config_id, email_config.id
  end

end
