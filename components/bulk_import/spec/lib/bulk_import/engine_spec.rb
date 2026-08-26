# frozen_string_literal: true

require 'spec_helper'

RSpec.describe BulkImport::Engine, type: :unit do
  describe 'engine configuration' do
    it 'is a Rails engine' do
      expect(described_class.superclass).to eq(::Rails::Engine)
    end
  end

  describe 'initializers' do
    it 'has BulkImport Engine initializer' do
      initializer_names = described_class.initializers.map(&:name)
      expect(initializer_names).to include('BulkImport Engine')
    end

    it 'has append_migrations initializer' do
      initializer_names = described_class.initializers.map(&:name)
      expect(initializer_names).to include(:append_migrations)
    end

    it 'BulkImport Engine initializer is configured correctly' do
      bulk_import_initializer = described_class.initializers.find { |i| i.name == 'BulkImport Engine' }
      expect(bulk_import_initializer).not_to be_nil
      expect(bulk_import_initializer.name).to eq('BulkImport Engine')
    end

    describe 'BulkImport Engine initializer execution' do
      let(:bulk_import_initializer) { described_class.initializers.find { |i| i.name == 'BulkImport Engine' } }

      it 'loads privileges configuration and attaches to Rails application' do
        # Mock the attach_ method to prevent actual attachment
        allow(Rails.application).to receive(:attach_)

        # Execute the initializer
        expect { bulk_import_initializer.block.call }.not_to raise_error

      end

      it 'attaches engine to Rails application' do
        # Mock require to prevent loading privileges again
        allow_any_instance_of(Object).to receive(:require)

        expect(Rails.application).to receive(:attach_)

        bulk_import_initializer.block.call
      end

    end

    it 'append_migrations initializer is configured correctly' do
      append_migrations_initializer = described_class.initializers.find { |i| i.name == :append_migrations }
      expect(append_migrations_initializer).not_to be_nil
      expect(append_migrations_initializer.name).to eq(:append_migrations)
    end

    describe 'append_migrations initializer execution' do
      let(:app) { double('Rails::Application') }
      let(:config) { double('Config') }
      let(:paths_double) { double('Paths') }
      let(:engine_config) { double('Config') }
      let(:engine_paths) { double('Paths', expanded: ['/engine/db/migrate']) }
      let(:engine_instance) { described_class.instance }
      let(:append_migrations_initializer) { described_class.initializers.find { |i| i.name == :append_migrations } }

      before do
        allow(app).to receive(:config).and_return(config)
        allow(config).to receive(:paths).and_return({ 'db/migrate' => paths_double })
        allow(engine_instance).to receive(:config).and_return(engine_config)
        allow(engine_config).to receive(:paths).and_return({ 'db/migrate' => engine_paths })
      end

      context 'when app root does not match engine root' do
        let(:engine_root) { double('Path', to_s: '/engine/root') }
        let(:app_root) { double('Path', to_s: '/different/root') }

        before do
          allow(engine_instance).to receive(:root).and_return(engine_root)
          allow(app).to receive(:root).and_return(app_root)
        end

        it 'appends migrations to app config' do
          expect(paths_double).to receive(:concat).with(['/engine/db/migrate'])
          engine_instance.instance_exec(app, &append_migrations_initializer.block)
        end
      end

      context 'when app root matches engine root' do
        let(:engine_root) { double('Path', to_s: '/engine/root') }
        let(:app_root) { double('Path', to_s: '/engine/root/') }

        before do
          allow(engine_instance).to receive(:root).and_return(engine_root)
          allow(app).to receive(:root).and_return(app_root)
        end

        it 'does not append migrations to app config' do
          expect(paths_double).not_to receive(:concat)
          engine_instance.instance_exec(app, &append_migrations_initializer.block)
        end
      end
    end
  end
end
