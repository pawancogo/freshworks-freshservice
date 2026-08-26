# frozen_string_literal: true
require 'spec_helper'

describe Import::Attachment do
  include WorkspaceHelper
  include Itil::ReleaseHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include TicketHelper
  include NoteHelper
  include SolutionsHelper
  include Import::CommonFunctions
  include PushToCentralHelper
  include AttachmentHelper

  setup :activate_authlogic

  before_all do
    @base_dir = Dir.mktmpdir
    @account = Account.fetch_by_id(@account.id).make_current
  end

  context 'Freshservice Attachments' do
    it 'should add attachments and have same event_uuid in ticket' do
      attach_url = File.join(@base_dir, 'Ticket.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_ticket = create_ticket
      test_instance = Import::Attachment.new(item_id: new_ticket.id, model: 'ticket', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('ticket_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('ticket_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(new_ticket.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in note' do
      attach_url = File.join(@base_dir, 'Note.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_ticket = create_ticket
      new_note = new_ticket.notes.new
      new_note.user_id = @agent.id
      new_note.save
      test_instance = Import::Attachment.new(item_id: new_note.id, model: 'note', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('note_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('note_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(new_note.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in problem' do
      attach_url = File.join(@base_dir, 'Problem.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_problem = create_problem
      test_instance = Import::Attachment.new(item_id: new_problem.id, model: 'problem', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('problem_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('problem_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(new_problem.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in problem_cause' do
      attach_url = File.join(@base_dir, 'ProblemCause.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_problem = create_problem
      problem_cause = generate_problem_cause(new_problem)
      test_instance = Import::Attachment.new(item_id: new_problem.id, model: 'problem_cause', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('problem_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('problem_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(problem_cause.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in problem_impact' do
      attach_url = File.join(@base_dir, 'ProblemImpact.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_problem = create_problem
      problem_cause = generate_problem_impact(new_problem)
      test_instance = Import::Attachment.new(item_id: new_problem.id, model: 'problem_impact', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('problem_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('problem_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(problem_cause.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in problem_symptoms' do
      attach_url = File.join(@base_dir, 'ProblemSymptom.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_problem = create_problem
      problem_cause = generate_problem_symptoms(new_problem)
      test_instance = Import::Attachment.new(item_id: new_problem.id, model: 'problem_symptom', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('problem_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('problem_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(problem_cause.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in release' do
      attach_url = File.join(@base_dir, 'Release.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_release = create_release
      test_instance = Import::Attachment.new(item_id: new_release.id, model: 'release', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('release_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('release_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(new_release.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in change' do
      attach_url = File.join(@base_dir, 'Change.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_change = create_change
      test_instance = Import::Attachment.new(item_id: new_change.id, model: 'change', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('change_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('change_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(new_change.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in change_impact' do
      attach_url = File.join(@base_dir, 'ChangeImpact.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_change = create_change
      change_impact = Itil::ChangeImpact.new(change_id: new_change.id, user_id: @agent.id)
      change_impact.save
      test_instance = Import::Attachment.new(item_id: new_change.id, model: 'change_impact', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('change_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('change_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(change_impact.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in change_reason' do
      attach_url = File.join(@base_dir, 'ChangeReason.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_change = create_change
      change_reason = Itil::ChangeReason.new(change_id: new_change.id, user_id: @agent.id)
      change_reason.save
      test_instance = Import::Attachment.new(item_id: new_change.id, model: 'change_reason', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('change_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('change_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(change_reason.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in change_plan' do
      attach_url = File.join(@base_dir, 'ChangePlan.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_change = create_change
      change_plan = Itil::ChangePlan.new(change_id: new_change.id, user_id: @agent.id)
      change_plan.save
      test_instance = Import::Attachment.new(item_id: new_change.id, model: 'change_plan', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('change_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('change_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(change_plan.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in backout_plan' do
      attach_url = File.join(@base_dir, 'BackoutPlan.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_change = create_change
      backout_plan = Itil::BackoutPlan.new(change_id: new_change.id, user_id: @agent.id)
      backout_plan.save
      test_instance = Import::Attachment.new(item_id: new_change.id, model: 'backout_plan', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('change_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('change_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(backout_plan.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in  release build_plan' do
      attach_url = File.join(@base_dir, 'BuildPlan.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_release = create_release
      build_plan = Itil::BuildPlan.new(release_id: new_release.id, user_id: @agent.id)
      build_plan.save
      test_instance = Import::Attachment.new(item_id: new_release.id, model: 'build_plan', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('release_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('release_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(build_plan.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in  release test_plan' do
      attach_url = File.join(@base_dir, 'BuildPlan.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_release = create_release
      test_plan = Itil::TestPlan.new(release_id: new_release.id, user_id: @agent.id)
      test_plan.save
      test_instance = Import::Attachment.new(item_id: new_release.id, model: 'test_plan', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('release_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('release_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(test_plan.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should add attachments and have same event_uuid in solution_article' do
      attach_url = File.join(@base_dir, 'SolutionArticle.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_solution_article = create_solution_article
      test_instance = Import::Attachment.new(item_id: new_solution_article.id, model: 'article', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
        search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('article_update') }[0]['args'][0]['uuid']
        central_payload = central_v2_payload('article_update')[:payload]
        expect(central_payload[:uuid]).to eq(search_payload_uuid)
      end
      expect(new_solution_article.attachments.first.content_file_name).to be_eql(File.basename(attach_url))
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should not add attachments in change_impact' do
      attach_url = File.join(@base_dir, 'ChangeImpact.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_change = create_change
      test_instance = Import::Attachment.new(item_id: new_change.id, model: 'change_impact', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      test_instance.perform
      expect(new_change.attachments.count).to be_eql(0)
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should not add attachments in build_plan' do
      attach_url = File.join(@base_dir, 'BuildPlan.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_release = create_release
      test_instance = Import::Attachment.new(item_id: new_release.id, model: 'build_plan', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      test_instance.perform
      expect(new_release.attachments.count).to be_eql(0)
    ensure
      FileUtils.rm_f(attach_url)
    end

    it 'should throw http error while attachment import' do
      new_release = create_release
      test_instance = Import::Attachment.new(item_id: new_release.id, model: 'release', attachment_limit: 100, source: 'freshservice', attachment_url: '')
      allow(RemoteFile).to receive(:new).and_raise(OpenURI::HTTPError.new('', StandardError.new(400)))
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), "import_attachment_failed", 'HTTP 403 Error')
      test_instance.perform
      BaseRedis::SpamWatcher.remove_key(import_status_hash('freshservice'))
      test_instance.perform
    end

    it 'should throw http error while esm attachment import' do
      new_release = create_release
      create_workspaces({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID})
      create_workspaces({primary: true, display_id: Workspace.primary_workspace_display_id}).make_current
      test_instance = Import::Attachment.new(item_id: new_release.id, model: 'release', attachment_limit: 100, source: 'freshservice', attachment_url: '')
      allow(RemoteFile).to receive(:new).and_raise(OpenURI::HTTPError.new('403 Forbidden', StandardError.new(400)))
      BaseRedis::SpamWatcher.add_to_hash(import_status_hash('freshservice'), "import_attachment_expired", 'HTTP 403 Error')
      test_instance.perform
      BaseRedis::SpamWatcher.remove_key(import_status_hash('freshservice'))
      test_instance.perform
    end

    it 'should not throw Invalid URI exception for non-encodable urls' do
      stub_request(:get, "https://testing.blob.core.windows.net/IMG_20221025_135940_HDR%5B1%5D.jpg").
      with(
        headers: {
        'Accept' => '*/*',
        'Accept-Encoding' => 'gzip;q=1.0,deflate;q=0.6,identity;q=0.3',
        'User-Agent' => 'Ruby'
        }).
      to_return(status: 200, body: "", headers: {})
      attach_url = "https://testing.blob.core.windows.net/IMG_20221025_135940_HDR[1].jpg"
      allow_any_instance_of(Account).to receive(:incident_enabled?).and_return(true)
      new_ticket = create_ticket

      # allow(RemoteFile).to receive(:new).with(attach_url, nil, nil, nil).and_raise(OpenURI::HTTPError.new('403 Forbidden', StandardError.new(400)))
      test_instance = Import::Attachment.new(item_id: new_ticket.id, model: 'ticket', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      test_instance.perform
    end

    it 'should not enqueue item payload to search and central if attachment is not saved' do
      attach_url = File.join(@base_dir, 'Change.xml')
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      new_change = create_change
      allow_any_instance_of(Helpdesk::Attachment).to receive(:save!).and_return(false)
      test_instance = Import::Attachment.new(item_id: new_change.id, model: 'change', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      test_instance.perform
      expect(new_change.attachments).to be_empty
    ensure
      FileUtils.rm_f(attach_url)
    end
  end

  context 'Attachments with special characters' do
    before do
      # stubbing a fake bucket name so Paperclip doesn't fail when it tries to determine where to store the file.
      allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
      @new_ticket = create_ticket
    end
    it 'should preserve original filename with special characters to avoid duplicate attachments during delta migrations' do
      original_filename = 'My Document With Spaces.pdf'
      attach_url = File.join(@base_dir, original_filename)
      File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
      test_instance = Import::Attachment.new(item_id: @new_ticket.id, model: 'ticket', attachment_limit: 100, source: 'freshservice', attachment_url: attach_url)
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        test_instance.perform
      end
      attachment = @new_ticket.attachments.first
      expect(attachment.content_file_name).to eq(original_filename)
    ensure
      FileUtils.rm_f(attach_url)
    end
  end

  describe '#update_solution_article_version' do
    # Spec-local factory: avoids SolutionsHelper#create_article, which assigns template_id (not on all Solution::Article schemas).
    def create_article_with_version_for_spec
      category = create_category(
        name: Faker::Lorem.sentence(word_count: 3),
        description: Faker::Lorem.sentence(word_count: 3),
        is_default: false
      )
      folder = create_folder(
        name: Faker::Lorem.sentence(word_count: 3),
        description: Faker::Lorem.sentence(word_count: 3),
        visibility: 1,
        category_id: category.id
      )
      record = FactoryBot.build(
        :solution_articles,
        title: Faker::Lorem.sentence(word_count: 3),
        description: Faker::Lorem.sentence(word_count: 3),
        folder_id: folder.id,
        status: '2',
        art_type: '1'
      )
      record.account_id = @account.id
      record.workspace_id = Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      record.user_id = @agent.id
      record.source = 1
      record.save(validate: false)
      record
    end

    def solution_article_attachment_importer(article)
      Import::Attachment.new(item_id: article.id, model: 'article', attachment_limit: 100, source: 'freshservice', attachment_url: 'http://example.com/import.txt').tap do |importer|
        importer.instance_variable_set(:@item, article)
      end
    end

    def build_article_attachment(article, basename)
      path = File.join(@base_dir, basename)
      File.open(path, 'w+') { |f| f.write(Faker::Lorem.characters(number: 8)) }

      attachment = nil
      File.open(path) do |file|
        attachment = article.attachments.build(content: file, description: '', account_id: article.account_id)
        allow(attachment.content).to receive(:bucket_name).and_return(Faker::Name.name)
        attachment.save!
      end
      attachment
    ensure
      FileUtils.rm_f(path)
    end

    def replace_version_attachment_ids!(version, attachment_ids)
      raw = (version.read_attribute(:additional_data) || {}).deep_dup
      raw['attachments'] = attachment_ids
      version.update_column(:additional_data, raw)
      version.reload
    end

    let(:article) { create_article_with_version_for_spec.reload }

    context 'when current version attachment ids are stale' do
      let(:attachment) { build_article_attachment(article, 'article_version_sync.txt') }
      let(:version) { article.current_version }

      before do
        raise 'create_article_with_version_for_spec must persist current_version' if article.current_version.blank?

        attachment
        replace_version_attachment_ids!(version, [])
      end

      it 'updates additional_data attachments to match article attachment ids' do
        solution_article_attachment_importer(article).send(:update_solution_article_version)

        expect(version.reload.additional_data[:attachments]).to match_array([attachment.id])
      end
    end

    context 'when attachment ids already match the article' do
      let(:attachment) { build_article_attachment(article, 'article_version_noop.txt') }
      let(:version) { article.current_version }

      before do
        attachment
        replace_version_attachment_ids!(version, article.attachments.reload.ids)
      end

      it 'does not persist the version' do
        updated_at_before = version.updated_at
        solution_article_attachment_importer(article).send(:update_solution_article_version)
        expect(version.reload.updated_at).to eq(updated_at_before)
      end
    end

    context 'when stored attachment ids match only after sorting' do
      let(:att1) { build_article_attachment(article, 'article_order_a.txt') }
      let(:att2) { build_article_attachment(article, 'article_order_b.txt') }
      let(:version) { article.current_version }

      before do
        att1
        att2
        ordered_ids = article.attachments.reload.sort_by(&:id).map(&:id)
        replace_version_attachment_ids!(version, ordered_ids.reverse)
      end

      it 'does not persist the version' do
        updated_at_before = version.updated_at
        solution_article_attachment_importer(article).send(:update_solution_article_version)
        expect(version.reload.updated_at).to eq(updated_at_before)
      end
    end

    context 'when the article has no current_version' do
      before do
        allow(article).to receive(:current_version).and_return(nil)
      end

      it 'returns without error when the article has no current_version' do
        importer = solution_article_attachment_importer(article)

        expect { importer.send(:update_solution_article_version) }.not_to raise_error
      end
    end

    context 'when saving the version raises' do
      let(:attachment) { build_article_attachment(article, 'article_version_fail.txt') }
      let(:version_record) { article.current_version }

      before do
        attachment
        replace_version_attachment_ids!(version_record, [])
        allow(article).to receive(:current_version).and_return(version_record)
        allow(version_record).to receive(:save!).and_raise(StandardError.new('version save failed'))
      end

      it 'raises and leaves version attachment ids unchanged when save fails' do
        importer = solution_article_attachment_importer(article)

        expect { importer.send(:update_solution_article_version) }
          .to raise_error(StandardError, 'version save failed')

        expect(version_record.reload.additional_data[:attachments]).to eq([])
        expect(article.attachments.reload.ids).not_to eq([])
      end
    end

    context 'when create_attachment runs for an article and version sync raises' do
      let(:article) { create_article_with_version_for_spec.reload }
      let(:attach_url) { File.join(@base_dir, 'article_version_sync_import.txt') }
      let(:sync_error) { StandardError.new('sync failed') }
      let(:importer) do
        Import::Attachment.new(
          item_id: article.id,
          model: 'article',
          attachment_limit: 100,
          source: 'freshservice',
          attachment_url: attach_url
        )
      end

      before do
        raise 'create_article_with_version_for_spec must persist current_version' if article.current_version.blank?

        File.open(attach_url, 'w+') { |f| f.write(Faker::Lorem.characters(number: 12)) }
        allow_any_instance_of(Paperclip::Attachment).to receive(:bucket_name).and_return(Faker::Name.name)
        allow(importer).to receive(:update_solution_article_version).and_raise(sync_error)
        allow(FsLogger).to receive(:import).and_call_original
        allow(NewRelic::Agent).to receive(:notice_error)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! { importer.perform }
      end

      after do
        FileUtils.rm_f(attach_url)
      end

      it 'logs SolutionArticleVersion failure and notifies NewRelic without re-raising' do
        expect(FsLogger).to have_received(:import).with(
          a_string_matching(
            /SolutionArticleVersion failed article_id=#{article.id} attachment_id=\d+ source=freshservice error=#{Regexp.escape(sync_error.message)}/
          )
        )
        expect(NewRelic::Agent).to have_received(:notice_error).with(sync_error)
        expect(article.reload.attachments).to be_present
      end
    end
  end
end
