# frozen_string_literal: true

require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../../runway/fs_cops/integration_spec/mandate_helper_and_type'

RSpec.describe Runway::FsCops::IntegrationSpec::MandateHelperAndType, type: :cop do
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  context 'when file is an integration spec' do
    before do
      allow(cop).to receive(:integration_spec_file?).and_return(true)
    end

    context 'with correct type metadata and helper' do
      it 'registers no offense' do
        expect_no_offenses(<<~RUBY)
          require 'integration_spec_helper'

          RSpec.describe 'My Integration Test', type: :request do
            it 'does something' do
              expect(true).to be true
            end
          end
        RUBY
      end
    end

    context 'with missing type metadata' do
      it 'registers an offense for missing type metadata' do
        expect_offense(<<~RUBY)
          require 'integration_spec_helper'

          RSpec.describe 'My Integration Test' do
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ IntegrationSpec/MandateHelperAndType: Integration spec file must include `type: :request` metadata.
            it 'does something' do
              expect(true).to be true
            end
          end
        RUBY
      end
    end

    context 'with incorrect type metadata' do
      it 'registers an offense for incorrect type metadata' do
        expect_offense(<<~RUBY)
          require 'integration_spec_helper'

          RSpec.describe 'My Integration Test', type: :model do
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ IntegrationSpec/MandateHelperAndType: Integration spec file must include `type: :request` metadata.
            it 'does something' do
              expect(true).to be true
            end
          end
        RUBY
      end
    end

    context 'with rails_helper' do
      it 'registers an offense for using rails_helper' do
        expect_offense(<<~RUBY)
          require 'rails_helper'
          ^^^^^^^^^^^^^^^^^^^^^^ IntegrationSpec/MandateHelperAndType: Integration spec file should require `integration_spec_helper` instead of `rails_helper`.

          RSpec.describe 'My Integration Test', type: :request do
            it 'does something' do
              expect(true).to be true
            end
          end
        RUBY
      end
    end

    context 'with spec_helper_selector' do
      it 'registers an offense for using spec_helper_selector' do
        expect_offense(<<~RUBY)
          require 'spec_helper_selector'
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ IntegrationSpec/MandateHelperAndType: Integration spec file should require `integration_spec_helper` instead of `spec_helper_selector`.

          RSpec.describe 'My Integration Test', type: :request do
            it 'does something' do
              expect(true).to be true
            end
          end
        RUBY
      end
    end

    context 'with spec_helper' do
      it 'registers an offense for using spec_helper' do
        expect_offense(<<~RUBY)
          require 'spec_helper'
          ^^^^^^^^^^^^^^^^^^^^^ IntegrationSpec/MandateHelperAndType: Integration spec file should require `integration_spec_helper` instead of `spec_helper`.

          RSpec.describe 'My Integration Test', type: :request do
            it 'does something' do
              expect(true).to be true
            end
          end
        RUBY
      end
    end

    context 'with require_relative and rails_helper' do
      it 'registers an offense for using rails_helper' do
        expect_offense(<<~RUBY)
          require_relative '../../rails_helper'
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ IntegrationSpec/MandateHelperAndType: Integration spec file should require `integration_spec_helper` instead of `rails_helper`.

          RSpec.describe 'My Integration Test', type: :request do
            it 'does something' do
              expect(true).to be true
            end
          end
        RUBY
      end
    end

    context 'with both missing type metadata and incorrect helper' do
      it 'registers offenses for both' do
        expect_offense(<<~RUBY)
          require 'rails_helper'
          ^^^^^^^^^^^^^^^^^^^^^^ IntegrationSpec/MandateHelperAndType: Integration spec file should require `integration_spec_helper` instead of `rails_helper`.

          RSpec.describe 'My Integration Test' do
          ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ IntegrationSpec/MandateHelperAndType: Integration spec file must include `type: :request` metadata.
            it 'does something' do
              expect(true).to be true
            end
          end
        RUBY
      end
    end
  end

  context 'when file is not an integration spec' do
    before do
      allow(cop).to receive(:integration_spec_file?).and_return(false)
    end

    it 'registers no offense for missing type metadata or using rails_helper' do
      expect_no_offenses(<<~RUBY)
        require 'rails_helper'

        RSpec.describe 'My Unit Test' do
          it 'does something' do
            expect(true).to be true
          end
        end
      RUBY
    end
  end
end
