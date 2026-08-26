# frozen_string_literal: true
RSpec.describe Problem::Public::SlaService do
  include Itil::ProblemHelper

  context '#update_problems_on_email_toggle' do
    it 'should enqueue a job to update problems' do
      count = Problem::UpdateInBatches.jobs.size
      described_class.new.update_problems_on_email_toggle
      expect(Problem::UpdateInBatches.jobs.size).to eq(count + 1)
    end

    it 'should enqueue a job to update problems with correct params' do
      described_class.new.update_problems_on_email_toggle
      expect(Problem::UpdateInBatches.jobs.last['args'].first['updates_hash']).to eq({ 'is_escalated' => true, 'escalation_level' => Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX })
    end

    it 'should update problems with is_escalated and escalation_level to max' do
      allow(@account).to receive(:problem_status_id_by_sla_timer_from_cache).and_return({ on: @account.problem_statuses.pluck(:status_id), off: [] })
      @account.problems.delete_all
      problems = []
      10.times do |i|
        p = create_problem
        p.assign_attributes(due_by: Time.zone.now - 1.days, status: Account.current.problem_status_id_by_sla_timer_from_cache[:on].sample, updated_at: Time.zone.now - 1.month, deleted: false, manual_dueby: false)
        p.save(validate: false)
        problems << p
      end

      Sidekiq::Testing.inline! do
        described_class.new.update_problems_on_email_toggle
        problems.each do |p|
          expect(p.reload.is_escalated).to eq(true)
          expect(p.reload.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX)
        end
      end
    end

    it 'should not update problems with is_escalated and escalation_level to max for workspace account' do
      @account.problems.delete_all
      @ws = @account.workspaces.create(name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1)
      problems = []
      10.times do |i|
        p = create_problem(workspace_id: @ws.display_id)
        p.assign_attributes(due_by: Time.zone.now - 1.days, status: Account.current.problem_status_id_by_sla_timer_from_cache[:off].sample, updated_at: Time.zone.now - 1.month, deleted: false, manual_dueby: false)
        p.save(validate: false)
        problems << p
      end

      Sidekiq::Testing.inline! do
        described_class.new(current_tenant: @ws).update_problems_on_email_toggle
        problems.each do |p|
          expect(p.reload.is_escalated).to eq(false)
          expect(p.reload.escalation_level).to eq(nil)
        end
      end
    end
  end

  context '#handle_status_sla_timer_update' do
    it 'should call handle_sla_status_off if timer is off and handle_sla_status_on when the timer is on' do
      @account.itil_statuses.visible.where(custom_field_type: 'Itil::ProblemField').find_each do |status|
        object = described_class.new
        if status.sla_timer_on?
          expect(object).to receive(:handle_sla_status_on).with(status)
        else
          expect(object).to receive(:handle_sla_status_off).with(status)
        end
        object.handle_status_sla_timer_update(status)
      end
    end
  end

  context '#handle_sla_status_off' do
    it 'should set problems sla_timer_stopped_at to current time' do
      @account.problems.delete_all
      status = @account.problem_statuses.sample
      problems = []
      10.times do |i|
        p = create_problem
        p.assign_attributes(status: status.status_id, due_by: Time.zone.now + rand(1..10).days)
        p.save(validate: false)
        problems << p
        state = p.problem_state || p.build_problem_state
        state.assign_attributes(sla_timer_stopped_at: nil)
        state.save(validate: false)
        p.reload
      end

      described_class.new.handle_sla_status_off(status)
      problems.each do |p|
        expect(p.reload.problem_state.sla_timer_stopped_at).to be_present
        expect(p.reload.problem_state.sla_timer_stopped_at).to be_within(1.minute).of(Time.zone.now)
      end
    end

    it 'should not set problems sla_timer_stopped_at to current time if already set' do
      @account.problems.delete_all
      status = @account.problem_statuses.sample
      problems = []
      10.times do |i|
        p = create_problem
        p.assign_attributes(status: status.status_id, due_by: Time.zone.now + rand(1..10).days)
        p.save(validate: false)
        problems << p
        state = p.problem_state || p.build_problem_state
        state.assign_attributes(sla_timer_stopped_at: Time.zone.now - 1.days)
        state.save(validate: false)
        p.reload
      end

      described_class.new.handle_sla_status_off(status)
      problems.each do |p|
        expect(p.reload.problem_state.sla_timer_stopped_at).to be_present
        expect(p.reload.problem_state.sla_timer_stopped_at).not_to be_within(1.minute).of(Time.zone.now)
      end
    end
  end

  context '#handle_sla_status_on' do
    it 'should update problems due_by if due_by is greater than sla_timer_stopped_at' do
      @account.problems.delete_all
      status = @account.problem_statuses.sample
      problems = []
      10.times do |i|
        p = create_problem
        p.assign_attributes(status: status.status_id, due_by: Time.zone.now + rand(1..10).days, manual_dueby: false)
        p.save(validate: false)
        problems << p
        state = p.problem_state || p.build_problem_state
        state.assign_attributes(sla_timer_stopped_at: Time.zone.now - 1.days)
        state.save(validate: false)
        p.reload
      end
      count = 0
      allow_any_instance_of(Problem::ServiceObjects::SlaService).to receive(:update_due_by) do
        count += 1
        true
      end
      central_count = 0
      allow_any_instance_of(Itil::Problem).to receive(:push_association_to_central) do
        central_count += 1
        true
      end
      @account.problems.reload
      described_class.new.handle_sla_status_on(status)
      expect(count).to eq(10)
      expect(central_count).to eq(10)
    end

    it 'should not update problems due_by if due_by is less than sla_timer_stopped_at' do
      @account.problems.delete_all
      status = @account.problem_statuses.sample

      10.times do |i|
        p = create_problem
        p.assign_attributes(status: status.status_id, due_by: Time.zone.now + rand(1..10).days, manual_dueby: false)
        p.save(validate: false)
        state = p.problem_state || p.build_problem_state
        state.assign_attributes(sla_timer_stopped_at: Time.zone.now - rand(1..10).days)
        state.save(validate: false)
        p.reload
      end

      count = 0
      allow_any_instance_of(Problem::ServiceObjects::SlaService).to receive(:update_due_by) do
        count += 1
        true
      end
      central_count = 0
      allow_any_instance_of(Itil::Problem).to receive(:push_association_to_central) do
        central_count += 1
        true
      end

      described_class.new.handle_sla_status_on(status)
      expect(count).to eq(10)
      expect(central_count).to eq(10)
    end

    it 'should not update problems due_by if due_by is less than sla_timer_stopped_at' do
      @account.problems.delete_all
      status = @account.problem_statuses.sample

      10.times do |i|
        p = create_problem
        p.assign_attributes(status: status.status_id, due_by: Time.zone.now - rand(1..10).days, manual_dueby: false)
        p.save(validate: false)
        state = p.problem_state || p.build_problem_state
        state.assign_attributes(sla_timer_stopped_at: Time.zone.now + rand(1..10).days)
        state.save(validate: false)
        p.reload
      end
      expect_any_instance_of(Problem::ServiceObjects::SlaService).not_to receive(:update_due_by)
      expect_any_instance_of(Itil::Problem).not_to receive(:push_association_to_central)
      described_class.new.handle_sla_status_on(status)
    end
  end

  context '#escalation_types_info' do
    it 'should return escalation_types_hash' do
      res = described_class.new.send :escalation_types_info
      expect(res).to be_present
      expect(res).to be_a(Hash)
      expect(res.keys).to eq([:resolution_time])
      expect(res[:resolution_time]).to be_a(Hash)
      expect(res[:resolution_time].keys).to eq([:notification_template, :attribute])
      expect(res[:resolution_time][:notification_template]).to be_an_instance_of(Itil::EmailNotification)
      expect(res[:resolution_time][:attribute]).to eq(:due_by)
    end

    it 'should return escalation_types_hash for workspace account' do
      @ws = @account.workspaces.create(name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1)
      @ws.make_current
      @ws.populate_workspace_primary_email
      Current.workspace_creation_seeding = { workspace_id: @ws.display_id }
      SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_PATHS, ['10090w_itil_email_notification.rb'])
      res = described_class.new(current_tenant: @ws).send :escalation_types_info
      expect(res).to be_present
      expect(res).to be_a(Hash)
      expect(res.keys).to eq([:resolution_time])
      expect(res[:resolution_time]).to be_a(Hash)
      expect(res[:resolution_time].keys).to eq([:notification_template, :attribute])
      expect(res[:resolution_time][:notification_template]).to be_an_instance_of(Itil::EmailNotification)
      expect(res[:resolution_time][:attribute]).to eq(:due_by)
    end

    it 'should memoize the result' do
      object = described_class.new
      expect(object.instance_variable_get(:@_escalation_types_info)).to be_nil
      object.escalation_types_info
      expect(object.instance_variable_get(:@_escalation_types_info)).to be_present
      expect(object.instance_variable_get(:@_escalation_types_info)).to be_a(Hash)
    end

    it 'should return nil in notification_template if notification_template is not present' do
      allow_any_instance_of(described_class).to receive(:email_notification_templates).and_return({ resolution_time: nil })
      res = described_class.new.escalation_types_info
      expect(res).to be_present
      expect(res[:resolution_time][:notification_template]).to be_nil
    end
  end

  context '#entities_enumerator_for_escalation' do
    it 'should return enumerator of problems for escalation' do
      @account.problems.delete_all
      status = @account.problem_statuses.where(sla_timer: :on).sample
      10.times do
        c = create_problem
        c.assign_attributes(status: status.status_id, due_by: Time.zone.now - rand(1..10).days, updated_at: 1.month.ago)
        c.save(validate: false)
        c.reload
      end
      @account.itil_changes.reload
      res = described_class.new.entities_enumerator_for_escalation(Time.zone.now)
      expect(res).to be_an_instance_of(Enumerator)
      expect(res.count).to eq(10)
    end

    it 'should return enumerator of problems for escalation for workspace account' do
      @workspace = @account.workspaces.create(name: Faker::Lorem.characters(number: 5), state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
      @account.problems.delete_all
      @workspace.make_current
      status = @account.problem_statuses.where(sla_timer: :on).sample
      10.times do
        c = create_problem(workspace_id: @workspace.display_id)
        c.assign_attributes(status: status.status_id, due_by: Time.zone.now - rand(1..10).days, updated_at: 1.month.ago)
        c.save(validate: false)
        c.reload
      end
      @account.itil_changes.reload
      res = described_class.new(current_tenant: @workspace).entities_enumerator_for_escalation(Time.zone.now)
      expect(res).to be_an_instance_of(Enumerator)
      expect(res.count).to eq(10)
    end

    it 'should not return problems in the enumerator if status is off' do
      @account.problems.delete_all
      status = @account.problem_statuses.where(sla_timer: :off).sample
      allow(@account).to receive(:problem_status_id_by_sla_timer_from_cache).and_return({ on: [], off: @account.problem_statuses.pluck(:status_id) })
      10.times do
        c = create_problem
        c.assign_attributes(status: status.status_id, due_by: Time.zone.now - rand(1..10).days, updated_at: 1.month.ago)
        c.save(validate: false)
        c.reload
      end
      @account.itil_changes.reload
      res = described_class.new.entities_enumerator_for_escalation(Time.zone.now)
      expect(res).to be_an_instance_of(Enumerator)
      expect(res.count).to eq(0)
    end

    it 'should not return problems in the enumerator if due_by is not breached' do
      @account.problems.delete_all
      status = @account.problem_statuses.where(sla_timer: :on).sample
      10.times do
        c = create_problem
        c.assign_attributes(status: status.status_id, due_by: Time.zone.now + rand(1..10).days, updated_at: 1.month.ago)
        c.save(validate: false)
        c.reload
      end
      @account.itil_changes.reload
      res = described_class.new.entities_enumerator_for_escalation(Time.zone.now)
      expect(res).to be_an_instance_of(Enumerator)
      expect(res.count).to eq(0)
    end
  end

  context '#onhold_and_closed_statuses_from_cache' do
    it 'should return statuses from cache' do
      expect(described_class.new.send :onhold_and_closed_statuses_from_cache).to eq(Account.current.problem_status_id_by_sla_timer_from_cache[:off])
    end
  end

  context '#escalation_types_hash' do
    it 'should return escalation_types_hash' do
      res = described_class.new.send :escalation_types_hash
      expect(res).to be_present
      expect(res).to be_a(Hash)
      expect(res.keys).to eq([:resolution_time])
      expect(res[:resolution_time]).to be_a(Hash)
      expect(res[:resolution_time].keys).to eq([:notification_type, :attribute])
      expect(res[:resolution_time][:notification_type]).to be_an_instance_of(Integer)
      expect(res[:resolution_time][:notification_type]).to eq(EmailNotification::PROBLEM_COMPLETION_SLA_VIOLATION)
      expect(res[:resolution_time][:attribute]).to eq(:due_by)
    end

    it 'should return escalation_types_hash for workspace account' do
      @ws = @account.workspaces.create(name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1)
      @ws.make_current
      @ws.populate_workspace_primary_email
      Current.workspace_creation_seeding = { workspace_id: @ws.display_id }
      SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_PATHS, ['10090w_itil_email_notification.rb'])
      res = described_class.new(current_tenant: @ws).send :escalation_types_hash
      expect(res).to be_present
      expect(res).to be_a(Hash)
      expect(res.keys).to eq([:resolution_time])
      expect(res[:resolution_time]).to be_a(Hash)
      expect(res[:resolution_time].keys).to eq([:notification_type, :attribute])
      expect(res[:resolution_time][:notification_type]).to be_an_instance_of(Integer)
      expect(res[:resolution_time][:notification_type]).to eq(EmailNotification::PROBLEM_COMPLETION_SLA_VIOLATION)
      expect(res[:resolution_time][:attribute]).to eq(:due_by)
    end

    it 'should memoize the result' do
      object = described_class.new
      expect(object.instance_variable_get(:@_escalation_types_hash)).to be_nil
      object.send :escalation_types_hash
      expect(object.instance_variable_get(:@_escalation_types_hash)).to be_present
      expect(object.instance_variable_get(:@_escalation_types_hash)).to be_a(Hash)
    end
  end

  context '#notification_types' do
    it 'should return notification_types' do
      res = described_class.new.notification_types
      expect(res).to be_present
      expect(res).to be_a(Array)
      expect(res).to eq([EmailNotification::PROBLEM_COMPLETION_SLA_VIOLATION])
    end

    it 'should memoize the result' do
      object = described_class.new
      expect(object.instance_variable_get(:@_notification_types)).to be_nil
      object.notification_types
      expect(object.instance_variable_get(:@_notification_types)).to be_present
      expect(object.instance_variable_get(:@_notification_types)).to be_a(Array)
    end
  end

  context '#email_notification_templates' do
    it 'should return email_notification_templates' do
      res = described_class.new.email_notification_templates
      expect(res).to be_present
      expect(res).to be_a(Hash)
      expect(res.keys).to eq([EmailNotification::PROBLEM_COMPLETION_SLA_VIOLATION])
      expect(res[EmailNotification::PROBLEM_COMPLETION_SLA_VIOLATION]).to be_a(Array)
      expect(res[EmailNotification::PROBLEM_COMPLETION_SLA_VIOLATION].first).to be_an_instance_of(Itil::EmailNotification)
    end

    it 'should memoize the result' do
      object = described_class.new
      expect(object.instance_variable_get(:@_email_notification_templates)).to be_nil
      object.email_notification_templates
      expect(object.instance_variable_get(:@_email_notification_templates)).to be_present
      expect(object.instance_variable_get(:@_email_notification_templates)).to be_a(Hash)
    end
  end
end
