# frozen_string_literal: true
require 'spec_helper'

describe AccountAdditionalSettings::Flags do
  # make_current to reflect flags on Account.current too
  subject { @account.make_current }

  let(:flags) do
    YAML.load_file(Rails.root.join('config/temp_features.yml'))["flags"]
  end

  # Flags listed under required_flags need prerequisite flags enabled; enable_! and thus
  # toggle_! no-op when flag_dependency_met? fails — random sample caused intermittent false.
  let(:flags_without_dependency_guards) do
    deps = AccountAdditionalSettings::Flags::FLAG_DEPENDENCIES
    next flags if deps.blank?

    flags.reject { |f| deps.key?(f.to_s) }
  end

  let(:flag) { flags_without_dependency_guards.sample }

  before { clear_cache(subject) }

  it 'expect methods defined on the subject' do
    flags.each do |f|
      expect(subject).to respond_to("#{f}?")
    end
  end

  it 'enabled flag' do
    with_disabled_state(flag) do
      subject.public_send("enable_#{flag}!")
      expect(subject.public_send("#{flag}?")).to be_truthy
    end
  end

  it 'disabled flag' do
    with_enabled_state(flag) do
      subject.public_send("clear_#{flag}!")
      expect(subject.public_send("#{flag}?")).to be_falsey
    end
  end

  it 'toggle flag in enabled state' do
    with_enabled_state(flag) do
      subject.public_send("toggle_#{flag}!")
      expect(subject.public_send("#{flag}?")).to be_falsey
    end
  end

  it 'toggle flag in disabled state' do
    with_disabled_state(flag) do
      subject.public_send("toggle_#{flag}!")
      expect(subject.public_send("#{flag}?")).to be_truthy
    end
  end

  it 'append_flags with empty state' do

    expect(subject).to receive(:account_additional_settings).never
    expect(subject).to receive(:account_additional_settings_from_cache).never
    ret = subject.append_flags([])

    refute(ret)
  end

  it 'append_flags' do
    with_disabled_state(flag) do
      subject.append_flags(Array(flag))
      subject.account_additional_settings.save!

      expect(subject.public_send("#{flag}?")).to be_truthy
    end
  end

  it 'append_flags skip invalid flag' do
    with_disabled_state(flag) do
      temp_flags = Array(flag).push(w = Faker::Lorem.words(number: 1).join)

      # these assertions can be enabled once memcached runs in jenkins
      # does not work in jenkins because $memcached is nil
      # which raises exception when account_additional_settings is saved
      # and cache is cleared
      # expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(RuntimeError)).once
      expect(temp_flags).to receive(:delete).with(temp_flags.last).once.and_call_original

      subject.append_flags(temp_flags)
      subject.account_additional_settings.save!

      expect(subject.public_send("#{flag}?")).to be_truthy
      expect(subject.account_additional_settings.flags.keys).not_to include(w)
    end
  end

  it 'should clear all flags and set empty hash' do
    with_state do |flags|
      flags.each_key do |f|
        subject.public_send("clear_#{f}!")
      end

      expect(subject.account_additional_settings_from_cache.flags).to eq({})
    end
  end

  it 'should contain JSON_MERGE_PATCH in update sql query for flag enablement case' do
    with_disabled_state(flag) do
      with_stdout_log do
        allow(ActiveRecord::Base.logger).to receive(:info).and_call_original
        subject.public_send("enable_#{flag}!")
        merge_patch_query = /JSON_MERGE_PATCH\(`account_additional_settings`\.`flags`, '{\\"#{flag}\\":true}'\)/
        expect(ActiveRecord::Base.logger).to have_received(:info).with(merge_patch_query)
        expect(subject.public_send("#{flag}?")).to be_truthy
      end
    end
  end

  it 'should contain JSON_MERGE_PATCH in update sql query and flag:null for flag disabled case' do
    with_enabled_state(flag) do
      with_stdout_log do
        allow(ActiveRecord::Base.logger).to receive(:info).and_call_original
        subject.public_send("clear_#{flag}!")
        merge_patch_query = /JSON_MERGE_PATCH\(`account_additional_settings`\.`flags`, '{\\"#{flag}\\":null}'\)/
        expect(ActiveRecord::Base.logger).to have_received(:info).with(merge_patch_query)
        expect(subject.public_send("#{flag}?")).to be_falsey
      end
    end
  end

  context 'with validation' do
    it 'allows hash format' do
      with_enabled_state(flag) do
        expect(subject.public_send("#{flag}?")).to be_truthy
        expect(subject.account_additional_settings.flags).to be_kind_of(Hash)
      end
    end

    it 'allows nil' do
      with_state do |flags|
        save_flags(nil)
        expect(subject.account_additional_settings.flags).to be_nil
      end
    end

    it 'does not allow non-hash format' do
      add = subject.account_additional_settings_from_cache
      previous = add.flags

      expect { add.flags = Array(Faker::Lorem.words(number: 1).join) }.to raise_error
      expect { add.flags = Faker::Lorem.words(number: 1).join }.to raise_error
      expect { add.update(flags: Faker::Lorem.words(number: 1).join) }.to raise_error

      expect(add.flags).to be_eql(previous)
    end

    it 'has validation for non-direct assignments' do
      add = subject.account_additional_settings_from_cache
      previous = add.flags

      add.send(:write_attribute, :flags, Array(Faker::Lorem.words(number: 1).join).to_json)
      # to mimic write
      add.instance_variable_set(:@flags, nil)
      expect(add.save).to be_falsey

      clear_cache(subject)
      expect(subject.account_additional_settings_from_cache.flags).to be_eql(previous)
    end
  end

  private

  def with_disabled_state(flag)
    with_state do |flags|
      save_flags(flags.except(flag))
      yield
    end
  end

  def with_enabled_state(flag)
    with_state do |flags|
      flags[flag] = true
      save_flags(flags)
      yield
    end
  end

  def with_stdout_log
    old_state = ActiveRecord::Base.logger
    ActiveRecord::Base.logger = Logger.new(STDOUT)
    yield
  ensure
    ActiveRecord::Base.logger = old_state
  end

  def with_state
    flags = subject.account_additional_settings.flags || {}
    yield(flags.dup)
  ensure
    save_flags(flags)
  end

  def save_flags(flags)
    subject.account_additional_settings.flags = flags.presence
    subject.account_additional_settings.save
  end

  def clear_cache(subject)
    subject.clear_account_additional_settings_from_cache
  end
end
