require 'spec_helper'

describe ContactMergeController do
  include Itil::ItilModuleHelper
  include TicketHelper
  include Itil::ProblemHelper

  setup :activate_authlogic

  before_all do
    @key_state = mue_key_state(@account)
    enable_mue_key(@account)
    @user1 = add_user_with_multiple_emails(@account, 1)
    @user2 = add_user_with_multiple_emails(@account, 1)
    Resque.inline = true
  end

  before(:each) do
    login_admin
  end

  it "should pass new contact merge" do
    post :new, params: { :parent_user => @user1.id }
    expect(response.body).to match("mergebox")
  end

  it "should pass contact merge confirm" do
    request.env["HTTP_ACCEPT"] = "application/javascript"
    post :confirm, params: { :parent_user => @user1.id, :target => [@user2.id], :id => @user1.id }
    expect(response.body).to match("#{I18n.t('merge_contacts.new_info', :name => @user1.name)}")
  end

  it "contact_merge merge" do
    Sidekiq::Testing.inline! do
      post :merge, params: { :parent_user => @user1.id, :target => [@user2.id] }
      expect(@account.user_emails.where(user_id: @user1.id).size).to eql 4
    end
  end
  
  it "should merge contact with phone" do
    Sidekiq::Testing.inline! do
      user1 = add_new_user(@account)
      user1.phone = "72364823489182931"
      user1.save
      user2 = add_user_with_multiple_emails(@account, 2)
      user2.phone = nil
      user2.save
      post :merge, params: { :parent_user => user2.id, :target => [user1.id] }
      @account.reload
      expect(@account.users.find_by(phone: "72364823489182931").id).to eql user2.id
    end
  end

  it "should merge with phone primary" do
    Sidekiq::Testing.inline! do
      user1 = add_new_user(@account)
      user1.phone = "72364823489188831"
      user1.save
      user2 = add_user_with_multiple_emails(@account, 2)
      email1 = user2.email
      post :merge, params: { :parent_user => user1.id, :target => [user2.id] }
      @account.reload
      expect(@account.users.find_by(phone: "72364823489188831").id).to eql user1.id
      expect(@account.user_emails.user_for_email(email1).id).to eql user1.id
      user1.reload
      expect(user1.user_emails.length).to eql 4
    end
  end

  it 'should merge with change department head' do
    primary_user = add_new_user(@account, { change_department_head: true })
    target_user = add_new_user(@account, { department_users_attributes: { department_id: @account.department_ids.join(',') }, change_department_head: true } )
    post :merge, params: { parent_user: primary_user.id, target: [target_user.id] }
    primary_user.reload
    expect(primary_user.change_department_head).to eq(true)
  end

  it "should search all except source contact" do
    request.env["HTTP_ACCEPT"] = "application/json"
    get :search, params: { :parent_user => @user1.id, :v => "a" }
    expect(response.body).to_not match("#{@user1.name}")
    expect(response.body).to match("#{SpecConstants::DEFAULT_USER}")
  end

  it "should not pass new contact merge for agent" do
    post :new, params: { :id => @agent.id }
    expect(response.status).to eql 422
  end

  it "should pass requester merge confirm with alias flag" do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    allow(Freshid::V2::Models::Account).to receive(:user_accounts_by_email).and_return({ accounts: []})
    allow_any_instance_of(Itil::RequestersHelper).to receive(:check_user_is_agent_in_fs).and_return({ agent_emails: [], source_user_not_present: false, deactivated_users: [] })
    request.env["HTTP_ACCEPT"] = "application/javascript"
    post :confirm, params: { parent_user: @user1.id, target: [@user2.id], id: @user1.id }
    expect(response.body).to match("#{I18n.t('merge_contacts.new_info', name: @user1.name)}")
  end

  it "requester merge confirm when single target user is part of non freshservice accounts" do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    sample_user_email2 = @user2.email
    allow(Freshid::V2::Models::Account).to receive(:user_accounts_by_email).and_return({ accounts: [ { product_id: '123098456'} ]})
    allow_any_instance_of(Itil::RequestersHelper).to receive(:check_user_is_agent_in_fs).and_return({ agent_emails: [], source_user_not_present: false, deactivated_users: [] })
    request.env["HTTP_ACCEPT"] = "application/javascript"
    post :confirm, params: { parent_user: @user1.id, target: [@user2.id], id: @user1.id }
    expect(response.body).to match("Cannot be merged as user #{sample_user_email2} is part of another Freshworks product")
  end

  it "requester merge confirm when multiple target users are part of non freshservice accounts" do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    user3 = add_new_user(@account)
    error_user_emails = @user2.email + ", " + user3.email
    allow(Freshid::V2::Models::Account).to receive(:user_accounts_by_email).and_return({ accounts: [ { product_id: '123098456'} ]})
    allow_any_instance_of(Itil::RequestersHelper).to receive(:check_user_is_agent_in_fs).and_return({ agent_emails: [], source_user_not_present: false, deactivated_users: [] })
    request.env["HTTP_ACCEPT"] = "application/javascript"
    post :confirm, params: { parent_user: @user1.id, target: [@user2.id, user3.id], id: @user1.id }
    expect(response.body).to match("Cannot be merged as users #{error_user_emails} are part of another Freshworks product")
  end

  it "requester merge confirm when parent user is not part of other freshservice accounts" do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    allow(Freshid::V2::Models::Account).to receive(:user_accounts_by_email).and_return({ accounts: []})
    allow_any_instance_of(Itil::RequestersHelper).to receive(:check_user_is_agent_in_fs).and_return({ agent_emails: [], source_user_not_present: true, deactivated_users: [] })
    request.env["HTTP_ACCEPT"] = "application/javascript"
    post :confirm, params: { parent_user: @user1.id, target: [@user2.id], id: @user1.id }
    expect(response.body).to match("Cannot be merged as user #{@user1.email} is not part of the other Freshservice accounts in this organization")
  end

  it "requester merge confirm when target user is part of other freshservice account as an agent" do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    sample_user_email2 = @user2.email
    allow(Freshid::V2::Models::Account).to receive(:user_accounts_by_email).and_return({ accounts: []})
    allow_any_instance_of(Itil::RequestersHelper).to receive(:check_user_is_agent_in_fs).and_return({ agent_emails: [sample_user_email2], source_user_not_present: false, deactivated_users: [] })
    request.env["HTTP_ACCEPT"] = "application/javascript"
    post :confirm, params: { parent_user: @user1.id, target: [@user2.id], id: @user1.id }
    expect(response.body).to match("Cannot be merged as #{sample_user_email2} is an agent in another Freshservice account in the same organization.")
  end

  it "requester merge confirm when multiple target users are part of other freshservice accounts as an agent" do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    user3 = add_new_user(@account)
    error_user_emails = @user2.email + ", " + user3.email
    allow(Freshid::V2::Models::Account).to receive(:user_accounts_by_email).and_return({ accounts: []})
    allow_any_instance_of(Itil::RequestersHelper).to receive(:check_user_is_agent_in_fs).and_return({ agent_emails: [@user2.email, user3.email], source_user_not_present: false, deactivated_users: [] })
    request.env["HTTP_ACCEPT"] = "application/javascript"
    post :confirm, params: { parent_user: @user1.id, target: [@user2.id, user3.id], id: @user1.id }
    expect(response.body).to match("Cannot be merged as #{error_user_emails} are agents in another Freshservice account in the same organization.")
  end

  it "requester merge confirm when target user is a deactivated user in other freshservice account" do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    sample_user_email2 = @user2.email
    allow(Freshid::V2::Models::Account).to receive(:user_accounts_by_email).and_return({ accounts: []})
    allow_any_instance_of(Itil::RequestersHelper).to receive(:check_user_is_agent_in_fs).and_return({ agent_emails: [], source_user_not_present: false, deactivated_users: [sample_user_email2] })
    request.env["HTTP_ACCEPT"] = "application/javascript"
    post :confirm, params: { parent_user: @user1.id, target: [@user2.id], id: @user1.id }
    expect(response.body).to match("Cannot be merged as user #{sample_user_email2} is deactivated in other Freshservice accounts in this organization")
  end

  it 'child user email should go to parent user after merging' do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    Sidekiq::Testing.inline! do
      parent_user = add_new_user(@account)
      child_user = add_new_user(@account)
      child_user_email = child_user.email
      post :merge, params: { parent_user: parent_user.id, target: [child_user.id] }
      parent_user.reload
      expect(parent_user.secondary_user_emails.map(&:email).first).to match(child_user_email)
    end
  end

  it 'parent user should be made as department head of departments where child user is head' do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    allow_any_instance_of(Account).to(receive(:organisation).and_return(Organisation.new))
    allow_any_instance_of(Organisation).to(receive(:account_ids).and_return([@account.id]))
    Sidekiq::Testing.inline! do
      parent_user = add_new_user(@account)
      child_user = add_new_user(@account)
      department = create_itil_department
      department.head_id = child_user.id
      department.save
      post :merge, params: { parent_user: parent_user.id, target: [child_user.id] }
      department.reload
      expect(department.head_id).to match(parent_user.id)
    end
  end

  it 'parent user should be made as prime user of departments where child user is prime user' do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    allow_any_instance_of(Account).to(receive(:organisation).and_return(Organisation.new))
    allow_any_instance_of(Organisation).to(receive(:account_ids).and_return([@account.id]))
    Sidekiq::Testing.inline! do
      parent_user = add_new_user(@account)
      child_user = add_new_user(@account)
      department = create_itil_department
      department.prime_user_id = child_user.id
      department.save
      post :merge, params: { parent_user: parent_user.id, target: [child_user.id] }
      department.reload
      expect(department.prime_user_id).to match(parent_user.id)
    end
  end

  it 'child user ticket should be moved to parent after merge' do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    allow_any_instance_of(Account).to(receive(:organisation).and_return(Organisation.new))
    allow_any_instance_of(Organisation).to(receive(:account_ids).and_return([@account.id]))
    Sidekiq::Testing.inline! do
      parent_user = add_new_user(@account)
      child_user = add_new_user(@account)
      test_ticket = create_ticket({ status: 2, requester_id: child_user.id, subject: Faker::Lorem.sentence(word_count: 4) })
      post :merge, params: { parent_user: parent_user.id, target: [child_user.id] }
      test_ticket.reload
      expect(test_ticket.requester_id).to match(parent_user.id)
    end
  end

  it 'child user problem should be moved to parent user after merge' do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    allow_any_instance_of(Account).to(receive(:organisation).and_return(Organisation.new))
    allow_any_instance_of(Organisation).to(receive(:account_ids).and_return([@account.id]))
    Sidekiq::Testing.inline! do
      parent_user = add_new_user(@account)
      child_user = add_new_user(@account)
      test_problem = create_problem({ requester_id: child_user.id })
      post :merge, params: { parent_user: parent_user.id, target: [child_user.id] }
      test_problem.reload
      expect(test_problem.requester_id).to match(parent_user.id)
    end
  end

  it 'should do merge for the org account when there is more than one account in the organisation' do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    allow_any_instance_of(Account).to(receive(:organisation).and_return(Organisation.new))
    parent_user = add_new_user(@account)
    child_user = add_new_user(@account)
    org_account = create_test_account(Faker::Name.name, Faker::Internet.domain_word)
    org_account_parent_user = add_new_user(org_account, {email: parent_user.email})
    org_account_child_user = add_new_user(org_account, {email: child_user.email})
    org_account_child_user_email = org_account_child_user.email
    allow_any_instance_of(Organisation).to(receive(:account_ids).and_return([@account.id, org_account.id]))
    Sidekiq::Testing.inline! do
      post :merge, params: { parent_user: parent_user.id, target: [child_user.id] }
      expect(org_account_parent_user.secondary_user_emails.map(&:email).first).to match(org_account_child_user_email)
    end
  end

  it "requester merge confirm when target users are deactivated user in other freshservice account" do
    allow_any_instance_of(Account).to(receive(:login_with_alias?).and_return(true))
    sample_user_email2 = @user2.email
    user3 = add_new_user(@account)
    user3_email = user3.email
    allow(Freshid::V2::Models::Account).to receive(:user_accounts_by_email).and_return({ accounts: []})
    allow_any_instance_of(Itil::RequestersHelper).to receive(:check_user_is_agent_in_fs).and_return({ agent_emails: [], source_user_not_present: false, deactivated_users: [sample_user_email2, user3_email] })
    request.env["HTTP_ACCEPT"] = "application/javascript"
    post :confirm, params: { parent_user: @user1.id, target: [@user2.id], id: @user1.id }
    expect(response.body).to match("Cannot be merged as users #{sample_user_email2}, #{user3_email} are deactivated in other Freshservice accounts in this organization")
  end
end
