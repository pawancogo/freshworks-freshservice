# frozen_string_literal: true
require 'spec_helper'
describe SubscriptionNotifier do

  [:subscription_changes_scheduled, :subscription_scheduled_changes_removed, :subscription_change_request_reminder].each do |method_name|
    it "should send mail when #{method_name}" do
      mail_response = described_class.send(method_name, @account, {})
      trans_opts = (method_name == :subscription_change_request_reminder) ? { next_renewal_at: @account.subscription.next_renewal_at.to_fs(:long_day).squeeze(' ') } : {}
      expect(mail_response.subject).to eql(I18n.t("accounts.cancel.#{method_name}.email.subject", **trans_opts))
      expect(mail_response.to).to eql(@account.account_managers.map(&:email))
    end
  end

  [:subscription_changes_scheduled, :subscription_scheduled_changes_removed, :subscription_change_request_reminder].each do |method_name|
    it "should send mail when #{method_name}" do
      ::Subscription::CloudTypes.set_current_as(:esm)
      @account.subscription.subscription_plan_id = 17
      @account.subscription.save(validate: false)
      mail_response = described_class.send(method_name, @account, {})
      trans_opts = (method_name == :subscription_change_request_reminder) ? { next_renewal_at: @account.subscription.next_renewal_at.to_fs(:long_day).squeeze(' ') } : {}
      trans_opts[:product_name] = 'Freshservice for Business Teams'
      expect(mail_response.subject).to eql(CustomTranslate.by_cloud_strategy("accounts.cancel.#{method_name}.email.subject", **trans_opts))
      expect(mail_response.to).to eql(@account.account_managers.map(&:email))
    end
  end

  [:subscription_changes_scheduled, :subscription_scheduled_changes_removed, :subscription_change_request_reminder, :subscription_changes_scheduled].each do |method_name|
    it "should send mail when #{method_name} for msps account" do
      @account.subscription.subscription_plan_id = 16
      @account.subscription.save(validate: false)
      mail_response = described_class.send(method_name, @account, {})
      trans_opts = (method_name == :subscription_change_request_reminder) ? { next_renewal_at: @account.subscription.next_renewal_at.to_fs(:long_day).squeeze(' ') } : {}
      trans_subject = (method_name == :subscription_change_request_reminder) ? "accounts.cancel.#{method_name}.email.subject" : "accounts.cancel.#{method_name}.email.subject_msp"
      expect(mail_response.subject).to eql(I18n.t("#{trans_subject}", **trans_opts))
      expect(mail_response.to).to eql(@account.account_managers.map(&:email))
    end
  end

  it 'should send mail when there is a failure in subscription creation' do
    allow(Rails.env).to receive(:staging?).and_return false
    mail_response = described_class.subscription_creation_failure(@account.id, 'Test', {})
    expect(mail_response.subject).to eql("#{Rails.env.capitalize} Subscription creation failure for account - #{@account.id} [#{PodConfig['CURRENT_POD']}]")
    expect(mail_response.to.join(',')).to eql(EmailHelper::PRICING_TEAM)
    expect(mail_response.multipart?).to be_eql true # true when attachment is present
  end

  it 'should send mail on internal team member when there is a failure in subscription creation' do
    allow(Rails.env).to receive(:staging?).and_return true
    mail_response = described_class.subscription_creation_failure(@account.id, 'Test', {})
    expect(mail_response.subject).to eql("#{Rails.env.capitalize} Subscription creation failure for account - #{@account.id} [#{PodConfig['CURRENT_POD']}]")
    expect(mail_response.to.join(',')).to eql('bharath.padmanaban@freshworks.com,arvinthraaj.kathirvel@freshworks.com,anil.kumar@freshworks.com')
    expect(mail_response.multipart?).to be_eql true # true when attachment is present
  end

  it 'should send mail on internal team member when there is a subscription error' do
    mail_response = described_class.sub_error({})
    expect(mail_response.subject).to eql('Error in Subscription module for ')
    expect(mail_response.to.join(',')).to eql('kiran@freshdesk.com')
    expect(mail_response.multipart?).to be_eql false # true when attachment is present
  end

  it 'should send mail on internal team member when there is a subscription error with full domain' do
    mail_response = described_class.sub_error({full_domain: 'kiran@freshdesk.com'})
    expect(mail_response.subject).to eql('Error in Subscription module for ')
    expect(mail_response.to.join(',')).to eql('kiran@freshdesk.com')
    expect(mail_response.multipart?).to be_eql false # true when attachment is present
  end

  it 'should send mail on when welcome to the app' do
    mail_response = described_class.welcome(@account)
    expect(mail_response.subject).to eql("Welcome to #{Freshservice::Support.support_name}!")
    expect(mail_response.to.join(',')).to eql(@account.admin_email)
    expect(mail_response.multipart?).to be_eql false # true when attachment is present
  end

  it 'should send mail on when trial expiring' do
    allow(Rails.env).to receive(:production?).and_return true
    mail_response = described_class.trial_expiring(@account.users.first, @account.subscription, trail_end = nil)
    expect(mail_response.subject).to eql("Your #{Freshservice::Support.support_name} trial expires in #{trail_end}")
    expect(mail_response.to.join(',')).to eql(@account.users.first.email)
    expect(mail_response.multipart?).to be_eql false # true when attachment is present
  end

  it 'should send mail on when there is a charge failure' do
    @account.subscription.agent_limit = 0
    mail_response = described_class.charge_failure(@account.subscription)
    expect(mail_response.subject).to eql("Your #{Freshservice::Support.support_name} renewal failed")
    expect(mail_response.to.join(',')).to eql(@account.subscription.invoice_emails.first)
    expect(mail_response.multipart?).to be_eql false # true when attachment is present
  end

  it 'should send mail on when there is a charge receipt' do
    subscription_payment = SubscriptionPayment.new()
    subscription_payment.account_id = @account.id
    subscription_payment.subscription_id = @account.subscription.id
    subscription_payment.save
    subscription_payment.subscription.agent_limit = 2
    subscription_payment.subscription.amount = 10
    mail_response = described_class.charge_receipt(subscription_payment)
    expect(mail_response.subject).to eql("Your #{Freshservice::Support.support_name} invoice")
    expect(mail_response.to.join(',')).to eql(@account.subscription.invoice_emails.first)
    expect(mail_response.multipart?).to be_eql false # true when attachment is present
  end

  it 'should send mail on when there is a day pass receipt' do
    subscription_payment = SubscriptionPayment.new()
    subscription_payment.account_id = @account.id
    subscription_payment.subscription_id = @account.subscription.id
    subscription_payment.save
    subscription_payment.subscription.agent_limit = 2
    subscription_payment.subscription.amount = 10
    mail_response = described_class.day_pass_receipt(2, subscription_payment)
    expect(mail_response.subject).to eql("Your #{Freshservice::Support.support_name} invoice")
    expect(mail_response.to.join(',')).to eql(@account.subscription.invoice_emails.first)
    expect(mail_response.multipart?).to be_eql false # true when attachment is present
  end

  it 'should send mail on when there is a misc receipt' do
    subscription_payment = SubscriptionPayment.new()
    subscription_payment.account_id = @account.id
    subscription_payment.subscription_id = @account.subscription.id
    subscription_payment.save
    subscription_payment.subscription.agent_limit = 2
    subscription_payment.subscription.amount = 10
    mail_response = described_class.misc_receipt(subscription_payment, 'subscription_payment')
    expect(mail_response.subject).to eql("Your #{Freshservice::Support.support_name} invoice")
    expect(mail_response.to.join(',')).to eql(@account.subscription.invoice_emails.first)
    expect(mail_response.multipart?).to be_eql false # true when attachment is present
  end

  it 'should send mail on when there is a account deleted' do
    mail_response = described_class.account_deleted(@account, {})
    expect(mail_response.subject).to eql("#{@account.full_domain} is deleted")
    expect(mail_response.to.join(',')).to eql(Freshservice::Support.email)
    expect(mail_response.multipart?).to be_eql false # true when attachment is present
  end

  it 'should send mail on when there a requested for upgrade yir' do
    mail_response = described_class.requested_for_upgrade_yir(@account, @account.users.first)
    expect(mail_response.subject).to eql('Freshservice-Upsell: 2019 New Year Video Campaign ' + "[#{account.full_domain}]" )
    expect(mail_response.to.join(',')).to eql(Freshservice::Support.email)
    expect(mail_response.multipart?).to be_eql false # true when attachment is present
  end

  it 'should send mail on when there is a downgraded to sprout' do
    mail_response = described_class.downgraded_to_sprout(@account, {}, @account.subscription.plan_name, {})
    expect(mail_response.subject).to eql("#{account.full_domain} has downgraded to sprout")
    expect(mail_response.to.join(',')).to eql(Freshservice::Support.email)
    expect(mail_response.multipart?).to be_eql false # true when attachment is present
  end

  it 'should send mail on for the feedback' do
    feedback = {feedback_subject: 'feedback_subject'}
    mail_response = described_class.get_feedback(@account, @account.users.first, feedback)
    expect(mail_response.subject).to eql(feedback[:feedback_subject] + 'Feedback from ' + "#{account.full_domain}")
    expect(mail_response.to.join(',')).to eql(Freshservice::Support.email)
    expect(mail_response.multipart?).to be_eql false
  end

  it 'should send mail on for ITAM pricing change query' do
    mail_response = described_class.send_asset_pricing_query(@account, @account.users.first)
    expect(mail_response.subject).to eql("FS ITAM pricing change query from #{@account.name}(#{@account.id})")
    expect(mail_response.to.join(',')).to eql(Freshservice::Support.email)
    expect(mail_response.multipart?).to be_eql false
  end

  it 'should send mail on when admin spam watcher blocked' do
    mail_response = described_class.admin_spam_watcher_blocked(@account)
    expect(mail_response.headers).to eql({})
    expect(mail_response.to.join(',')).to eql('sample@freshservice.com')
    expect(mail_response.multipart?).to be_eql false
  end

  it 'should send mail on when there is a subscription downgraded' do
    subscription = @account.subscription
    old_subscription = subscription
    old_subscription.subscription_plan_id = subscription.subscription_plan_id - 1
    mail_response = described_class.subscription_downgraded(@account.subscription, old_subscription)
    expect(mail_response.to.join(',')).to eql(Freshservice::Support.email)
    expect(mail_response.multipart?).to be_eql false
  end

  it 'should send a notify trial subscription if trial activated' do
    trial_subscription = ExplorePlan::TrialSubscription.create({account_id: @account.id, trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS[:growth], ends_at: '2023-02-02 10:10'})
    allow_any_instance_of(Account).to receive(:trial_subscriptions).and_return([trial_subscription])
    mail_response = described_class.trial_subscription_notify(@account, nil , true, :trial_activated)
    expect(mail_response.to.join(',')).to eql(AppConfig['try_higher_plan_email'][Rails.env].to_s)
    expect(mail_response.multipart?).to be_eql false
  end

  it 'should send a notify trial subscription if trial expired' do
    trial_subscription = ExplorePlan::TrialSubscription.create({account_id: @account.id, trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS[:growth], ends_at: '2023-02-02 10:10'})
    allow_any_instance_of(Account).to receive(:trial_subscriptions).and_return([trial_subscription])
    mail_response = described_class.trial_subscription_notify(@account, nil , true, :trial_expired)
    expect(mail_response.to.join(',')).to eql(AppConfig['try_higher_plan_email'][Rails.env].to_s)
    expect(mail_response.multipart?).to be_eql false
  end

  it 'should send a notify trial subscription if trial_expired and not supported' do
    trial_subscription = ExplorePlan::TrialSubscription.create({account_id: @account.id, trial_plan: SubscriptionPlan::SUBSCRIPTION_PLANS[:growth], ends_at: '2023-02-02 10:10'})
    allow_any_instance_of(Account).to receive(:trial_subscriptions).and_return([trial_subscription])
    mail_response = described_class.trial_subscription_notify(@account, nil , false, :trial_expired)
    expect(mail_response.from.split(',').last.last).to eql(Freshservice::Support.email)
    expect(mail_response.multipart?).to be_eql false
  end

  it 'send mail for yammer auth failure' do
    mail_response = described_class.send_yammer_auth_failure(@account)
    expect(mail_response.to.join(',')).to eql('sample@freshservice.com')
    expect(mail_response.multipart?).to be_eql false
  end

  it 'send mail account restriction notify' do
    mail_response = described_class.acc_restriction_notify(@account, @account.users.first)
    expect(mail_response.to.join(',')).to eql('pramod.babu@freshworks.com,anbazhagan.mathiazhagan@freshworks.com')
    expect(mail_response.multipart?).to be_eql false
  end

  it 'send mail account restriction notify with not restricted state' do
    mail_response = described_class.acc_restriction_notify(@account, @account.users.first, 'active')
    expect(mail_response.to.join(',')).to eql('pramod.babu@freshworks.com,anbazhagan.mathiazhagan@freshworks.com')
    expect(mail_response.multipart?).to be_eql false
  end

  it 'should setup the mail headers' do
    mail_response = described_class.new.send(:setup_email, @account.users.first, 'sample', @account.users.first, @account.id, 'Trial Expiring')
    expect(mail_response[:to]).to eql(@account.users.first.email)
    expect(mail_response[:from]).to eql(@account.users.first.email)
    expect(mail_response[:subject]).to eql('sample')
  end

  it 'send mail on admin account cancelled TC-61804424' do
    mail_response = described_class.admin_account_cancelled(@account, ['sample@sample.com'])
    expect(mail_response.to.join(',')).to eql('sample@sample.com')
    expect(mail_response.multipart?).to be_eql false
  end

  [:cancellation, :downgrade].each do |elem|
    ["account_#{elem}_scheduled", "scheduled_#{elem}_removed", "#{elem}_request_reminder"].each do |method_name|
      it "should send mail when #{method_name}" do
        next if method_name == 'cancellation_request_reminder'
        allow(::Config).to receive(:scheduled_subscription_config).and_return({subscription_plan_id: SubscriptionPlan::SUBSCRIPTION_PLANS[:growth]})
        mail_response = described_class.send(method_name, @account, {})
        expect(mail_response.to.join(',')).to eql(account.account_managers.map(&:email).join(','))
      end
    end
  end

  it 'send mail for subscription resync failure' do
    allow(Rails.env).to receive(:production?).and_return true
    mail_response = described_class.subscription_resync_failure(@account, 'Subscription_Resync_Failure for account', {})
    expect(mail_response.to.join(',')).to eql('nexus-alert@freshservice.com')
    expect(mail_response.multipart?).to be_eql true
  end

  it 'send mail for invalid essentials plan change' do
    mail_response = described_class.invalid_essentials_plan_change(@account, {subscription: {plan_id: 'businessteampro_monthly'}})
    expect(mail_response.to.join(',')).to eql('bharath.padmanaban@freshworks.com,arvinthraaj.kathirvel@freshworks.com,pritha.mohan@freshworks.com')
    expect(mail_response.multipart?).to be_eql false
  end

  it 'send mail for invalid essentials plan change if prod environment' do
    allow(Rails.env).to receive(:production?).and_return true
    mail_response = described_class.invalid_essentials_plan_change(@account, {subscription: {plan_id: 'businessteampro_monthly'}})
    expect(mail_response.to.join(',')).to eql('product-billing-incidents@freshworks.com')
    expect(mail_response.multipart?).to be_eql false
  end

  it 'send mail for invalid essentials plan change when subscription changes scheduled' do
    allow(Rails.env).to receive(:production?).and_return true
    mail_response = described_class.invalid_essentials_plan_change(@account, {subscription: {plan_id: 'businessteampro_monthly'}, subscription_changes_scheduled: true})
    expect(mail_response.to.join(',')).to eql('product-billing-incidents@freshworks.com')
    expect(mail_response.multipart?).to be_eql false
  end

  it 'send demo email' do
    mail_response = described_class.demo_email(@account, @account.users.first)
    expect(mail_response.to.join(',')).to eql(Freshservice::Support.email)
    expect(mail_response.multipart?).to be_eql false
  end

  it 'send mail for api pack addon update' do
    mail_response = described_class.api_pack_addon_update(@account, 'failed', 10)
    expect(mail_response.to.join(',')).to eql('helpdesk@dummyportal')
    expect(mail_response.multipart?).to be_eql false
  end
end
