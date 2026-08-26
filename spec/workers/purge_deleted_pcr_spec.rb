require 'spec_helper'

describe PurgeDeletedPcr, type: :service do
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper

  setup :activate_authlogic

  @itil_elements = ["release","change", "problem"]

  @itil_elements.each do |item|
    describe "#{item} purge:" do

      before(:each) do
        @test_items_id = Array.new
        @test_items = Array.new
        5.times{
          test_item = send("create_#{item}",{:requester_id => @agent.id})
          test_item.deleted = 1
          date = (Date.today - 7.months).to_s
          test_item.updated_at = date
          test_item.save
          @test_items.push(test_item)
          @test_items_id.push(test_item.display_id)
        }
      end

      after(:each) do
        @account.make_current
      end

      it "should purge the deleted #{item} 6 months old" do
        timezone = @account.time_zone
        time_zone_utc = 0
        Timezone::Constants::UTC.each_pair{ |x,k| break time_zone_utc = x if k.include? timezone }
        MigrationTemplates.process('job_for_all_shards', {klass: 'PurgeDeletedPcr', set_queue: :purge_pcr, retry: 0, current_hour: time_zone_utc, raise_exception: true})
        RunMigrationTemplate.drain
        expect(Itil.const_get(item.camelize).where(display_id: @test_items_id).count).to be_eql(0)
      end

      it "should delete the #{item} associated notes" do
        # Mock the evaluate_assoc_update_at_condition method to always return false so that the parent entity updated_at is not updated so purge will include the parent entity
        allow_any_instance_of(Itil::Note).to receive(:evaluate_assoc_update_at_condition).and_return(false)
        notes_id = Array.new
        @test_items.each do |test_item|
          5.times{
            note = test_item.notes.build(:user_id => @agent.id, :body => Faker::Lorem.paragraph, :to_emails => [Faker::Internet.email])
            note.save
            notes_id.push(note.id)
          }
          date = (Time.zone.today - 7.months).to_s
          test_item.updated_at = date
          test_item.save
        end
        expect(@account.itil_notes.where(id: notes_id).count).to be_eql(25)
        timezone = @account.time_zone
        time_zone_utc = 0
        Timezone::Constants::UTC.each_pair{ |x,k| break time_zone_utc = x if k.include? timezone }
        MigrationTemplates.process('job_for_all_shards', {klass: 'PurgeDeletedPcr', set_queue: :purge_pcr, retry: 0, current_hour: time_zone_utc, raise_exception: true})
        RunMigrationTemplate.drain
        expect(Itil.const_get(item.camelize).where(display_id: @test_items_id).count).to be_eql(0)
        expect(@account.itil_notes.where(id: notes_id).count).to be_eql(0)
      end

      it "should delete the #{item} associated tasks" do
        # Mock the evaluate_assoc_update_at_condition method to always return false so that the parent entity updated_at is not updated so purge will include the parent entity
        allow_any_instance_of(Itil::ItTask).to receive(:evaluate_assoc_update_at_condition).and_return(false)
        tasks_id = Array.new
        @test_items.each do |test_item|
          5.times{
            task = test_item.itil_tasks.build(:user_id => @agent.id,:title => "#{Faker::Lorem.sentence(word_count: 2)}")
            task.set_ola_policy(true)
            task.save
            tasks_id.push(task.id)
          }
          date = (Time.zone.today - 7.months).to_s
          test_item.updated_at = date
          test_item.save
        end
        expect(@account.itil_tasks.where(id: tasks_id).count).to be_eql(25)
        timezone = @account.time_zone
        time_zone_utc = 0
        Timezone::Constants::UTC.each_pair{ |x,k| break time_zone_utc = x if k.include? timezone }
        MigrationTemplates.process('job_for_all_shards', {klass: 'PurgeDeletedPcr', set_queue: :purge_pcr, retry: 0, current_hour: time_zone_utc, raise_exception: true})
        RunMigrationTemplate.drain
        expect(Itil.const_get(item.camelize).where(display_id: @test_items_id).count).to be_eql(0)
        expect(@account.itil_tasks.where(id: tasks_id).count).to be_eql(0)
      end

      context 'with soft-deleted tasks' do
        before(:each) do
          # Mock the evaluate_assoc_update_at_condition method to always return false so that the parent entity updated_at is not updated so purge will include the parent entity
          allow_any_instance_of(Itil::ItTask).to receive(:evaluate_assoc_update_at_condition).and_return(false)
          @soft_deleted_tasks_id = []
          @test_items.each do |test_item|
            5.times do
              task = test_item.itil_tasks.build(user_id: @agent.id, title: Faker::Lorem.sentence(word_count: 2))
              task.set_ola_policy(true)
              task.save
              # Mark task as soft-deleted
              task.deleted = true
              task.save
              @soft_deleted_tasks_id.push(task.id)
            end
            date = (Time.zone.today - 7.months).to_s
            test_item.updated_at = date
            test_item.save
          end
        end

        it "should delete the #{item} associated soft-deleted tasks" do
          # Verify tasks exist but are hidden by default scope on parent entity
          expect(@test_items.sum { |test_item| test_item.itil_tasks.where(id: @soft_deleted_tasks_id).count }).to be_eql(0)
          expect(@test_items.sum { |test_item| test_item.all_itil_tasks.where(id: @soft_deleted_tasks_id).count }).to be_eql(25)
          timezone = @account.time_zone
          time_zone_utc = 0
          Timezone::Constants::UTC.each_pair { |x, k| break time_zone_utc = x if k.include? timezone }
          MigrationTemplates.process('job_for_all_shards', { klass: 'PurgeDeletedPcr', set_queue: :purge_pcr, retry: 0, current_hour: time_zone_utc, raise_exception: true })
          RunMigrationTemplate.drain
          expect(Itil.const_get(item.camelize).where(display_id: @test_items_id).count).to be_eql(0)
          # Verify soft-deleted tasks are also purged (parent is destroyed, query directly)
          expect(Itil::ItTask.unscoped.where(id: @soft_deleted_tasks_id).count).to be_eql(0)
        end
      end

    end
  end
end
