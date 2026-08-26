# frozen_string_literal: true
RSpec.describe AccountSignup::Executor do

  before(:each) do
    allow_any_instance_of(Subscription).to receive(:push_to_ubx).and_return(true)
  end

  after(:each) do
    @account.subscription.cloud_type = nil
    @account.subscription.save(validate: false)
    @account.subscription.reload
  end

  it 'should only persist cloud_type is ESM and if no template_type_id' do
    cloud_type_params = { name: 'ESM' }
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ESM' })
  end

  it 'should persist cloud_type and template_type id' do
    cloud_type_params = { name: 'ESM', template_type: 'hr' }
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ESM', 'template_type_id' => template_type_id(:hr) })
  end

  it 'should persist cloud type and template type id if cloud_type is IT and not template type is given' do
    allow_any_instance_of(described_class).to receive(:workspace_name).and_return('IT WS 1')
    cloud_type_params = { name: 'ITSM' }
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ITSM', 'template_type_id' => template_type_id(:it) })
  end

  it 'should persist default cloud type params in case of no cloud type params' do
    allow_any_instance_of(described_class).to receive(:workspace_name).and_return('IT WS 2')
    described_class.new(params: { cloud_type: {} }).execute
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ITSM', 'template_type_id' => template_type_id(:it) })
  end

  it 'should persist default ITSM cloud type params in case of generic signup' do
    allow_any_instance_of(described_class).to receive(:workspace_name).and_return('IT WS 3')
    described_class.new(params: { cloud_type: {}, signup_mode: 'generic' }).execute
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ITSM', 'template_type_id' => template_type_id(:it) })
  end

  it 'should also persist msp true if msp is given' do
    cloud_type_params = { name: 'ITSM', msp: true }
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ITSM', 'template_type_id' => template_type_id(:it), 'msp' => true })
  end

  it 'should create subscription in essentials if cloud type is in ESM' do
    cloud_type_params = { name: 'ESM', msp: false, template_type: 'hr' }
    allow_any_instance_of(described_class).to receive(:create_primary_ws).and_return(true)
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.plan_id).to eq(17)
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ESM', 'template_type_id' => template_type_id(:hr) })
  end

  it 'should create subscription in enterprise if cloud type is in ITSM and msp' do
    cloud_type_params = { name: 'ITSM', msp: true, template_type: 'it' }
    allow_any_instance_of(described_class).to receive(:create_primary_ws).and_return(true)
    allow_any_instance_of(Account).to receive(:freshid_v2_key_exists?).and_return(true)
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.plan_id).to eq(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise])
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ITSM', 'template_type_id' => template_type_id(:it), 'msp' => true })
  end

  it 'should create subscription in enterprise if cloud type is in ITSM and mamsp' do
    cloud_type_params = { name: 'ITSM', msp: false, template_type: 'it' }
    allow_any_instance_of(described_class).to receive(:create_primary_ws).and_return(true)
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.plan_id).to eq(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise])
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ITSM', 'template_type_id' => template_type_id(:it) })
  end

  it 'should not allow any other params other than whitelisted' do
    cloud_type_params = { name: 'ITSM', msp: false, template_type: 'it', sample_param: true }
    allow_any_instance_of(described_class).to receive(:create_primary_ws).and_return(true)
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.plan_id).to eq(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise])
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ITSM', 'template_type_id' => template_type_id(:it) })
  end

  it 'should not allow IT template type in ESM cloud type' do
    allow_any_instance_of(described_class).to receive(:workspace_name).and_return('IT WS 4')
    cloud_type_params = { name: 'ESM', msp: false, template_type: 'it' }
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ITSM', 'template_type_id' => template_type_id(:it) })
  end

  # to cover branches and lines.
  it 'should not add workflow orchestration limit if wf orch feature is not present' do
    cloud_type_params = { name: 'ITSM', msp: false, template_type: 'it' }
    allow_any_instance_of(Account).to receive(:workflow_orchestration?).and_return(false)
    allow_any_instance_of(described_class).to receive(:create_primary_ws).and_return(true)
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.plan_id).to eq(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise])
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ITSM', 'template_type_id' => template_type_id(:it) })
  end

  it 'should seed skipped fixtures based on cloud type' do
    stub_const("Signup::SKIPPED_FIXTURES_ESM_SIGNUP", ['001a_roles_itsm.rb', '001b_roles_esm.rb'])
    cloud_type_params = { name: 'ITSM', msp: false, template_type: 'it' }
    allow_any_instance_of(Subscription).to receive(:cloud_type).and_return(nil)
    allow_any_instance_of(described_class).to receive(:create_primary_ws).and_return(true)
    allow(SeedFu::PopulateSeed).to receive(:populate).and_return(true)
    described_class.new(params: { cloud_type: cloud_type_params }).execute
  end

  it 'should seed fr project if fid org v2 is enabled' do
    cloud_type_params = { name: 'ITSM', msp: false, template_type: 'it' }
    allow_any_instance_of(described_class).to receive(:create_primary_ws).and_return(true)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.features_included?(:fr_project))
  end

  it 'should log exception and raise again' do
    cloud_type_params = { name: 'ITSM', msp: false, template_type: 'it' }
    allow_any_instance_of(described_class).to receive(:perform_subscription_actions).and_raise(RuntimeError.new)
    expect(Rails.logger).to receive(:tagged).with("SignupExecutorFailure-#{@account.id}")
    expect { described_class.new(params: { cloud_type: cloud_type_params }).execute }.to raise_error(RuntimeError)
  end

  it 'should land on ITSM cloud_type name for invalid cloud type' do
    allow_any_instance_of(described_class).to receive(:workspace_name).and_return('IT WS 5')
    cloud_type_params = { name: 'ITESM', msp: false, template_type: 'it' }
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ITSM', 'template_type_id' => template_type_id(:it) })
  end

  it 'should create all purpose primary workspace for marketing template_type' do
    cloud_type_params = { name: 'ESM', msp: false, template_type: 'marketing' }
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.cloud_type).to eq({ 'name' => 'ESM', 'template_type_id' => template_type_id(:all_purpose) })
  end

  it 'should create workspace in after ESM is known and template type id is known in the second thread' do
    Workspace.destroy_all
    sub = @account.subscription
    sub.cloud_type = { name: 'ESM' }
    sub.save
    allow_any_instance_of(described_class).to receive(:workspace_name).and_return('HR WS 1')
    cloud_type_params = { name: 'ESM', msp: false, template_type: 'hr' }
    allow(SeedFu::PopulateSeed).to receive(:populate).and_return(true)
    described_class.new(params: { cloud_type: cloud_type_params }).execute
    expect(@account.subscription.reload.cloud_type).to eq({ 'name' => 'ESM', 'template_type_id' => template_type_id(:hr) })
    expect(Workspace.primary_workspace.template_type).to eq(template_type_id(:hr))
  end

  def template_type_id(template_type)
    Workspace::TEMPLATE_TYPE[template_type]
  end
end
