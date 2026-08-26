# frozen_string_literal: true
require 'rails_helper'

RSpec.describe SkillCore::Engine, type: :integration do
  let(:app) { Rails.application }
  let(:engine) { described_class.instance }
  let(:engine_root) { described_class.root }
  let(:app_root) { Rails.application.root }

  before do
    config_double = double('config', paths: { 'db/migrate' => ['/path/to/engine/db/migrate'] })
    allow(config_double.paths['db/migrate']).to receive(:expanded).and_return(['/path/to/engine/db/migrate'])
    allow(engine).to receive(:config).and_return(config_double)
    allow(engine).to receive(:root).and_return(engine_root)
    allow(app).to receive(:root).and_return(app_root)
  end

  describe 'initializer SkillCore Engine' do
    let(:engine_root) { Pathname.new('/path/to/engine') }
    let(:app_root) { Pathname.new('/different/path') }

    before do
      allow_any_instance_of(Object).to receive(:require)
      allow(app).to receive(:attach_)
    end

    it 'loads privileges and attaches engine' do
      expect_any_instance_of(Object).to receive(:require).with("#{engine_root}/config/privileges.rb")
      expect(app).to receive(:attach_).with(engine)
      engine.initializers.find { |init| init.name == 'SkillCore Engine' }.run(app)
    end
  end

  describe 'initializer :append_migrations' do
    let(:engine_root) { Pathname.new('/path/to/engine') }

    context 'when app root matches engine root' do
      let(:app_root) { Pathname.new('/path/to/engine/') }

      it 'does not append migrations' do
        engine.initializers.find { |init| init.name == :append_migrations }.run(app)
      end
    end

    context 'when app root does not match engine root' do
      let(:app_root) { Pathname.new('/different/path') }

      it 'appends migrations' do
        expect(app.config.paths['db/migrate']).to receive(:concat).with(['/path/to/engine/db/migrate'])
        engine.initializers.find { |init| init.name == :append_migrations }.run(app)
      end
    end
  end

  describe "initializer 'skill_core.factories'" do
    let(:skill_core_component_root) { Pathname.new(__dir__).join('../..').expand_path }
    let(:engine_root) { skill_core_component_root }

    let(:factories_init) { described_class.initializers.find { |init| init.name == 'skill_core.factories' } }
    let(:expected_factories_path) { skill_core_component_root.join('spec/factories').to_s }

    it 'appends engine spec/factories to FactoryBot when the initializer runs' do
      expected_path = nil
      skip 'FactoryBot not loaded in this run' unless defined?(FactoryBot)

      expected_path = expected_factories_path
      FactoryBot.definition_file_paths.delete(expected_path)

      factories_init.run(Rails.application)

      expect(FactoryBot.definition_file_paths).to include(expected_path)
    ensure
      FactoryBot.definition_file_paths.delete(expected_path) if defined?(FactoryBot) && expected_path
    end

    it 'does not append when FactoryBot is not defined' do
      original_fb = nil
      skip 'FactoryBot not loaded in this run' unless defined?(FactoryBot)

      original_fb = FactoryBot
      expected_path = expected_factories_path
      original_fb.definition_file_paths.delete(expected_path)

      Object.send(:remove_const, :FactoryBot)
      factories_init.run(Rails.application)

      expect(defined?(FactoryBot)).to be_nil
      expect(original_fb.definition_file_paths).not_to include(expected_path)
    ensure
      Object.const_set(:FactoryBot, original_fb) if original_fb && !defined?(FactoryBot)
    end
  end
end
