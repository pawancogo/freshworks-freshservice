# frozen_string_literal: true

require 'spec_helper'
require 'faker'

describe Import::Csv::Start do

  before(:each) do
    password = Faker::Internet.password(min_length: 8, max_length: 10)
    @user = AdminUser.new({ name: Faker::Name.first_name,
                      email: "sample_admin_user@freshworks.com",
                      role: AdminUser::ADMIN_ROLES_KEYS_BY_NAME['Root User'],
                      password: "#{password}$Abi2",
                      password_confirmation: "#{password}$Abi2"
                    })
    @user.active = true
    @user.save!
    @technician = @account.users.new({
      name: 'Abi',
      email: "abishek.srinivasann#{rand(1000)}@freshworks.com",
      helpdesk_agent: true
    })
    @technician.roles = Role.where(name: 'IT Agent') # since roles expect collection (ActiveRecord::Relation), using where instead of find_by
    @technician.save!
  end

  describe '#csv import' do
    it 'should not import note with invalid ID' do
      @csv_import = @account.build_csv_import(status: true)
      @csv_import.save
      ticket = @account.tickets.first
      allow_any_instance_of(Import::Csv::Note).to receive(:find_item).and_return(ticket)
      csv_row1 = {note_id: 'abcd', created_at: Time.now.utc}
      csv_row2 = {note_id: '987', created_at: Time.now.utc} # Valid case
      csv_row = [csv_row1, csv_row2]
      notes_json_hash = { "123" => csv_row }
      # @csv_file_object = fixture_file_upload('imports/notes.csv', 'csv')
      # @csv_import.attachments.create(content: @csv_file_object, description: 'Spec data', skip_file_type_validation: true, skip_virus_detection: true)
      args = {
        csv_row: csv_row,
        model_field: {
          note_id: :note_id, created_at: :created_at, ticket_id: :ticket_id
        },
        admin_user_id: @user.id,
        type_of_import: 'note',
        attachment_limit: nil,
        username: 'abishek.srinivasann@freshworks.com',
        password: 'test1234'
      }
      allow(JSON).to receive(:parse).and_return(notes_json_hash)
      allow(CloudAdapter::Storage).to receive(:url_for).and_return('spec/fixtures/files/imports/notes.csv')
      allow(CloudAdapter::Storage).to receive(:delete).and_return(true)
      Import::Csv::Note.new(args).perform
    end

    it 'should import solution articles along with both external & internal attachments', :sidekiq_testing_disable do
      # article_count = @account.reload.solution_articles.count
      @csv_import = @account.build_csv_import(status: true)
      @csv_import.save
      @csv_file_object = fixture_file_upload('imports/solution.csv', 'csv')
      @csv_import.attachments.create(content: @csv_file_object, description: 'Spec data', skip_file_type_validation: true, skip_virus_detection: true)
      args = {
        model_field: {
          article_creator_email: 'article_creator_email', article_status: 'article_status', article_title: 'article_title',
          article_type: 'article_type', attachment_password: 'attachment_password',
          attachment_username: 'attachment_username', attachments_url: 'attachments_url', category_name: 'category_name',
          folder_name: 'folder_name', article_description: 'article_description', article_id: 'Article id'
        },
        admin_user_id: @user.id,
        type_of_import: 'solution',
        attachment_limit: nil,
        username: 'abishek.srinivasann@freshworks.com',
        password: 'test1234'
      }
      with_net_connect_allowed do
        Import::Csv::Start.new(args).perform
      end
      expect(@csv_import).to be_valid
      result1 = (@account.reload.solution_categories.reload.count) > 0
      result2 = (@account.reload.folders.reload.count) > 0
      allow_any_instance_of(Solution::Article.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:find_by).and_return(true)
      with_net_connect_allowed do
        Import::Csv::Start.new(args).perform
      end
      expect(result1 && result2).to(eq(true))
    end
  end
end
