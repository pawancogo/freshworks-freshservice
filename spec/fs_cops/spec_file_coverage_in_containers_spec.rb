# frozen_string_literal: true

require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../runway/fs_cops/spec_file_coverage_in_containers'

RSpec.describe Runway::FsCops::SpecFileCoverageInContainers, :config, type: :unit do
  include RuboCop::RSpec::ExpectOffense

  let(:message) { 'The new spec file is not added in the spec/containers_with_specs.yml. Add a matching pattern under specs or update the container mapping.' }

  it 'registers an offense when a spec file is not mapped to any container' do
    expect_offense(<<~RUBY, 'spec/controllers/not_mapped_spec.rb')
      RSpec.describe 'Unmapped spec' do
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ #{message}
      end
    RUBY
  end

  it 'does not register an offense when a spec path is explicitly listed in the mapping file' do
    expect_no_offenses(<<~RUBY, 'spec/controllers/users_controller_spec.rb')
      RSpec.describe 'Mapped spec' do
      end
    RUBY
  end

  it 'does not register an offense when a spec path is covered by wildcard patterns' do
    expect_no_offenses(<<~RUBY, 'components/itil/spec/models/coverage_example_spec.rb')
      RSpec.describe 'Wildcard mapped spec' do
      end
    RUBY
  end

  it 'does not register an offense for non-spec files' do
    expect_no_offenses(<<~RUBY, 'app/services/example_service.rb')
      class ExampleService
      end
    RUBY
  end

  context 'when the mapping file does not exist' do
    let(:cop_config) { { 'MappingFile' => 'this/does/not/exist.yml' } }

    it 'registers an offense and warns about the missing file' do
      expect do
        expect_offense(<<~RUBY, 'spec/controllers/any_spec.rb')
          RSpec.describe 'Some spec' do
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ #{message}
          end
        RUBY
      end.to output(/\[SpecFileCoverageInContainers\] Mapping file not found/).to_stderr
    end
  end

  context 'when the mapping file contains invalid YAML' do
    before do
      allow(YAML).to receive(:safe_load).and_raise(
        Psych::SyntaxError.new(nil, 0, 0, 0, 'tab character', nil)
      )
    end

    it 'registers an offense and warns about the YAML parse error' do
      expect do
        expect_offense(<<~RUBY, 'spec/controllers/any_spec.rb')
          RSpec.describe 'Some spec' do
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ #{message}
          end
        RUBY
      end.to output(/\[SpecFileCoverageInContainers\] YAML parse error/).to_stderr
    end
  end
end
