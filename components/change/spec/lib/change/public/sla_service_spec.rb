# frozen_string_literal: true
RSpec.describe Change::Public::SlaService do
  include Itil::ChangeHelper

  context '#update_changes_on_email_toggle' do

    it 'should enqueue a job to update changes' do
      count = Change::UpdateInBatches.jobs.size
      described_class.new.update_changes_on_email_toggle
      expect(Change::UpdateInBatches.jobs.size).to eq(count + 1)
    end

    it 'should enqueue a job to update changes with correct arguments' do
      described_class.new.update_changes_on_email_toggle
      expect(Change::UpdateInBatches.jobs.last['args'].first['updates_hash']).to eq({ 'is_escalated' => true, 'escalation_level' => Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX })
    end

    it 'should update changes with is_escalated true and escalation level to max' do
      @account.itil_changes.delete_all
      changes = []
      10.times do
        c = create_change
        c.assign_attributes(due_by: 1.day.ago, status: Account.current.change_status_id_by_sla_timer_from_cache[:on].sample, updated_at: 1.month.ago, deleted: false)
        c.save(validate: false)
        changes << c
      end
      Sidekiq::Testing.inline! do
        described_class.new.update_changes_on_email_toggle
        changes.each do |c|
          c.reload
          expect(c.is_escalated).to be_truthy
          expect(c.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX)
        end
      end
    end

    it 'should update changes with is_escalated true and escalation level to max for workspace account' do
      @workspace = @account.workspaces.create(name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1)
      @workspace.itil_changes.delete_all
      changes = []
      10.times do
        c = create_change({ workspace_id: @workspace.display_id })
        c.assign_attributes(due_by: 1.day.ago, status: Account.current.change_status_id_by_sla_timer_from_cache[:on].sample, updated_at: 1.month.ago)
        c.save(validate: false)
        changes << c
      end
      Sidekiq::Testing.inline! do
        described_class.new(current_tenant: @workspace).update_changes_on_email_toggle
        changes.each do |c|
          c.reload
          expect(c.is_escalated).to be_truthy
          expect(c.escalation_level).to eq(Helpdesk::SlaPolicy::ESCALATION_LEVELS_MAX)
        end
      end
    end

  end

  context '#handle_status_sla_timer_update' do

    it "should call handle_slas_status_on when sla_timer is on and handle_slas_status_on when timer is off" do
      @account.itil_statuses.where(custom_field_type: 'Itil::ChangeField').each do |status|
        service_object = described_class.new
        if status.sla_timer_on?
          expect(service_object).to receive(:handle_sla_status_on).with(status)
        else
          expect(service_object).to receive(:handle_sla_status_off).with(status)
        end
        service_object.handle_status_sla_timer_update(status)
      end
    end
  end

  context '#handle_sla_status_off' do

    it 'should set changes sla_timer_stopped_at to current time' do
      @account.itil_changes.delete_all
      status = @account.itil_statuses.where(custom_field_type: 'Itil::ChangeField').sample
      10.times do
        c = create_change
        c.assign_attributes(status: status.status_id, due_by: Time.zone.now + rand(1..10).days)
        c.save(validate: false)
        state = c.change_state ? c.change_state : c.build_change_state
        state.sla_timer_stopped_at = nil
        state.save(validate: false)
        c.reload
      end
      @account.itil_changes.reload
      current_time = Time.zone.now
      described_class.new.handle_sla_status_off(status)
      @account.itil_changes.where(status: status.status_id).each do |c|
        c.change_state.reload
        expect(c.change_state.sla_timer_stopped_at.to_fs(:db) >= current_time.to_fs(:db)).to be_truthy
      end
    end

    it 'should not set changes sla_timer_stopped_at to current time if already set' do
      @account.itil_changes.delete_all
      status = @account.itil_statuses.where(custom_field_type: 'Itil::ChangeField').sample
      10.times do
        c = create_change
        c.assign_attributes(status: status.status_id, due_by: Time.zone.now + rand(1..10).days)
        c.save(validate: false)
        state = c.change_state ? c.change_state : c.build_change_state
        state.sla_timer_stopped_at = Time.zone.now - rand(1..10).days
        state.save(validate: false)
        c.reload
      end
      @account.itil_changes.reload

      described_class.new.handle_sla_status_off(status)
      @account.itil_changes.where(status: status.status_id).each do |c|
        c.change_state.reload
        expect(c.change_state.sla_timer_stopped_at.to_fs(:db) < Time.zone.now.to_fs(:db)).to be_truthy
      end
    end
  end

  context '#handle_sla_status_on' do

    it 'should update changes due_by if due_by is greater than sla_timer_stopped_at and sla_timer_stopped_at is not nil' do
      @account.itil_changes.delete_all
      status = @account.itil_statuses.where(custom_field_type: 'Itil::ChangeField').sample
      10.times do
        c = create_change
        state = c.change_state ? c.change_state : c.build_change_state
        state.save(validate: false) if state.new_record?
        sla_timer_stopped_at_value = Time.zone.now - rand(1..10).days
        state.update_column(:sla_timer_stopped_at, sla_timer_stopped_at_value)
        due_by_value = Time.zone.now + rand(1..10).days
        c.update_columns(status: status.status_id, due_by: due_by_value)
        c.reload
      end
      count = 0
      allow_any_instance_of(Change::ServiceObjects::SlaService).to receive(:update_due_by) do
        count += 1
        true
      end
      central_count = 0
      allow_any_instance_of(Itil::Change).to receive(:push_association_to_central) do
        central_count += 1
        true
      end
      @account.itil_changes.reload
      described_class.new.handle_sla_status_on(status)
      expect(count).to eq(10)
      expect(central_count).to eq(10)
    end

    it 'should not update changes due_by if due_by is less than sla_timer_stopped_at' do
      @account.itil_changes.delete_all
      status = @account.itil_statuses.where(custom_field_type: 'Itil::ChangeField').sample
      10.times do
        c = create_change
        state = c.change_state ? c.change_state : c.build_change_state
        state.sla_timer_stopped_at = Time.zone.now + rand(1..10).days
        state.save(validate: false)
        c.assign_attributes(status: status.status_id, due_by: Time.zone.now - rand(1..10).days)
        c.save(validate: false)
        c.reload
      end
      @account.itil_changes.reload
      expect_any_instance_of(Change::ServiceObjects::SlaService).not_to receive(:update_due_by)
      expect_any_instance_of(Itil::Change).not_to receive(:push_association_to_central)
      described_class.new.handle_sla_status_on(status)
    end
  end

  context '#escalation_types_info' do

    it 'should return escalation_types_info hash' do
      res = described_class.new.escalation_types_info
      expect(res.keys).to eq([:resolution_time])
      expect(res[:resolution_time].keys).to eq([:notification_template, :attribute])
      expect(res[:resolution_time][:notification_template]).to be_an_instance_of(Itil::EmailNotification)
      expect(res[:resolution_time][:attribute]).to eq(:due_by)
    end

    it 'should return escalation_types_info hash for workspace account' do
      @workspace = @account.workspaces.create(name: Faker::Lorem.characters(number: 5), account_id: @account.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it], primary: 1)
      @workspace.make_current
      @workspace.populate_workspace_primary_email
      Current.workspace_creation_seeding = { workspace_id: @workspace.display_id }
      SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_PATHS, ['10090w_itil_email_notification.rb'])
      res = described_class.new(current_tenant: @workspace).escalation_types_info
      expect(res.keys).to eq([:resolution_time])
      expect(res[:resolution_time].keys).to eq([:notification_template, :attribute])
      expect(res[:resolution_time][:notification_template]).to be_an_instance_of(Itil::EmailNotification)
      expect(res[:resolution_time][:attribute]).to eq(:due_by)
    end

    it 'should memoize escalation_types_info' do
      service_object = described_class.new
      first_call = service_object.escalation_types_info
      second_call = service_object.escalation_types_info
      expect(first_call.object_id).to eq(second_call.object_id)
    end

    it 'should return nil in notification_template if email notification templates of notification_type returns nil for escalation_types_info' do
      allow_any_instance_of(described_class).to receive(:email_notification_templates).and_return({ resolution_time: nil })
      res = described_class.new.escalation_types_info
      expect(res[:resolution_time][:notification_template]).to be_nil
    end
  end

  context '#entities_enumerator_for_escalation' do

    it 'should return changes enumerator for escalation' do
      @account.itil_changes.delete_all
      status = @account.itil_statuses.where(custom_field_type: 'Itil::ChangeField', sla_timer: :on).sample
      10.times do
        c = create_change
        c.assign_attributes(status: status.status_id, due_by: Time.zone.now - rand(1..10).days, updated_at: 1.month.ago)
        c.save(validate: false)
        c.reload
      end
      @account.itil_changes.reload
      res = described_class.new.entities_enumerator_for_escalation(Time.zone.now)
      expect(res).to be_an_instance_of(Enumerator)
      expect(res.count).to eq(10)
    end

    it 'should return changes enumerator for escalation for workspace account' do
      @workspace = @account.workspaces.create(name: Faker::Lorem.characters(number: 5), state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:it])
      @workspace.itil_changes.delete_all
      @workspace.make_current
      status = @account.itil_statuses.where(custom_field_type: 'Itil::ChangeField', sla_timer: :on).sample
      10.times do
        c = create_change({ workspace_id: @workspace.display_id })
        c.assign_attributes(status: status.status_id, due_by: Time.zone.now - rand(1..10).days, updated_at: 1.month.ago)
        c.save(validate: false)
        c.reload
      end
      @workspace.itil_changes.reload
      res = described_class.new(current_tenant: @workspace).entities_enumerator_for_escalation(Time.zone.now)
      expect(res).to be_an_instance_of(Enumerator)
      expect(res.count).to eq(10)
    end

    it 'should not return changes in the enumerator if condition not satisfied' do
      @account.itil_changes.delete_all
      status = @account.itil_statuses.where(custom_field_type: 'Itil::ChangeField', sla_timer: :on).sample
      10.times do
        c = create_change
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

    it 'should return onhold and closed statuses from cache' do
      res = described_class.new.send(:onhold_and_closed_statuses_from_cache)
      expect(res).to be_an_instance_of(Array)
      expect(res).to eq(@account.change_status_id_by_sla_timer_from_cache[:off])
    end
  end

  context '#escalation_types_hash' do

    it 'should return escalation_types_hash' do
      res = described_class.new.send(:escalation_types_hash)
      expect(res).to be_an_instance_of(Hash)
      expect(res.keys).to eq([:resolution_time])
      expect(res[:resolution_time].keys).to eq([:notification_type, :attribute])
      expect(res[:resolution_time][:notification_type]).to eq(EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION)
      expect(res[:resolution_time][:attribute]).to eq(:due_by)
    end
  end

  context '#notification_types' do

    it 'should return notification_types' do
      res = described_class.new.send(:notification_types)
      expect(res).to be_an_instance_of(Array)
      expect(res).to eq([EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION])
    end
  end

  context '#email_notification_templates' do

    it 'should return email_notification_templates' do
      res = described_class.new.send(:email_notification_templates)
      expect(res).to be_an_instance_of(Hash)
      expect(res.first[0]).to eq(EmailNotification::CHANGE_COMPLETION_SLA_VIOLATION)
      expect(res.first[1]).to be_an_instance_of(Array)
      expect(res.first[1].first).to be_an_instance_of(Itil::EmailNotification)
    end

    it 'should memoize email_notification_templates' do
      service_object = described_class.new
      first_call = service_object.send(:email_notification_templates)
      second_call = service_object.send(:email_notification_templates)
      expect(first_call.object_id).to eq(second_call.object_id)
    end
  end

end
