# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Export::Util, type: :unit do
  # Test via a class that includes the module so we can call generate_file_path
  let(:dummy_class) do
    Class.new do
      include Export::Util
    end
  end
  let(:subject_instance) { dummy_class.new }

  describe '#generate_file_path' do
    let(:rails_root) { '/tmp/rails_app' }
    let(:account_id) { 42 }
    let(:frozen_time) { Time.zone.parse('2025-03-18 14:30:00') }

    before do
      allow(Rails).to receive(:root).and_return(Pathname.new(rails_root))
      allow(Account).to receive(:current).and_return(double('Account', id: account_id))
      allow(Time.zone).to receive(:now).and_return(frozen_time)
      allow(FileUtils).to receive(:mkdir_p)
    end

    it 'builds path with tmp/export, account id, and type' do
      path = subject_instance.generate_file_path('ticket', 'csv')
      expect(path).to start_with("#{rails_root}/tmp/export/#{account_id}/ticket/")
    end

    it 'uses type pluralized in the filename' do
      path = subject_instance.generate_file_path('ticket', 'csv')
      expect(File.basename(path)).to include('tickets-')
    end

    it 'includes timestamp in format Month-DD-YYYY-HH:MM' do
      path = subject_instance.generate_file_path('ticket', 'csv')
      expect(path).to match(/March-18-2025-14:30\.csv\z/)
    end

    it 'uses the given format as file extension' do
      expect(subject_instance.generate_file_path('user', 'csv')).to end_with('.csv')
      expect(subject_instance.generate_file_path('user', 'xlsx')).to end_with('.xlsx')
      expect(subject_instance.generate_file_path('user', 'zip')).to end_with('.zip')
    end

    it 'uses safe_prefix "export" when name_prefix is omitted or blank' do
      [nil, ''].each do |prefix|
        path = subject_instance.generate_file_path('ticket', 'csv', prefix)
        expect(File.basename(path)).to start_with('exporttickets-March-18-2025-14:30.csv')
      end
    end

    it 'uses safe_prefix "export" when name_prefix is only whitespace' do
      path = subject_instance.generate_file_path('ticket', 'csv', "   \t  ")
      expect(File.basename(path)).to start_with('exporttickets-March-18-2025-14:30.csv')
    end

    it 'uses safe_prefix "export" when sanitization leaves an empty string' do
      path = subject_instance.generate_file_path('ticket', 'csv', '...')
      expect(File.basename(path)).to start_with('exporttickets-March-18-2025-14:30.csv')
    end

    it 'prepends sanitized name_prefix when provided' do
      path = subject_instance.generate_file_path('ticket', 'csv', 'my-workspace-')
      expect(File.basename(path)).to start_with('my-workspace-tickets-March-18-2025-14:30.csv')
    end

    it 'sanitizes name_prefix: replaces path/unsafe chars with " - "' do
      path = subject_instance.generate_file_path('ticket', 'csv', 'IT - Operations / Fundraising')
      basename = File.basename(path)
      expect(basename).to start_with('IT - Operations - Fundraisingtickets-')
      expect(basename).not_to match(%r{/})
    end

    it 'sanitizes name_prefix: replaces <>:"|?* with " - "' do
      path = subject_instance.generate_file_path('ticket', 'csv', 'a<b>c:d"e|f?g*h')
      expect(File.basename(path)).to start_with('a - b - c - d - e - f - g - htickets-')
    end

    it 'collapses multiple spaces in name_prefix' do
      path = subject_instance.generate_file_path('ticket', 'csv', '  multi   space  ')
      expect(File.basename(path)).to start_with('multi spacetickets-')
    end

    it 'strips leading and trailing whitespace from name_prefix' do
      path = subject_instance.generate_file_path('ticket', 'csv', '  prefix  ')
      expect(File.basename(path)).to start_with('prefixtickets-')
    end

    it 'removes trailing dots and spaces from name_prefix' do
      path = subject_instance.generate_file_path('ticket', 'csv', 'myws . . ')
      expect(File.basename(path)).to start_with('mywstickets-')
    end

    it 'removes control characters from name_prefix' do
      path = subject_instance.generate_file_path('ticket', 'csv', "foo\x00bar")
      expect(File.basename(path)).to start_with('foobartickets-')
    end
  end
end
