# frozen_string_literal: true
module Csat
  RSpec.describe DowngradeWorker, type: :worker do
    let(:account) { @account.make_current }
    let(:user) { User.first }
    let(:workspace) { Account.current.workspaces.primary_workspace }
    let(:survey_trigger) do
      FactoryBot.build(
        :csat_survey_trigger,
        account: account,
        workspace: workspace,
        user: user,
        created_by: user.id,
        updated_by: user.id,
        active: true
      )
    end

    let(:schedule) do
      {
        'start_date' => Faker::Time.forward(days: 5).iso8601,
        'end_date' => Faker::Time.forward(days: 20).iso8601,
        'schedule_time' => '20:10',
        'frequency' => 'weeks',
        'interval' => '2',
        'day_list' => %w(MONDAY WEDNESDAY),
        'ends_after' => 10
      }
    end

    let(:scheduled_trigger) do
      FactoryBot.create(
        :csat_scheduled_trigger,
        account: account,
        workspace: workspace,
        user: user,
        created_by: user.id,
        updated_by: user.id,
        config: { 'schedule' => schedule },
        active: true
      )
    end

    describe '#perform' do
      it 'should execute and log error when survey serv API call fails' do
        allow_any_instance_of(Subscription).to receive(:plan_name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:starter])
        allow_any_instance_of(Csat::SurveyService).to receive(:call).and_return({ success: false })
        described_class.new.perform({})
      end

      it 'should execute successfully when survey serv API call succeeds' do
        allow_any_instance_of(Subscription).to receive(:plan_name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:starter])
        allow_any_instance_of(Csat::SurveyService).to receive(:call).and_return({ 'surveys' => [{ 'id': 'survey_id', 'workspace_id': 'workspace_id' }] })
        described_class.new.perform({})
      end

      it 'should execute successfully when survey serv API call succeeds with pagination' do
        allow_any_instance_of(Subscription).to receive(:plan_name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:starter])
        allow(Csat::SurveyService).to receive(:call).and_return({ 'surveys' => [{ 'id': 'survey_id', 'workspace_id': 'workspace_id' }], meta: { 'next' => { 'href' => 'https://something.com/?next_token=dummy' } } }, { 'surveys' => [{ 'id': 'survey_id', 'workspace_id': 'workspace_id' }] })
        described_class.new.perform({})
      end

      it 'should not fetch surveys/make changes when subscription has pro/enterprise plan' do
        allow_any_instance_of(Subscription).to receive(:plan_name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:enterprise])
        expect(Csat::SurveyService).to_not receive(:call)
        described_class.new.perform({})
      end

      it 'should disable scheduled trigger when subscription does not have pro/enterprise plan' do
        allow_any_instance_of(Subscription).to receive(:plan_name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:starter])
        allow(Csat::SurveyService).to receive(:call).and_return({ 'surveys' => [{ 'id': 'survey_id', 'workspace_id': 'workspace_id' }], meta: { 'next' => { 'href' => 'https://something.com/?next_token=dummy' } } }, { 'surveys' => [{ 'id': 'survey_id', 'workspace_id': 'workspace_id' }] })

        transactional = survey_trigger
        transactional.save!

        scheduled = scheduled_trigger
        scheduled.save!

        expect(transactional.active).to be_truthy
        expect(scheduled.active).to be_truthy

        described_class.new.perform({})
        transactional.reload
        scheduled.reload

        expect(transactional.active).to be_truthy
        expect(scheduled.active).to be_falsey
      end

      it 'should not disable scheduled trigger when subscription has pro/enterprise plan' do
        allow_any_instance_of(Subscription).to receive(:plan_name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:enterprise])

        transactional = survey_trigger
        transactional.save!

        scheduled = scheduled_trigger
        scheduled.save!

        expect(transactional.active).to be_truthy
        expect(scheduled.active).to be_truthy

        described_class.new.perform({})
        transactional.reload
        scheduled.reload

        expect(transactional.active).to be_truthy
        expect(scheduled.active).to be_truthy
      end
    end
  end
end
