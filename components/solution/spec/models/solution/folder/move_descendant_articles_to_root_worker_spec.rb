# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Solution::Folder::MoveDescendantArticlesToRootWorker do
  include SolutionsHelper

  describe '#perform' do
    context 'when called' do
      it 'destroys all subfolders and moves the articles to the corresponding root folders' do
        @account.users.find_by(id: 1).make_current
        category = create_category( { name: "category #{Faker::Name.name}", description: "#{Faker::Lorem.sentence(word_count: 3)}", is_default: false} )
        parent_folder = create_folder( { name: "Parent #{Faker::Name.name}", description: "#{Faker::Lorem.sentence(word_count: 3)}", visibility: 1,
          category_id: category.id } )
        child_folder = create_folder( { name: "Parent #{Faker::Name.name}", description: "#{Faker::Lorem.sentence(word_count: 3)}", visibility: 1,
          category_id: category.id, parent_folder_id: parent_folder.id.to_s} )
        child_folder.ancestry = parent_folder.id.to_s
        child_folder.save
        expect_any_instance_of(Solution::Folder::MoveDescendantArticlesToRoot).to receive(:update_descendants_articles).with(child_folder, parent_folder).and_call_original
        described_class.new.perform({})
      end
    end
  end
end
