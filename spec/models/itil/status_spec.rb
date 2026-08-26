# frozen_string_literal: true
require_relative '../../spec_helper'

describe Itil::Status do
  let(:field) { @account.change_fields.detect { |f| f.field_type == 'default_status' } }
  let(:problem_field) { @account.problem_fields.detect { |f| f.field_type == 'default_status' } }

  context 'sandbox sync central cases' do
    it 'should push to central when trigger_post_sb_modified' do
      count = FreshPipe.jobs.count
      obj = described_class.change_statuses.sample
      obj.name = Faker::Lorem.word
      obj.trigger_sb_post_modified
      expect(FreshPipe.jobs.count == count + 1)
    end

    it 'should push to central when trigger_post_sb_added' do
      count = FreshPipe.jobs.count
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20))
      status.save
      status.trigger_sb_post_added
      expect(FreshPipe.jobs.count == count + 1)
    end

    it 'should push to central when trigger_post_sb_deleted' do
      count = FreshPipe.jobs.count
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20))
      status.save
      status.destroy
      status.trigger_sb_post_deleted
      expect(FreshPipe.jobs.count == count + 1)
    end
  end

  context '#validate_sla_timer' do
    shared_examples 'SLA timer validation' do |statuses_method, module_name, default_statuses, default_sla_timer, non_customizable_sla_status|
      it 'should allow to update sla_timer for status except non customizable sla_status' do
        @account.send(statuses_method).where.not(status_id: non_customizable_sla_status).each do |status|
          status.sla_timer = described_class::SLA_TIMER.keys.sample
          status.save
          expect(status.errors[:sla_timer].empty?).to be_truthy
        end
      end

      it 'should not allow to update sla_timer for non customizable sla_status' do
        @account.send(statuses_method).where(status_id: non_customizable_sla_status).each do |status|
          status.sla_timer = (described_class::SLA_TIMER.keys - [status.sla_timer.to_sym]).sample
          status.save
          expect(status.errors[:sla_timer].empty?).to be_falsey
        end
      end

      it 'should not validate sla_timer when default seeding' do
        @account.send(statuses_method).delete_all
        field = @account.send("#{module_name.downcase}_fields").find_by(field_type: 'default_status')
        expect do
          Itil::Status.seed_many(:account_id, :status_id, :custom_field_id,
                                 default_statuses.each_with_index.inject([]) do |arr, (hash, index)|
                                   arr << { status_id: hash[0], name: I18n.t("itil.#{module_name.downcase}.status.#{hash[1]}"),
                                            is_default: true, account_id: @account.id, custom_field_id: field.id,
                                            custom_field_type: "Itil::#{module_name}Field", position: index + 1, sla_timer: default_sla_timer[hash[0]] }
                                 end)
        end.not_to raise_error
        expect(@account.send(statuses_method).reload).not_to be_empty
      end
    end

    describe 'Change Module' do
      before do
        allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      end

      it_behaves_like 'SLA timer validation', :change_statuses, 'Change', Itil::ChangeConstants::DEFAULT_STATUSES, Itil::ChangeConstants::DEFAULT_SLA_TIMER, Itil::ChangeConstants::NON_CUSTOMIZABLE_SLA_STATUS
    end

    describe 'Problem Module' do
      before do
        allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
      end

      it_behaves_like 'SLA timer validation', :problem_statuses, 'Problem', Itil::ProblemConstants::DEFAULT_STATUSES, Itil::ProblemConstants::DEFAULT_SLA_TIMER, Itil::ProblemConstants::NON_CUSTOMIZABLE_SLA_STATUS
    end

    describe 'Problem Module with customizable/non customizable sla status' do
      before do
        allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
      end

      it 'should allow to update sla_timer for custom statuses' do
        problem_custom_status = FactoryBot.build(:itil_status, itil_custom_field: problem_field, is_default: false, custom_field_type: 'Itil::ProblemField', status_id: 6)
        allow(problem_custom_status).to receive(:sla_timer_changed?).and_return(true)
        problem_custom_status.valid?
        expect(problem_custom_status.errors[:sla_timer].empty?).to be_truthy
      end

      it 'should not allow to update sla_timer for default and non customizable sla_status' do
        default_problem_status = @account.problem_statuses.find_by(is_default: true, status_id: Itil::ProblemConstants::NON_CUSTOMIZABLE_SLA_STATUS)
        allow(default_problem_status).to receive(:sla_timer_changed?).and_return(true)
        default_problem_status.valid?
        expect(default_problem_status.errors[:sla_timer].empty?).to be_falsey
      end
    end

    describe 'Release Module' do
      let(:release_field) { @account.release_fields.detect { |f| f.field_type == 'default_status' } }
      before do
        allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
      end

      it 'should not allow to update sla_timer for custom statuses' do
        release_custom_status = FactoryBot.build(:itil_status, itil_custom_field: release_field, is_default: false, custom_field_type: 'Itil::ReleaseField', status_id: rand(10..20))
        allow(release_custom_status).to receive(:sla_timer_changed?).and_return(true)
        release_custom_status.valid?
        expect(release_custom_status.errors[:sla_timer].empty?).to be_falsey
      end
    end
  end

  context '#sla_timer_cache' do
    shared_examples 'SLA timer cache' do |mod|

      it 'should clear sla_timer_cache when status is deleted' do
        status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: described_class::SLA_TIMER.keys.sample)
        status.save
        expect_any_instance_of(Account).to receive('clear_' + mod + '_status_id_by_sla_timer_cache').and_call_original
        status.destroy
      end

      it 'should return status_id_by_sla_timer_from_cache with keys on and off' do
        status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: described_class::SLA_TIMER.keys.sample)
        status.save
        expect(@account.send(mod + '_status_id_by_sla_timer_from_cache').keys).to eq(%i[on off])
        expect(@account.send(mod + '_status_id_by_sla_timer_from_cache')[status.sla_timer.to_sym]).to include(status.status_id)
      end

      it 'should clear sla_timer_cache when status is created with sla_timer on' do
        expect_any_instance_of(Account).to receive('clear_' + mod + '_status_id_by_sla_timer_cache').and_call_original
        status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: :on)
        status.save
      end
    end

    context '#change_sla_timer_cache' do
      it_behaves_like 'SLA timer cache', 'change'
    end

    context '#problem_sla_timer_cache' do
      let(:field) { @account.problem_fields.detect { |f| f.field_type == 'default_status' } }
      it_behaves_like 'SLA timer cache', 'problem'
    end
  end

  context '#serializable_hash' do
    shared_examples 'serializable hash' do
      it 'should return sla_timer as integer' do
        status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: described_class::SLA_TIMER.keys.sample)
        status.save
        expect(status.serializable_hash['sla_timer']).to be_a(Integer)
      end

      it 'should return serializable_hash though sla_timer as nil' do
        status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20))
        status.sla_timer = nil
        status.save(validate: false)
        expect(status.reload.serializable_hash['sla_timer']).to be_nil
      end
    end

    context '#change_serializable_hash' do
      it_behaves_like 'serializable hash', :change_statuses
    end

    context '#problem_serializable_hash' do
      let(:field) { @account.problem_fields.detect { |f| f.field_type == 'default_status' } }
      it_behaves_like 'serializable hash', :problem_statuses
    end
  end

  shared_examples 'update_sla_module' do |mod|
    before do

      allow(SidekiqWorker).to receive(:enqueue).and_call_original
    end

    it 'should call update_sla_module when sla_timer is updated' do
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: described_class::SLA_TIMER.keys.sample)
      status.save
      status.reload
      expect(status).to receive(:update_sla_module).and_return(true)
      status.sla_timer = (described_class::SLA_TIMER.keys - [status.sla_timer.to_sym]).sample
      status.save(validate: false)
    end

    it 'should not enqueue sidekiq worker when custom_field_type is Itil::ReleaseField' do
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: described_class::SLA_TIMER.keys.sample)
      status.save
      status.reload
      count = 0
      allow(SidekiqWorker).to receive(:enqueue).with(Itil::StatusSlaTimerUpdate, { id: status.id }) do
        count += 1
      end
      status.custom_field_type = 'Itil::ReleaseField'
      status.save(validate: false)
      expect(count).to eq(0)
    end

    it 'should not enqueue sidekiq worker when account.mod_sla_policy_enabled? is false' do
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: described_class::SLA_TIMER.keys.sample)
      status.save
      status.reload
      count = 0
      allow(SidekiqWorker).to receive(:enqueue).with(Itil::StatusSlaTimerUpdate, { id: status.id }) do
        count += 1
      end
      allow_any_instance_of(Account).to receive(mod + '_sla_policy_enabled?').and_return(false)
      status.sla_timer = described_class::SLA_TIMER.keys.sample
      status.save(validate: false)
      expect(count).to eq(0)
    end

    it 'should not enqueue sidekiq worker when status is destroyed' do
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: described_class::SLA_TIMER.keys.sample)
      status.save
      status.reload
      count = 0
      allow(SidekiqWorker).to receive(:enqueue).with(Itil::StatusSlaTimerUpdate, { id: status.id }) do
        count += 1
      end
      status.sla_timer = (described_class::SLA_TIMER.keys - [status.sla_timer.to_sym]).sample
      status.destroy
      expect(count).to eq(0)
    end

    it 'should not enqueue sidekiq worker when status is soft deleted' do
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: described_class::SLA_TIMER.keys.sample)
      status.save
      status.reload
      count = 0
      allow(SidekiqWorker).to receive(:enqueue).with(Itil::StatusSlaTimerUpdate, { id: status.id }) do
        count += 1
      end
      status.sla_timer = (described_class::SLA_TIMER.keys - [status.sla_timer.to_sym]).sample
      status.deleted = true
      status.save(validate: false)
      expect(count).to eq(0)
    end

    it 'should not enqueue sidekiq worker when sla_timer is not changed' do
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: described_class::SLA_TIMER.keys.sample)
      status.save
      status.reload
      count = 0
      allow(SidekiqWorker).to receive(:enqueue).with(Itil::StatusSlaTimerUpdate, { id: status.id }) do
        count += 1
      end
      status.name = Faker::Lorem.characters(number: 10)
      status.save(validate: false)
      expect(count).to eq(0)
    end

    it 'should enqueue sidekiq worker when sla_timer is changed' do
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: described_class::SLA_TIMER.keys.sample)
      status.save
      status.reload
      count = 0
      allow(SidekiqWorker).to receive(:enqueue).with(Itil::StatusSlaTimerUpdate, { id: status.id }) do
        count += 1
      end
      status.sla_timer = (described_class::SLA_TIMER.keys - [status.sla_timer.to_sym]).sample
      status.save(validate: false)
      expect(count).to eq(1)
      # to not enqueue worker for release field
      status.custom_field_type = 'Itil::ReleaseField'
      status.save(validate: false)
      expect(count).to eq(1)
    end
  end

  context 'Update association ES' do
    it 'should enqueue bulk search reindex job for change/release association when there is update in name' do
      status = field.itil_statuses.build(name: Faker::Lorem.word, position: rand(7..20), status_id: rand(7..20), sla_timer: described_class::SLA_TIMER.keys.sample)
      status.save
      status.reload
      Sidekiq::Testing.fake! do
        Sidekiq::Worker.clear_all
        status.update(name: Faker::Lorem.words(number: 2).join(' '))
        es_bulk_jobs = Sidekiq::Worker.jobs.select { |job| job['queue'] == 'es_bulk_index' }
        expect(es_bulk_jobs.size).to be_eql(2) # one each for change and release
      end
    end
  end

  context '#change_update_sla_module' do
    before do
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(false)
    end
    it_behaves_like 'update_sla_module', 'change'
  end

  context '#problem_update_sla_module' do
    let(:field) { @account.problem_fields.detect { |f| f.field_type == 'default_status' } }
    before do
      allow_any_instance_of(Account).to receive(:problem_sla_policy_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(false)
    end

    it_behaves_like 'update_sla_module', 'problem'
  end

  describe 'id_generator_options redis_key_proc' do
    let(:redis_key_proc) { Itil::Status.id_generator_redis_key_proc }

    def call_proc_with_record_and_capture(record, account_id: 4242)
      captured = []
      allow(Account.current).to receive(:id).and_return(account_id)
      allow(Redis::RedisKeys).to receive(:key) do |key_type, value|
        captured << [key_type, value]
        "PREFIX:#{value}"
      end
      result = redis_key_proc.call(record)
      [result, captured]
    end

    it 'passes changefield_display_id and Account.current.id for change module statuses' do
      record = Struct.new(:custom_field_type).new('Itil::ChangeField')
      result, captured = call_proc_with_record_and_capture(record)
      expect(captured).to eq([[:changefield_display_id, 4242]])
      expect(result).to eq('PREFIX:4242')
    end

    it 'passes problemfield_display_id and Account.current.id for problem module statuses' do
      record = Struct.new(:custom_field_type).new('Itil::ProblemField')
      result, captured = call_proc_with_record_and_capture(record)
      expect(captured).to eq([[:problemfield_display_id, 4242]])
      expect(result).to eq('PREFIX:4242')
    end

    it 'passes releasefield_display_id and Account.current.id for release module statuses' do
      record = Struct.new(:custom_field_type).new('Itil::ReleaseField')
      result, captured = call_proc_with_record_and_capture(record)
      expect(captured).to eq([[:releasefield_display_id, 4242]])
      expect(result).to eq('PREFIX:4242')
    end
  end
end
