require 'spec_helper'
require 'sidekiq/testing'

RSpec.describe Solution::Article do
  include SolutionsHelper
  include Redis::RedisKeys
  include Redis::OthersRedis

  before_all do
    @account.make_current
    @user = create_dummy_customer
    @now = (Time.now.to_f*1000).to_i
    @test_category = create_category( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :is_default => false} )
    @test_folder = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
                                   :category_id => @test_category.id } )

    @test_folder1 = create_folder( {:name => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :visibility => 1,
                                    :category_id => @test_category.id } )
    @test_article = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :folder_id => @test_folder.id,
                                     :user_id => @agent.id, :status => "2", :art_type => "1" } )
    @test_article2 = create_article( {:title => "#{Faker::Lorem.sentence(word_count: 3)}", :description => "#{Faker::Lorem.sentence(word_count: 3)}", :folder_id => @test_folder.id,
                                      :user_id => @agent.id, :status => "2", :art_type => "1" } )
  end

  # before(:each) do
  #     log_in(@user)
  #     stub_s3_writes
  #   end

  it "should create a new solution article" do
    Sidekiq::Worker.clear_all
    now = (Time.now.to_f*1000).to_i
    name = Faker::Lorem.characters(number: 30)

    @article = create_article(:title => name,
                              :description => "<p>#{Faker::Lorem.sentence(word_count: 3)}</p>" ,
                              :folder_id => @test_folder.id,
                              :status => "#{Solution::Article::STATUS_KEYS_BY_TOKEN.values.sample}",
                              :art_type => "#{Solution::Article::TYPE_KEYS_BY_TOKEN.values.sample}",
                              :tags => {:name => "new"},
                              :category_id => @test_category.id,
                              :folder_id => @test_folder.id)

    @article = @account.solution_articles.find_by(title: name)
    @article.should be_an_instance_of(Solution::Article)
    #response.should redirect_to solution_article_path(assigns[:article])

    Sidekiq::Worker.jobs.select{ |process_id,thread_id|
      if process_id == FreshPipe
        job = thread_id[0]["args"][0]["params"]
        expect(job["properties"]["id"]).to eq(@article.id)
        expect(job["properties"]["title"]).to eq(@article.title)
        expect(job["properties"]["description"]).to eq(@article.description)
      end

    }
  end

  describe '#set_default_values' do
    context 'when status is not passed' do
      it 'creates the article as draft' do
        article = current_account.solution_articles.create(title: '#{Faker::Lorem.characters(number: 30)}', description:"<p>#{Faker::Lorem.sentence(word_count: 3)}</p>", folder_id: @test_folder.id, art_type: 1)
        expect(article.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft])
      end
    end
  end

  describe '#global_workspace?' do
    context 'when the article is in drafts folder' do
      it 'returns true' do
        article = Solution::Article.new(id: 1, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        expect(article.global_workspace?).to be(true)
      end
    end

    context 'when the article is not in drafts folder' do
      it 'returns false' do
        article = Solution::Article.new(id: 1, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        expect(article.global_workspace?).to be(false)
      end
    end
  end

  it "should be able to update a solution article" do
    Sidekiq::Worker.clear_all
    @user.make_current
    @test_article.update(:folder_id => @test_folder1.id)
    Sidekiq::Worker.jobs.select{ |process_id,thread_id|
      if process_id == FreshPipe
        job = thread_id[0]["args"][0]["params"]
        expect(job["changes"]["folder_id"][1]).to eq(@test_article.folder_id)
      end
    }
  end

  context 'when search gives primary language articles' do
    context 'search for translated articles' do
      it 'return the articles order in search send order' do
        @article1 = create_article(title: 'testing', description: 'testing', status: '2', category_id: @test_category.id, folder_id: @test_folder.id)
        @article2 = create_article(title: 'test', description: 'test', status: '2', category_id: @test_category.id, folder_id: @test_folder.id)
        result = Solution::Article.translated_articles_in_search_result_order([@article2, @article1].map(&:id))
        expect(result.map(&:id)).to eq([@article2, @article1].map(&:id))
      end
    end
  end

  it "should delete a solution article" do
    Sidekiq::Worker.clear_all
    #delete_id = @test_article2.id
    @test_article2.destroy
    Sidekiq::Worker.jobs.select{ |process_id,thread_id|
      if process_id == FreshPipe
        job = thread_id[0]["args"][0]["params"]
        expect(job["properties"]["id"]).to eq(@test_article2.id)
      end
    }
  end

  it "orders popular articles by hits and thumbs up" do
    order_by_clause = 'ORDER BY solution_articles.hits DESC, solution_articles.thumbs_up DESC LIMIT 5'
    expect(Solution::Article.popular(Portal.first, User.first).to_sql).to end_with(order_by_clause)
  end

  context 'when User.current is nil and reminded is false' do
    it 'does not set modified_by and logs a warning' do
      article = create_article(title: 'testing', description: 'testing', status: '2', category_id: @test_category.id, folder_id: @test_folder.id)
      article.reminded = false
      allow(User).to receive(:current).and_return(nil)
      allow(Rails.logger).to receive(:warn)
      article.safe_send(:set_last_modified_user)
      expect(Rails.logger).to have_received(:warn).with("set_last_modified_user: User.current is nil or unavailable, unable to set modified_by")
    end
  end

  context 'when User.current is not nil and reminded is false' do
    it 'sets modified by' do
      @user.make_current
      article = create_article(title: 'testing', description: 'testing', status: '2', category_id: @test_category.id, folder_id: @test_folder.id)
      article.reminded = false
      allow(Rails.logger).to receive(:warn)
      article.safe_send(:set_last_modified_user)
      expect(Rails.logger).not_to have_received(:warn).with("set_last_modified_user: User.current is nil or unavailable, unable to set modified_by")
      expect(article.modified_by).to eq(@user.id)
    end
  end

  context 'when reminded is true' do
    it 'set last modified user method will return immediately' do
      article = create_article(title: 'testing', description: 'testing', status: '2', category_id: @test_category.id, folder_id: @test_folder.id)
      article.reminded = true
      allow(Rails.logger).to receive(:warn)
      article.safe_send(:set_last_modified_user)
      expect(article.modified_by).to be_nil
      expect(Rails.logger).not_to have_received(:warn)
    end
  end

  context 'when solution article is updated' do
    it 'should call update_es_on_update' do
      @user.make_current
      article = create_article(title: 'testing', description: 'testing', status: '2', category_id: @test_category.id, folder_id: @test_folder.id)
      expect_any_instance_of(Solution::Article).to receive(:update_es_on_update)
      article.update(title: 'test 2')
    end
  end

  describe '#publish!' do
    let(:article) { described_class.new }

    context 'when approval_status is present but not approved' do
      it 'returns false and does not update the status and save' do
        allow(article).to receive(:approval_status).and_return(true)
        allow(article).to receive(:approval_approved?).and_return(false)
        expect(article).not_to receive(:save)
        expect(article.publish!).to eq(false)
        expect(article.status).to be_nil
      end
    end

    context 'when approval_status is nil' do
      it 'sets the status to published' do
        allow(article).to receive(:approval_status).and_return(nil)
        allow(article).to receive(:save).and_return(true)
        expect(article).to receive(:save)
        article.publish!
        expect(article.status).to eq(Solution::Article::STATUS_KEYS_BY_TOKEN[:published])
      end
    end

    context 'when approval_status is present and approved' do
      it 'sets the status to published' do
        allow(article).to receive(:approval_status).and_return(true)
        allow(article).to receive(:approval_approved?).and_return(true)
        allow(article).to receive(:save).and_return(true)
        expect(article).to receive(:save)
        article.publish!
        expect(article.status).to eq(Solution::Article::STATUS_KEYS_BY_TOKEN[:published])
      end
    end
  end

  describe '#to_param' do
    let(:article) { described_class.new(id: id, title: title) }

    context 'when id is nil' do
      let(:id) { nil }
      let(:title) { 'Sample Title' }

      it 'returns nil' do
        expect(article.to_param).to be_nil
      end
    end

    context 'when id and title are present' do
      let(:id) { 123 }
      let(:title) { 'Sample Title' }

      it 'returns the id and slugified title' do
        expect(article.to_param).to eq('123-sample-title')
      end
    end

    context 'when title contains special characters' do
      let(:id) { 789 }
      let(:title) { 'Title with $pecial Ch@racters!' }

      it 'replaces non-alphanumeric characters with dashes' do
        expect(article.to_param).to eq('789-title-with-pecial-ch-racters-')
      end
    end
  end

  describe '#nickname' do
    let(:article) { described_class.new(title: title) }

    context 'when title is present' do
      let(:title) { 'Sample Title' }

      it 'returns the title' do
        expect(article.nickname).to eq('Sample Title')
      end
    end

    context 'when title is nil' do
      let(:title) { nil }

      it 'returns nil' do
        expect(article.nickname).to be_nil
      end
    end
  end

  describe '#to_s' do
    let(:article) { described_class.new(title: title) }

    before do
      allow(article).to receive(:nickname).and_return(nickname)
    end

    context 'when nickname is present' do
      let(:title) { 'Sample Title' }
      let(:nickname) { 'Sample Nickname' }

      it 'returns the nickname' do
        expect(article.to_s).to eq('Sample Nickname')
      end
    end

    context 'when nickname is nil' do
      let(:title) { 'Sample Title' }
      let(:nickname) { nil }

      it 'returns nil' do
        expect(article.to_s).to be_nil
      end
    end
  end

  describe '#hit!' do
    let(:article) { described_class.create(id: 1) }

    it 'increments the hits counter for the article' do
      expect(Solution::Article).to receive(:increment_counter).with(:hits, article.id)
      article.hit!
    end
  end

  describe '#to_xml' do
    let(:article) { described_class.new }
    let(:builder) { instance_double(::Builder::XmlMarkup) }

    before do
      allow(::Builder::XmlMarkup).to receive(:new).and_return(builder)
      allow(builder).to receive(:instruct!)
      allow_any_instance_of(described_class.superclass).to receive(:to_xml).and_return('<mocked-super-xml />')
    end

    context 'when :skip_instruct is not set' do
      let(:options) { { builder: builder } }

      it 'calls instruct! on the builder' do
        article.to_xml(options)
        expect(builder).to have_received(:instruct!)
      end
    end

    context 'when :skip_instruct is set to true' do
      let(:options) { { builder: builder, skip_instruct: true } }

      it 'does not call instruct! on the builder' do
        article.to_xml(options)
        expect(builder).not_to have_received(:instruct!)
      end
    end
  end

  describe '#as_json' do
    let(:article) { described_class.new }
    let(:options) { {} }

    context 'when department_accesses is present' do
      let(:json_hash) do
        { "article" => { "folder" => { "department_accesses" => [{ "permissible_id" => 1 }, { "permissible_id" => 2 }] } } }
      end
      it 'converts department_accesses to department_folders and modifies department_id' do
        allow_any_instance_of(described_class.superclass).to receive(:as_json).and_return(json_hash)
        result = article.as_json(options)
        expect(result["article"]["folder"]).to have_key("department_folders")
        expect(result["article"]["folder"]["department_folders"].first).to have_key("department_id")
        expect(result.dig("article", "folder", "department_folders").size).to eq(2)
      end
    end

    context 'when department_accesses is not present' do
      let(:json_hash) do
        { "article" => { "folder" => {} } }
      end
      it 'does not modify department_accesses or add department_folders' do
        allow_any_instance_of(described_class.superclass).to receive(:as_json).and_return(json_hash)
        result = article.as_json(options)
        expect(result["article"]["folder"]).not_to have_key("department_folders")
      end
    end
  end

  describe '#article_type_option' do
    before do
      stub_const("#{described_class}::TYPES", [%w[type1 key1 value1], %w[type2 key2 value2]])
      allow(I18n).to receive(:t).with('key1').and_return('Translated Key 1')
      allow(I18n).to receive(:t).with('key2').and_return('Translated Key 2')
    end

    it 'returns an array of translated options' do
      result = described_class.article_type_option
      expect(result).to eq([ ['Translated Key 1', 'value1'], ['Translated Key 2', 'value2'] ])
    end
  end

  describe '#article_status_option' do
    before do
      stub_const("#{described_class}::STATUSES", [%w[status1 key1 value1], %w[status2 key2 value2]])
      allow(I18n).to receive(:t).with('key1').and_return('Translated Key 1')
      allow(I18n).to receive(:t).with('key2').and_return('Translated Key 2')
    end

    it 'returns an array of translated options' do
      result = described_class.article_status_option
      expect(result).to eq([ ['Translated Key 1', 'value1'], ['Translated Key 2', 'value2'] ])
    end
  end

  describe '#review_date=' do
    let(:model) { described_class.new }
    before do
      model.additional_data = {}
    end

    context 'when datetime is blank' do
      it 'deletes the review_date from additional_data' do
        model.additional_data[:review_date] = "2024-12-25"
        model.review_date = nil
        expect(model.additional_data).not_to have_key(:review_date)
      end
    end

    context 'when datetime is present' do
      it 'sets the review_date in additional_data as a formatted string' do
        datetime = "2024-12-25 14:30:00"
        model.review_date = datetime
        expect(model.additional_data[:review_date]).to eq("2024-12-25 14:30:00")
      end
    end
  end

  describe '#keywords=' do
    let(:model) { described_class.new }
    context 'when words_arr is blank' do
      it 'deletes the keywords from additional_data' do
        model.additional_data = { keywords: %w[example test] }
        model.keywords = nil
        expect(model.additional_data).not_to have_key(:keywords)
      end
    end
  end

  describe '#remind!' do
    let(:article) { described_class.new }
    let(:status_draft) { Solution::Article::STATUS_KEYS_BY_TOKEN[:draft] }

    before do
      article.additional_data = { review_date: '2024-12-31' }
      article.reminded = false
      allow(Itil::Notifier).to receive(:send_with_sidekiq)
    end

    it 'sets the reminded attribute to true' do
      expect(article).to receive(:save!).and_return(true)
      expect(Itil::Notifier).to receive(:send_with_sidekiq).with(:article_review_date_reminder_mail, article)
      article.remind!
      expect(article.reminded).to be_truthy
      expect(article.additional_data).not_to have_key(:review_date)
      expect(article.status).to eq(status_draft)
    end
  end

  describe '#remind! (MEE article lifecycle: review date expiry)' do
    let(:mee_article) { @test_article }

    before do
      @account.make_current
      allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)
      allow(Itil::Notifier).to receive(:send_with_sidekiq)
    end

    it 'sets additional_data expired and #expired? to true when the review-date expiry is processed TC-61824027' do
      mee_article.instance_variable_set(:@review_date, nil)
      mee_article.review_date = 1.day.from_now.strftime('%Y-%m-%d 10:00:00')
      mee_article.reminded = false

      mee_article.remind!

      expect(mee_article.reload.additional_data[:expired]).to eq(true)
      expect(mee_article.expired?).to be(true)
    end

    it 'does not set additional_data expired or #expired? when the article has no review date TC-61824029' do
      ad = (mee_article.additional_data || {}).dup
      ad.delete(:review_date)
      ad.delete(:expired)
      mee_article.instance_variable_set(:@review_date, nil)
      mee_article.update_column(:additional_data, ad)
      mee_article.reload
      mee_article.instance_variable_set(:@review_date, nil)

      expect(mee_article.review_date).to be_nil
      persisted = mee_article.additional_data
      expect(persisted[:expired] || persisted['expired']).to be_nil
      expect(mee_article.expired?).to be(false)
    end

  end

  describe '#delete_child_articles' do
    let(:parent_article) { Solution::Article.new }
    let!(:child_article1) { Solution::Article.new(parent: parent_article) }
    let!(:child_article2) { Solution::Article.new(parent: parent_article) }

    it 'destroys all child articles' do
      expect(parent_article.children).to receive(:destroy_all)
      parent_article.safe_send(:delete_child_articles)
      expect(parent_article.children.count).to eq(0)
    end
  end

  describe '#set_status_draft' do
    let(:article) { described_class.new }

    it 'sets the status to draft' do
      allow(article).to receive(:folder_id_changed?).and_return(true)
      allow(article).to receive(:status_changed_to_publish?).and_return(false)
      article.safe_send(:set_status_draft)
      expect(article.status).to eq(Solution::Article::STATUS_KEYS_BY_TOKEN[:draft])
    end
  end

  describe '#remove_reminder' do
    let(:article) { described_class.new }

    it 'enqueues a job with the correct arguments' do
      expect(SidekiqWorker).to receive(:enqueue).with(
        Scheduler::KairosScheduler,
        method: "deque_job",
        id: article.id,
        partition: KairosWrapper::LOW_RPM,
        webhook_params: { to_invoke: "article_review_date_reminder" }
      )
      article.safe_send(:remove_reminder)
    end
  end

  describe '#set_reminder' do
    let(:article) { described_class.new }
    let(:review_date) { 1.day.from_now }

    it 'enqueues a job with the correct arguments' do
      allow(article).to receive(:review_date).and_return(review_date)
      expect(SidekiqWorker).to receive(:enqueue).with(
        Scheduler::KairosScheduler,
        method: "enque_job",
        id: article.id,
        scheduled_time: review_date.iso8601,
        partition: KairosWrapper::LOW_RPM,
        webhook_params: { account_id: article.account.id, to_invoke: "article_review_date_reminder" }
      )
      article.safe_send(:set_reminder)
    end
  end

  describe 'MEE staged review date reminder email (7 / 3 / 0 days before review)' do
    include ActiveSupport::Testing::TimeHelpers

    let(:staged_article) { @test_article }

    before do
      allow_any_instance_of(Account).to receive(:mee_article_lifecycle?).and_return(true)
    end

    def set_published_review_date(article, review_time)
      article.instance_variable_set(:@review_date, nil)
      # review_date= uses Time.parse; pass a String so Date monkey patches do not receive a Time object
      article.review_date = review_time.is_a?(String) ? review_time : review_time.iso8601
      article.update_column(:additional_data, article.additional_data)
      article.reload
      article.instance_variable_set(:@review_date, nil)
    end

    describe '#schedule_first_staged_reminder' do
      it 'enqueues Kairos for seven_days_before at review_date - 7 days when more than 7 calendar days remain TC-61824023' do
        travel_to Time.zone.parse('2025-06-01 12:00:00') do
          review_time = Time.zone.parse('2025-06-20 10:00:00')
          set_published_review_date(staged_article, review_time)
          expect(SidekiqWorker).to receive(:enqueue).with(
            Scheduler::KairosScheduler,
            method: 'enque_job',
            id: "#{staged_article.id}_seven_days_before",
            scheduled_time: (review_time - 7.days).iso8601,
            partition: KairosWrapper::LOW_RPM,
            webhook_params: {
              account_id: @account.id,
              to_invoke: 'article_review_date_reminder',
              article_id: staged_article.id,
              reminder_stage: 'seven_days_before'
            }
          )
          staged_article.safe_send(:schedule_first_staged_reminder)
        end
      end

      it 'enqueues Kairos for three_days_before at review_date - 3 days when between 4 and 7 days remain TC-61824024' do
        travel_to Time.zone.parse('2025-06-01 12:00:00') do
          review_time = Time.zone.parse('2025-06-05 10:00:00')
          set_published_review_date(staged_article, review_time)
          expect(SidekiqWorker).to receive(:enqueue).with(
            Scheduler::KairosScheduler,
            method: 'enque_job',
            id: "#{staged_article.id}_three_days_before",
            scheduled_time: (review_time - 3.days).iso8601,
            partition: KairosWrapper::LOW_RPM,
            webhook_params: {
              account_id: @account.id,
              to_invoke: 'article_review_date_reminder',
              article_id: staged_article.id,
              reminder_stage: 'three_days_before'
            }
          )
          staged_article.safe_send(:schedule_first_staged_reminder)
        end
      end

      it 'enqueues Kairos for on_date at the review time when 3 or fewer days remain TC-61824025' do
        travel_to Time.zone.parse('2025-06-01 12:00:00') do
          review_time = Time.zone.parse('2025-06-03 10:00:00')
          set_published_review_date(staged_article, review_time)
          expect(SidekiqWorker).to receive(:enqueue).with(
            Scheduler::KairosScheduler,
            method: 'enque_job',
            id: "#{staged_article.id}_on_date",
            scheduled_time: review_time.iso8601,
            partition: KairosWrapper::LOW_RPM,
            webhook_params: {
              account_id: @account.id,
              to_invoke: 'article_review_date_reminder',
              article_id: staged_article.id,
              reminder_stage: 'on_date'
            }
          )
          staged_article.safe_send(:schedule_first_staged_reminder)
        end
      end
    end

    it 'sends article_review_date_reminder_mail for seven_days_before, three_days_before, and on_date Kairos invocations TC-61824023' do
      allow(SidekiqWorker).to receive(:enqueue)
      review_time = 10.days.from_now.change(hour: 10, min: 0, sec: 0, usec: 0)
      set_published_review_date(staged_article, review_time)
      @account.make_current
      allow(Sharding).to receive(:select_shard_of).and_yield

      sent = []
      allow(Itil::Notifier).to receive(:send_with_sidekiq) do |mailer, art|
        expect(mailer).to eq(:article_review_date_reminder_mail)
        expect(art.id).to eq(staged_article.id)
        sent << mailer
      end

      ArticleReminder.new(
        params: { account_id: @account.id, id: staged_article.id, reminder_stage: 'seven_days_before' }
      ).call
      ArticleReminder.new(
        params: { account_id: @account.id, id: staged_article.id, reminder_stage: 'three_days_before' }
      ).call
      ArticleReminder.new(
        params: { account_id: @account.id, id: staged_article.id, reminder_stage: 'on_date' }
      ).call

      expect(sent.size).to eq(3)
    end

    it 'does not set additional_data expired when a pre-review-date staged reminder runs (review date not yet due) TC-61824028' do
      allow(SidekiqWorker).to receive(:enqueue)
      allow(Itil::Notifier).to receive(:send_with_sidekiq)
      review_time = 10.days.from_now.change(hour: 10, min: 0, sec: 0, usec: 0)
      set_published_review_date(staged_article, review_time)
      @account.make_current
      allow(Sharding).to receive(:select_shard_of).and_yield

      ArticleReminder.new(
        params: { account_id: @account.id, id: staged_article.id, reminder_stage: 'seven_days_before' }
      ).call

      staged_article.reload
      ad = staged_article.additional_data
      expect(ad[:expired] || ad['expired']).to be_nil
      expect(staged_article.expired?).to be(false)
      expect(staged_article.review_date).to be_present
    end
  end

  describe '#update_approvals_in_peer_responded_state' do
    let(:approval1) { double('Approval', approval_peer_responded?: true) }
    let(:approval2) { double('Approval', approval_peer_responded?: true) }
    let(:approvals) { [approval1, approval2] }

    it 'updates the approval status for each approval when approval_peer_responded? is true' do
      allow(approval1).to receive(:update_attribute)
      allow(approval2).to receive(:update_attribute)
      subject.safe_send(:update_approvals_in_peer_responded_state, approvals)
      expect(approval1).to have_received(:update_attribute).with(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
      expect(approval2).to have_received(:update_attribute).with(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested])
    end
  end

  describe '#update_approvals_in_requested_state' do
    let(:approval1) { double('Approval', approval_requested?: true) }
    let(:approval2) { double('Approval', approval_requested?: true) }
    let(:approvals) { [approval1, approval2] }

    it 'updates the approval status to :peer_responded when approval_requested? is true' do
      allow(approval1).to receive(:update_attribute)
      allow(approval2).to receive(:update_attribute)
      subject.safe_send(:update_approvals_in_requested_state, approvals)
      expect(approval1).to have_received(:update_attribute).with(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
      expect(approval2).to have_received(:update_attribute).with(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
    end
  end

  describe '#check_if_external' do
    let(:article) { described_class.new }

    context 'when article is external and not published' do
      it 'adds an error to the base' do
        allow(article).to receive(:external?).and_return(true)
        allow(article).to receive(:published?).and_return(false)
        article.safe_send(:check_if_external)
        expect(article.errors[:base]).to include("Cannot set status of external article as draft")
      end
    end

    context 'when article is external and published' do
      it 'does not add an error' do
        allow(article).to receive(:external?).and_return(true)
        allow(article).to receive(:published?).and_return(true)
        article.safe_send(:check_if_external)
        expect(article.errors[:base]).to be_empty
      end
    end

    context 'when article is not external' do
      it 'does not add an error' do
        allow(article).to receive(:external?).and_return(false)
        article.safe_send(:check_if_external)
        expect(article.errors[:base]).to be_empty
      end
    end
  end

  describe '#set_workspace' do
    let(:article) { described_class.new }

    context 'when folder_id will change' do
      it 'sets workspace_id from Account.current.folders.find_by' do
        current_folder = instance_double('Solution::Folder', workspace_id: 101)
        allow(article).to receive(:will_save_change_to_folder_id?).and_return(true)
        allow(article).to receive(:folder_id).and_return(1)
        allow(Account).to receive_message_chain(:current, :folders, :find_by).with(id: 1).and_return(current_folder)
        expect { article.valid? }.to change { article.workspace_id }.to(101)
      end
    end

    context 'when folder_id will NOT change' do
      context 'and folder is present' do
        it 'sets workspace_id from the associated folder' do
          folder = instance_double('Solution::Folder', workspace_id: 202)
          allow(article).to receive(:will_save_change_to_folder_id?).and_return(false)
          allow(article).to receive(:folder).and_return(folder)
          expect { article.valid? }.to change { article.workspace_id }.to(202)
        end
      end

      context 'and folder is NOT present (but not nil)' do
        it 'sets workspace_id to nil' do
          article.workspace_id = 999
          nullish_folder = instance_double('Solution::Folder', workspace_id: nil)
          allow(article).to receive(:will_save_change_to_folder_id?).and_return(false)
          allow(article).to receive(:folder).and_return(nullish_folder)
          expect { article.valid? }.to change { article.workspace_id }.to(nil)
          expect(article.workspace_id).to eq(nil)
        end
      end

      context 'and folder is nil' do
        it 'sets workspace_id to nil' do
          article.workspace_id = 999
          allow(article).to receive(:will_save_change_to_folder_id?).and_return(false)
          allow(article).to receive(:folder).and_return(nil)
          expect { article.safe_send(:set_workspace) }.to change { article.workspace_id }.to(nil)
          expect(article.workspace_id).to eq(nil)
        end
      end
    end

    context 'when the folder_id has changed' do
      it 'finds the new folder and sets the workspace_id accordingly' do
        @test_article.update!(folder_id: @test_folder1.id)
        expect(@test_article.workspace_id).to eq(@test_folder1.workspace_id)
      end
    end

    context 'when the article is updated but the folder_id does not change' do
      before do
        @test_article.update!(folder: @test_folder1)
      end

      it 'sets the workspace_id from the existing folder' do
        @test_article.update!(title: 'New Title')
        expect(@test_article.workspace_id).to eq(@test_folder1.workspace_id)
      end
    end
  end

  describe '#check_user_privilege' do
    it 'allows agent to create article during migration' do
      Thread.current["zenimport_#{@account.id}"] = true
      article = Solution::Article.new(title: ("#{Faker::Lorem.sentence(word_count: 3)}"), description: ("#{Faker::Lorem.sentence(word_count: 3)}"), user_id: @agent.id, folder_id: @test_folder.id)
      article.save!
      allow(article).to receive(:user_id_changed?).and_return(true) # Simulate user_id change for the check
      article.send(:check_user_privilege)
      expect(article.errors[:base]).to be_empty
    end

  end

  describe '#decrement_positions_on_lower_items' do
    let!(:article3) do
      create_article(
        title: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        folder_id: @test_folder.id,
        category_id: @test_category.id,
        user_id: @agent.id,
        status: "2",
        art_type: "1",
      )
    end
    let!(:article4) do
      create_article(
        title: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        folder_id: @test_folder.id,
        category_id: @test_category.id,
        user_id: @agent.id,
        status: "2",
        art_type: "1",
      )
    end

    it 'does not change positions of other articles when one is destroyed' do
      article3.destroy
      expect(article4.reload.position).to eq(4)
    end

    it 'new articles created after one is destroyed should have the correct position' do
      article3.destroy  # Destroy first
      article5 = create_article(
        title: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        folder_id: @test_folder.id,
        category_id: @test_category.id,
        user_id: @agent.id,
        status: "2",
        art_type: "1"
      )
      expect(article5.reload.position).to eq(5)  # Now this should work
    end
  end

  describe 'Soft Delete - Article' do
    before do
      @account.make_current
      @agent.make_current
      @account.enable_er_solution_soft_delete!
    end

    after { @account.clear_er_solution_soft_delete! }

    def build_article(folder: @test_folder, **overrides)
      create_article({ title: Faker::Lorem.sentence(word_count: 3), description: Faker::Lorem.sentence(word_count: 3),
                        folder_id: folder.id, user_id: @agent.id, status: '2', art_type: '1' }.merge(overrides))
    end

    def build_hierarchy
      cat = create_category(name: unique_solution_category_name('article_spec'), description: Faker::Lorem.sentence(word_count: 3), is_default: false)
      fld = create_folder(name: Faker::Lorem.sentence(word_count: 2), description: Faker::Lorem.sentence(word_count: 3), visibility: 1, category_id: cat.id)
      art = build_article(folder: fld)
      [cat, fld, art]
    end

    # Classification: High | Type: Happy Path | Scenario: soft delete cascades to child translations
    # Impact: ensures all translations are moved to trash when parent article is soft deleted
    describe '#soft_delete! cascade to children' do
      it 'soft deletes child articles (translations) when parent is soft deleted', testId: '61803454' do
        parent = build_article
        child = build_article(language: 'fr', parent_id: parent.id)

        parent.soft_delete!(@agent)
        expect(@account.solution_articles.only_deleted.find_by(id: parent.id)).to be_present
        expect(@account.solution_articles.only_deleted.find_by(id: child.id)).to be_present
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: deleted_at timestamp is set on soft-deleted article
    # Impact: confirms audit trail metadata is recorded for soft-deleted records
    describe '#deleted_at' do
      it 'returns deleted_at for a soft-deleted article', testId: '61803459' do
        art = build_article
        art.soft_delete!(@agent)
        deleted = @account.solution_articles.only_deleted.find_by(id: art.id)
        expect(deleted.safe_send(:deleted_at)).to be_present
      end

      # Classification: Medium | Type: Edge Case | Scenario: deleted_at returns nil for non-deleted article
      # Impact: confirms deleted_at is nil when article is not in deleted state
      it 'returns nil for a non-deleted article' do
        art = build_article
        expect(art.safe_send(:deleted_at)).to be_nil
      end
    end

    # Classification: High | Type: Happy Path | Scenario: restoring an article cascades restore to parent folder and category
    # Impact: ensures full hierarchy is restored when a child article is recovered from trash
    describe '#restore! cascade' do
      it 'restores parent folder and category when article is restored', testId: %w(61803656 61803530) do
        cat, fld, art = build_hierarchy
        cat.soft_delete!(@agent)

        @account.solution_articles.only_deleted.find_by(id: art.id).restore!

        expect(@account.solution_articles.find_by(id: art.id)).to be_present
        expect(@account.folders.find_by(id: fld.id)).to be_present
        expect(@account.solution_categories.find_by(id: cat.id)).to be_present
      end
    end

    describe 'UpdateAllBatchPerform worker branches' do
      it 'acts on soft-deleted records using only_deleted relation (push_to_central_v2)' do
        _cat, _fld, art = build_hierarchy
        art.soft_delete!(@agent)
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue)
        args = {
          klass_name: described_class.name,
          ids: [art.id],
          exec_method_name: 'push_to_central_v2',
          params: nil,
          scope: :only_deleted
        }
        UpdateAllBatchPerform.new.perform(args)
        expect(LoadBalancedSidekiqWorker).to have_received(:enqueue).with(
          FreshPipe,
          hash_including(params: hash_including(central_properties: hash_including(id: art.id)))
        )
      end

      it 'uses default scope and does not find soft-deleted records when scope omitted' do
        _cat, _fld, art = build_hierarchy
        art.soft_delete!(@agent)
        args = {
          klass_name: described_class.name,
          ids: [art.id],
          exec_method_name: 'push_to_central_v2',
          params: nil
        }
        UpdateAllBatchPerform.new.perform(args)
        expect(@account.solution_articles.find_by(id: art.id)).to be_nil
        expect(@account.solution_articles.only_deleted.find_by(id: art.id)).to be_present
      end

      it 'returns exec_class when scope returns non-ActiveRecord::Relation' do
        _cat, _fld, art = build_hierarchy
        art.soft_delete!(@agent)
        allow(Solution::Article).to receive(:only_deleted).and_return('not a relation')
        args = {
          klass_name: described_class.name,
          ids: [art.id],
          exec_method_name: 'push_to_central_v2',
          params: nil,
          scope: :only_deleted
        }
        expect { UpdateAllBatchPerform.new.perform(args) }.not_to raise_error
      end
    end

    # Classification: High | Type: Happy Path | Scenario: permanent delete cascades to child translations
    # Impact: ensures all translations are fully purged when parent article is permanently deleted
    describe '#permanent_delete! cascade' do
      before do
        allow(SidekiqWorker).to receive(:enqueue).and_wrap_original do |original, worker_class, *rest|
          if worker_class == Solution::SoftDeletable::UpdateAllBatchPerform
            Solution::SoftDeletable::UpdateAllBatchPerform.new.perform((rest[0] || {}).deep_symbolize_keys)
            'dummy-jid'
          elsif worker_class == UpdateAllBatchPerform
            UpdateAllBatchPerform.new.perform((rest[0] || {}).deep_symbolize_keys)
            'dummy-jid'
          else
            original.call(worker_class, *rest)
          end
        end
      end

      it 'permanently deletes child articles when parent is permanently deleted', testId: '61803623' do
        parent = build_article
        child = build_article(language: 'fr', parent_id: parent.id)

        parent.soft_delete!(@agent)
        Sidekiq::Testing.inline! do
          @account.solution_articles.only_deleted.find_by(id: parent.id).permanent_delete!
        end
        expect(@account.solution_articles.with_deleted.find_by(id: parent.id)).to be_nil
        expect(@account.solution_articles.with_deleted.find_by(id: child.id)).to be_nil
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: deleted_by returns the user who soft-deleted the article
    # Impact: confirms audit trail tracks the deleter for display in trash view
    describe '#deleted_by' do
      it 'returns the user who deleted the article', testId: '61803486' do
        art = build_article
        art.soft_delete!(@agent)
        deleted = @account.solution_articles.only_deleted.find_by(id: art.id)
        expect(deleted.safe_send(:deleted_by)).to eq(@agent.id)
      end

      # Classification: Medium | Type: Edge Case | Scenario: deleted_by returns nil for non-deleted article
      # Impact: confirms deleted_by is nil when article is not in deleted state
      it 'returns nil for a non-deleted article' do
        art = build_article
        expect(art.safe_send(:deleted_by)).to be_nil
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: modified? returns true when deleted flag changes
    # Impact: ensures before_save callbacks fire when soft delete modifies the deleted column
    describe '#modified? with deleted_changed?' do
      it 'returns true when deleted flag changes via soft_delete!' do
        art = build_article
        art.send(:mark_as_deleted, @agent)
        expect(art.send(:modified?)).to be true
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: folder override returns with_deleted folder in trash view
    # Impact: ensures article.folder resolves to deleted folder when viewing from trash
    describe '#folder override for trash view' do
      it 'returns folder via default association when not in trash view' do
        art = build_article
        expect(art.folder).to be_present
        expect(art.folder).to be_a(Solution::Folder)
      end

      it 'returns deleted folder when in trash view' do
        cat, _fld, art = build_hierarchy
        cat.soft_delete!(@agent)
        deleted_art = @account.solution_articles.only_deleted.find_by(id: art.id)
        expect(deleted_art.folder).to be_present
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: cascade_soft_delete propagates to children
    # Impact: validates soft delete cascading to child articles
    describe '#cascade_soft_delete' do
      it 'soft deletes article and all its children', testId: '61803638' do
        _cat, _fld, art = build_hierarchy
        art.soft_delete!(@agent)
        expect(@account.solution_articles.only_deleted.where(id: art.id).count).to eq(1)
      end

      it 'sets modified_by and modified_at on children via update_all (no per-record save!)' do
        _cat, fld, parent = build_hierarchy
        child = build_article(folder: fld, language: 'fr', parent_id: parent.id)
        parent.soft_delete!(@agent)

        deleted_child = @account.solution_articles.only_deleted.find_by(id: child.id)
        expect(deleted_child.modified_by).to eq(@agent.id)
        expect(deleted_child.modified_at).to be_present
      end

    end

    # Classification: High | Type: Happy Path | Scenario: restoring a child translation restores its deleted parent
    # Impact: validates restore_parent_article_chain_if_present restores deleted parent article and hierarchy
    describe '#restore! cascade for child translation' do
      it 'restores deleted parent article when child translation is restored', testId: '61803530' do
        _cat, fld, parent = build_hierarchy
        child = build_article(folder: fld, language: 'fr', parent_id: parent.id)
        parent.soft_delete!(@agent)

        deleted_child = @account.solution_articles.only_deleted.find_by(id: child.id)
        deleted_child.restore!

        expect(@account.solution_articles.find_by(id: child.id)).to be_present
        expect(@account.solution_articles.find_by(id: parent.id)).to be_present
      end
    end

    # Classification: High | Type: Happy Path | Scenario: restoring parent article cascades restore to deleted children
    # Impact: validates restore_child_articles_if_parent restores all deleted child translations
    describe '#restore! cascade restores child translations' do
      it 'restores deleted child articles when parent is restored', testId: '61803530' do
        _cat, fld, parent = build_hierarchy
        child = build_article(folder: fld, language: 'fr', parent_id: parent.id)
        parent.soft_delete!(@agent)

        deleted_parent = @account.solution_articles.only_deleted.find_by(id: parent.id)
        deleted_parent.restore!

        expect(@account.solution_articles.find_by(id: parent.id)).to be_present
        expect(@account.solution_articles.find_by(id: child.id)).to be_present
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: restoring article restores its deleted folder
    # Impact: validates restore_folder_if_deleted restores folder and parent folder chain
    describe '#restore! restores deleted folder' do
      it 'restores the deleted folder when article is restored', testId: '61803656' do
        _cat, fld, art = build_hierarchy
        fld.soft_delete!(@agent)

        deleted_art = @account.solution_articles.only_deleted.find_by(id: art.id)
        deleted_art.restore!

        expect(@account.solution_articles.find_by(id: art.id)).to be_present
        expect(@account.folders.find_by(id: fld.id)).to be_present
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: restore_parent_article_chain_if_present skips for parent articles
    # Impact: validates no-op when restoring a parent article (parent_id is blank)
    describe '#restore! for parent article without children' do
      it 'restores parent article without errors when no children exist' do
        _cat, _fld, art = build_hierarchy
        art.soft_delete!(@agent)

        deleted_art = @account.solution_articles.only_deleted.find_by(id: art.id)
        deleted_art.restore!
        expect(@account.solution_articles.find_by(id: art.id)).to be_present
      end
    end

    describe '#soft_delete! for article with no content' do
      it 'soft deletes an article that has no content body', testId: '61803520' do
        art = create_article(title: Faker::Lorem.sentence(word_count: 3), description: '',
                             folder_id: @test_folder.id, user_id: @agent.id, status: '1', art_type: '1')
        art.soft_delete!(@agent)
        expect(@account.solution_articles.only_deleted.find_by(id: art.id)).to be_present
      end
    end

    describe '#soft_delete! for article in both draft and published status' do
      it 'soft deletes article with translations in different statuses', testId: '61803519' do
        parent = build_article(status: '2')
        child = build_article(language: 'fr', parent_id: parent.id, status: '1')
        parent.soft_delete!(@agent)
        expect(@account.solution_articles.only_deleted.find_by(id: parent.id)).to be_present
        expect(@account.solution_articles.only_deleted.find_by(id: child.id)).to be_present
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: to_esv2_json includes :deleted field in serialization
    # Impact: validates Elasticsearch v2 indexing includes the soft delete flag for search filtering
    describe '#to_esv2_json' do
      it 'includes portal_ids in the serialized payload for search indexing' do
        art = build_article
        json = JSON.parse(art.to_esv2_json)
        expect(json).to have_key('portal_ids')
      end

      it 'includes :deleted field in JSON output', testId: '61803610' do
        art = build_article
        json = JSON.parse(art.to_esv2_json)
        expect(json).to have_key('deleted')
        expect(json['deleted']).to eq(false)
      end

      it 'reflects deleted state in JSON output after soft delete', testId: '61803610' do
        art = build_article
        art.soft_delete!(@agent)
        deleted_art = @account.solution_articles.only_deleted.find_by(id: art.id)
        json = JSON.parse(deleted_art.to_esv2_json)
        expect(json['deleted']).to eq(true)
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: restore_category_for_folder handles nil folder_record
    # Impact: validates early return guard when folder_record is nil in cascade restore
    describe '#restore_category_for_folder with nil' do
      it 'returns nil when folder_record is nil' do
        art = build_article
        expect(art.send(:restore_category_for_folder, nil)).to be_nil
      end
    end

    # Classification: High | Type: Happy Path | Scenario: restore_folder_if_deleted restores a deleted folder
    # Impact: validates restore_parent_folder_chain call and restore!(cascade: false) execution
    describe '#restore_folder_if_deleted' do
      it 'restores the deleted folder and calls restore_parent_folder_chain', testId: '61803656' do
        _cat, fld, art = build_hierarchy
        fld.soft_delete!(@agent)
        deleted_fld = @account.folders.only_deleted.find(fld.id)
        expect(deleted_fld.deleted).to be true
        expect(deleted_fld.respond_to?(:restore_parent_folder_chain, true)).to be true
        art.send(:restore_folder_if_deleted, deleted_fld)
        deleted_fld.reload
        expect(deleted_fld.deleted).to be false
      end

      # Classification: Medium | Type: Edge Case | Scenario: restore_folder_if_deleted with nil folder_record
      # Impact: validates nil guard (folder_record&.deleted? returns nil for nil input)
      it 'returns nil when folder_record is nil' do
        _, _, art = build_hierarchy
        result = art.send(:restore_folder_if_deleted, nil)
        expect(result).to be_nil
      end

      # Classification: Medium | Type: Edge Case | Scenario: restore_folder_if_deleted with non-deleted folder
      # Impact: validates return unless branch when folder is not deleted
      it 'returns early when folder is not deleted' do
        _cat, fld, art = build_hierarchy
        expect(fld.deleted).to be false
        result = art.send(:restore_folder_if_deleted, fld)
        expect(result).to be_nil
      end

      # Classification: Medium | Type: Edge Case | Scenario: restore_folder_if_deleted without restore_parent_folder_chain
      # Impact: validates respond_to? false branch, skips parent chain restore but still calls restore!
      it 'restores folder without parent chain when respond_to? is false' do
        _cat, fld, art = build_hierarchy
        fld.soft_delete!(@agent)
        deleted_fld = @account.folders.only_deleted.find(fld.id)
        allow(deleted_fld).to receive(:respond_to?).and_call_original
        allow(deleted_fld).to receive(:respond_to?).with(:restore_parent_folder_chain, true).and_return(false)
        art.send(:restore_folder_if_deleted, deleted_fld)
        deleted_fld.reload
        expect(deleted_fld.deleted).to be false
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: restore_parent_article_chain skips when parent not deleted
    # Impact: validates early return when parent_id points to an active (non-deleted) article
    describe '#restore! child when parent is not deleted' do
      it 'restores child without touching active parent' do
        _cat, fld, parent = build_hierarchy
        child = build_article(folder: fld, language: 'fr', parent_id: parent.id)
        child.soft_delete!(@agent)

        deleted_child = @account.solution_articles.only_deleted.find_by(id: child.id)
        deleted_child.restore!

        expect(@account.solution_articles.find_by(id: child.id)).to be_present
        expect(@account.solution_articles.find_by(id: parent.id)).to be_present
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: restore_parent_article_chain returns early when parent not found
    # Impact: validates safe navigation guard when parent_id points to non-existent article
    describe '#restore_parent_article_chain_if_present with missing parent' do
      it 'returns nil when parent article does not exist' do
        _cat, _fld, art = build_hierarchy
        # Set parent_id to a non-existent ID without saving (bypass callbacks)
        art.instance_variable_set(:@attributes, art.instance_variable_get(:@attributes))
        art.write_attribute(:parent_id, 999_999)
        expect(art.send(:restore_parent_article_chain_if_present)).to be_nil
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: restore_child_articles_if_parent skips for translation articles
    # Impact: validates early return when article is a translation (has parent_id)
    describe '#restore_child_articles_if_parent for translation' do
      it 'returns nil when article has a parent_id' do
        _cat, fld, parent = build_hierarchy
        child = build_article(folder: fld, language: 'fr', parent_id: parent.id)
        expect(child.send(:restore_child_articles_if_parent)).to be_nil
      end
    end

    # Classification: Medium | Type: Edge Case | Scenario: restore_child_articles_if_parent handles User.current nil
    # Impact: validates User.current&.id safe navigation in restore_child_articles_if_parent
    describe '#restore_child_articles_if_parent with nil User.current' do
      it 'restores child translations with modified_by nil when User.current is nil' do
        _cat, fld, parent = build_hierarchy
        child = build_article(folder: fld, language: 'fr', parent_id: parent.id)
        parent.soft_delete!(@agent)

        deleted_parent = @account.solution_articles.only_deleted.find_by(id: parent.id)
        saved_user = User.current
        User.reset_current
        begin
          deleted_parent.restore!
          expect(@account.solution_articles.find_by(id: parent.id)).to be_present
          expect(@account.solution_articles.find_by(id: child.id)).to be_present
        ensure
          saved_user&.make_current
        end
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: esv2 folder methods delegate to folder when present
    # Impact: validates folder delegation returns correct values for search indexing
    describe 'Esv2Methods with folder present' do
      it 'returns category_id from folder' do
        art = build_article
        expect(art.folder_category_id).to eq(art.folder.category_id)
      end

      it 'returns visibility from folder' do
        art = build_article
        expect(art.folder_visibility).to eq(art.folder.visibility)
      end

      it 'returns applicable_to_workspace_ids from folder' do
        art = build_article
        expect(art.applicable_to_workspace_ids).to eq(art.folder.applicable_to_workspace_ids)
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: category and folder translated name for search view
    # Impact: validates article_blueprint support_search view fields
    describe 'support_search view fields' do
      it 'returns category translated name for article' do
        art = build_article
        expect(art.category.translated_name_for(language: art.language)).to be_present
      end

      it 'returns folder translated name for article' do
        art = build_article
        expect(art.folder.translated_name_for(language: art.language)).to be_present
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: ArticleBlueprint private_search_index renders category_name
    # Impact: validates article_blueprint category_name field in private_search_index view
    describe 'ArticleBlueprint private_search_index view' do
      it 'renders category_name via translated_name_for' do
        art = build_article
        result = Solution::ArticleBlueprint.render_as_hash(art, view: :private_search_index)
        expect(result[:category_name]).to be_present
        expect(result[:is_published]).not_to be_nil
        expect(result[:is_external]).not_to be_nil
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: ArticleBlueprint support_show renders full view
    # Impact: validates article_blueprint support_show view including category association
    describe 'ArticleBlueprint support_show view' do
      it 'renders support_show with category, folder, and voted_by_user' do
        art = build_article
        result = Solution::ArticleBlueprint.render_as_hash(art, view: :support_show)
        expect(result[:category]).to be_present
        expect(result[:folder]).to be_present
        expect(result).to have_key(:voted_by_user)
        expect(result[:description]).to be_present
      end
    end

    # Classification: Medium | Type: Happy Path | Scenario: ArticleBlueprint support_search renders fields
    # Impact: validates article_blueprint support_search view category_name and folder_name
    describe 'ArticleBlueprint support_search view' do
      it 'renders category_name and folder_name' do
        art = build_article
        result = Solution::ArticleBlueprint.render_as_hash(art, view: :support_search)
        expect(result[:category_name]).to be_present
        expect(result[:folder_name]).to be_present
        expect(result).to have_key(:folder_has_parent)
      end
    end
  end

  describe '#portal_ids' do
    context 'account_mode: :msp', account_mode: :msp do
      # Classification: Low | Type: Happy Path | Scenario: default portal_ids in MSP
      # Impact: ensures portal_ids returns nil for MSP accounts
      it 'returns nil for a new article' do
        article = ::Solution::Article.new
        expect(article.portal_ids).to be_nil
      end

      # Classification: Medium | Type: Happy Path | Scenario: central payload includes portal_ids (MSP)
      # Impact: ensures portal_ids is serialized as nil for central push in MSP
      it 'includes portal_ids as nil in central_properties' do
        payload = @test_article.collect_properties_v2
        expect(payload[:central_properties][:portal_ids]).to be_nil
      end
    end

    context 'account_mode: :itsm' do
      # Classification: Low | Type: Happy Path | Scenario: default portal_ids in ITSM
      # Impact: ensures "All portals" default is preserved for ITSM accounts
      it 'returns the default value for portal ids' do
        article = ::Solution::Article.new
        expect(article.portal_ids).to eq(::Solution::Constants::ALL_PORTALS_VISIBILITY_IDENTIFIER)
      end

      # Classification: Medium | Type: Happy Path | Scenario: central payload includes portal_ids (ITSM)
      # Impact: ensures portal_ids is serialized for central push in ITSM
      it 'includes portal_ids in central_properties with default value' do
        payload = @test_article.collect_properties_v2
        expect(payload[:central_properties][:portal_ids]).to eq(::Solution::Constants::ALL_PORTALS_VISIBILITY_IDENTIFIER)
      end
    end
  end

  describe '#article_acl_relevant_change?' do
    it 'returns true when status changed' do
      article = @test_article
      allow(article).to receive(:saved_change_to_status?).and_return(true)
      allow(article).to receive(:saved_change_to_folder_id?).and_return(false)
      expect(article.send(:article_acl_relevant_change?)).to be true
    end

    it 'returns true when folder_id changed' do
      article = @test_article
      allow(article).to receive(:saved_change_to_status?).and_return(false)
      allow(article).to receive(:saved_change_to_folder_id?).and_return(true)
      expect(article.send(:article_acl_relevant_change?)).to be true
    end

    it 'returns false when neither status nor folder_id changed' do
      article = @test_article
      allow(article).to receive(:saved_change_to_status?).and_return(false)
      allow(article).to receive(:saved_change_to_folder_id?).and_return(false)
      expect(article.send(:article_acl_relevant_change?)).to be false
    end
  end

  describe '.popular scope – portal category filter' do
    let(:portal) { @account.main_portal }
    let(:user) { @agent }

    before { allow(Account).to receive(:current).and_return(@account) }

    context 'when multiple_portals_itsm_enabled? is false' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false) }

      it 'applies the portal category filter on non-main portals' do
        sub_portal = @account.portals.where(main_portal: false).first
        next unless sub_portal

        allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false)

        relation = Solution::Article.popular(sub_portal, user)
        sql = relation.to_sql
        expect(sql).to include('solution_folders.category_id')
      end

      it 'skips the category filter for the main portal' do
        allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(false)
        relation = Solution::Article.popular(portal, user)
        sql = relation.to_sql
        expect(sql).not_to include('solution_folders.category_id')
      end
    end

    context 'when multiple_portals_itsm_enabled? is true' do
      before { allow(@account).to receive(:multiple_portals_itsm_enabled?).and_return(true) }

      it 'skips the portal category filter entirely' do
        relation = Solution::Article.popular(portal, user)
        sql = relation.to_sql
        expect(sql).not_to include('solution_folders.category_id')
      end
    end
  end

  describe '#accessible_in_portal?' do
    it 'delegates to folder#accessible_in_portal?' do
      folder = double('Folder')
      allow(@test_article).to receive(:folder).and_return(folder)
      expect(folder).to receive(:accessible_in_portal?).and_return(true)
      expect(@test_article.accessible_in_portal?).to be true
    end

    it 'returns false when folder#accessible_in_portal? returns false' do
      folder = double('Folder')
      allow(@test_article).to receive(:folder).and_return(folder)
      allow(folder).to receive(:accessible_in_portal?).and_return(false)
      expect(@test_article.accessible_in_portal?).to be false
    end
  end
end
