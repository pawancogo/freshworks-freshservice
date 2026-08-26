# frozen_string_literal: true

module Solution
  module ArticlesTestHelperMethods
    include ::GroupsTestHelper

    def wrap_cname(params)
      { articles_v2: params }
    end

    def get_article_with_review_date
      article = get_permanent_article
      article.review_date = (Time.now.to_date + 5.days).to_s
      article.save
      article
    end

    def get_article_with_keywords
      article = get_permanent_article
      article.keywords = ['hardware not working', 'laptop not working']
      article.save
      article
    end

    def get_external_article
      ext_art = Solution::Article.new
      ext_art.title = 'external article'
      ext_art.url = 'https://en.wikipedia.org/wiki/English_Wikipedia'
      ext_art.user = @agent
      ext_art.folder = get_folder
      ext_art.account = @account
      ext_art.save
      ext_art
    end

    def get_folder
      category = Solution::Category.last
      folder = Solution::Folder.new
      folder.name = SecureRandom.hex
      folder.description = 'test description'
      folder.visibility = 3
      folder.category = category
      folder.account = @account
      folder.approval_settings = {
        approver_ids: [@agent.id],
        approval_type: 1
      }
      folder.save
      folder
    end
    alias :get_folder_with_approval :get_folder

    def get_folder_without_approval_settings
      category = Solution::Category.last
      folder = Solution::Folder.new
      folder.name = SecureRandom.hex
      folder.description = 'test description'
      folder.visibility = 1
      folder.category = category
      folder.account = @account
      folder.save
      folder
    end

    def get_category
      category = Solution::Category.new
      category.name = Faker::Name.name
      category.description = Faker::Lorem.paragraph
      category.account = @account
      category.save
      category
    end

    def get_permanent_article
      permanent = Solution::Article.new
      permanent.art_type = 2
      permanent.title = 'Permanent article'
      permanent.description = '<b> Test </b>'
      permanent.user = @agent
      permanent.folder = get_folder
      permanent.account = @account
      permanent.save
      permanent
    end

    def get_draft_article
      draft = Solution::Article.new
      draft.title = 'draft article'
      draft.description = '<b> Test </b>'
      draft.status = 1
      draft.user = @agent
      draft.folder = get_folder
      draft.account = @account
      draft.save
      draft
    end

    def get_published_article
      draft = Solution::Article.new
      draft.title = 'draft article'
      draft.description = '<b> Test </b>'
      draft.status = 2
      draft.user = @agent
      draft.folder = get_folder
      draft.account = @account
      draft.save
      draft
    end

    def get_published_article_with_keywords
      published = Solution::Article.new
      published.title = "Published Article - #{Faker::Name.name}"
      published.description = '<b> Test </b>'
      published.status = 2
      published.user = @agent
      published.folder = get_folder
      published.keywords = %w(keyword1 keyword2)
      published.account = @account
      published.save
      published
    end

    def get_parent_article
      Solution::Article.create(title: 'Parent article', description: '<b> parent </b>', user_id: @agent.id, folder_id: get_folder.id)
    end

    def get_child_article
      parent = get_parent_article
      Solution::Article.upsert_all([{title: 'Child article', description: '<b> child </b>', user_id: @agent.id, folder_id: parent.folder.id, parent_id: parent.id, language: @account.supported_languages.first, account_id: @account.id, status: 1}])
      Solution::Article.find_by(title: 'Child article')
    end

    def get_draft_article_without_approvals
      draft = Solution::Article.new
      draft.title = 'draft article'
      draft.description = '<b> Test </b>'
      draft.status = 1
      draft.user = @agent
      draft.folder = get_folder_without_approval_settings
      draft.account = @account
      draft.save
      draft
    end

    def get_draft_article_with_approvals
      user = add_test_agent(@account)
      folder = get_folder_with_approval
      user.make_current
      draft = Solution::Article.new
      draft.title = "draft article - #{user.id}"
      draft.description = '<b> Test </b>'
      draft.status = 1
      draft.user_id = user.id
      draft.folder_id = folder.id
      draft.account_id = @account.id
      draft.save
      draft
    ensure
      User.reset_current
    end

    def get_published_article_with_approvals
      user = add_test_agent(@account)
      folder = get_folder_without_approval_settings
      user.make_current
      published = Solution::Article.new
      published.title = "published article - #{user.id}"
      published.description = '<b> Test </b>'
      published.status = 2
      published.user_id = user.id
      published.folder_id = folder.id
      published.account_id = @account.id
      published.save
      User.reset_current
      folder.approval_settings = { approver_ids: [@agent.id], approval_type: 1 }
      folder.save
      published.reload
    end

    def get_published_and_approved_article
      user = add_test_agent(@account)
      folder = get_folder_without_approval_settings
      user.make_current
      published = Solution::Article.new
      published.title = "published article - #{user.id}"
      published.description = '<b> Test </b>'
      published.status = 2
      published.user_id = user.id
      published.folder_id = folder.id
      published.account_id = @account.id
      published.approval_status = 1
      published.art_type = 2
      published.save(validate: false)
      User.reset_current
      folder.approval_settings = { approver_ids: [@agent.id], approval_type: 1 }
      folder.save
      published.reload
    end

    def article_with_url
      draft = Solution::Article.new
      draft.title = 'draft article'
      draft.description = '<b> Test </b>'
      draft.status = 2
      draft.user = @agent
      draft.folder = get_folder
      draft.account = @account
      draft.additional_data = { url: 'https://www.example.com' }
      draft.save
      draft
    ensure
      User.reset_current
    end

    def get_article_without_approval_settings
      draft = Solution::Article.new
      draft.title = 'draft article'
      draft.description = '<b> Test </b>'
      draft.status = 2
      draft.user = @agent
      draft.folder = get_folder_without_approval_settings
      draft.account = @account
      draft.save
      draft
    ensure
      User.reset_current
    end

    def create_approval_requested_article
      article = get_draft_article_with_approvals
      article.user.make_current
      approval = article.approvals.build
      approval.user_id = article.user_id
      approval.member_id = article.folder.approval_settings[:approver_ids][0]
      approval.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
      approval.approval_type = article.folder.approval_settings[:approval_type]
      article.approval_status = Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
      article.save
      article
    ensure
      User.reset_current
    end

    # rubocop:disable Metrics/AbcSize
    def group_scope_setup
      # create group1
      folder_group1 = create_group(@account, { name: Faker::Name.name })
      @incorrect_group_folder = Solution::Folder.new({
        name: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        visibility: 1,
        category_id: get_folder.category_id,
        managing_group_folder_attributes: { group_ids: [folder_group1.id.to_s] }
      })
      @incorrect_group_folder.save

      # create group2
      folder_group2 = create_group(@account, { name: Faker::Name.name })
      @correct_group_folder = Solution::Folder.new({
        name: "#{Faker::Lorem.sentence(word_count: 3)}",
        description: "#{Faker::Lorem.sentence(word_count: 3)}",
        visibility: 1,
        category_id: get_folder.category_id,
        managing_group_folder_attributes: { group_ids: [folder_group2.id.to_s] }
      })
      @correct_group_folder.save

      # group scoped agent
      role_params = { name: Faker::Name.name, privilege_list: %w[view_solutions publish_solution delete_solution]}
      role = create_role(role_params)
      role_arr = [{ role_id: role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] }]
      @incorrect_group_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr, group_id: folder_group1.id)
      @correct_group_agent = add_agent(@account, name: Faker::Name.name, active: 1, user_roles_attributes: role_arr, group_id: folder_group2.id)
    end
    # rubocop:enable Metrics/AbcSize

    def build_article_attachment(attachable:)
      att = Account.current.attachments.build(
        content: ActionDispatch::Http::UploadedFile.new(
          filename: +'image.gif',
          tempfile: File.new(Rails.root.join('spec/fixtures/files/image.gif'))
        ),
        attachable: attachable
      )
      att.save
      att
    end

    def build_standalone_attachment
      att = Account.current.attachments.build(
        content: ActionDispatch::Http::UploadedFile.new(
          filename: +'image.gif',
          tempfile: File.new(Rails.root.join('spec/fixtures/files/image.gif'))
        ),
        attachable_type: 'UserDraft'
      )
      att.save
      att
    end

    def build_cloud_attachment(article:)
      cloud_file = article.cloud_files.create!(
        url: 'https://drive.google.com/file/d/fjfdUCMdsJxzARgiFpZtZWbA31_fss93Np/view?usp=drive_web',
        filename: 'dummy_name.png'
      )
      allow(cloud_file).to receive(:provider).and_return('google_drive')
      cloud_file
    end

    def stub_attachment_resource(attachment)
      allow(attachment).to receive(:resource).and_return(
        ActionDispatch::Http::UploadedFile.new(
          filename: +'image.gif',
          tempfile: File.new(Rails.root.join('spec/fixtures/files/image.gif'))
        )
      )
    end
  end
end
