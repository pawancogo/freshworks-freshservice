# frozen_string_literal: true

require_relative '../spec_helper'

RSpec.describe RiskProfiles::Engine, type: :integration do
  let(:app) { Rails.application }
  let(:engine) { described_class.instance }

  before do
    config_double = double('config', paths: { 'db/migrate' => ['/path/to/engine/db/migrate'] })
    allow(config_double.paths['db/migrate']).to receive(:expanded).and_return(['/path/to/engine/db/migrate'])
    allow(engine).to receive(:config).and_return(config_double)
    allow(engine).to receive(:root).and_return(engine_root)
    allow(app).to receive(:root).and_return(app_root)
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
end
